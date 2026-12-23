import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/chapter.dart';
import '../models/speech_segment.dart';
import '../models/note_block.dart';
import '../models/chat_message.dart';
import '../models/studio_tool.dart';
import '../models/course.dart';
import '../models/chat_source.dart';
import '../models/note_anchor.dart';
import '../services/account_session.dart';
import '../services/api_service.dart';
import '../services/chapter_content_store.dart';
import '../services/chapter_sync_state_store.dart';
import '../services/closed_event_store.dart';
import '../services/cloud_data_service.dart';
import '../utils/chapter_content_merge.dart';
import '../utils/content_fingerprint.dart';
import '../utils/transcript_formatter.dart';
import '../utils/speech_commit_decision.dart';
import '../utils/chat_source_resolver.dart';
import '../utils/markdown_heuristics.dart';
import '../utils/segment_run_edit.dart' as run_edit;

typedef _EditSnapshot = ({
  List<SpeechSegment> segments,
  List<NoteBlock> blocks,
});

/// 編輯器螢幕的 ViewModel
class EditorViewModel extends ChangeNotifier {
  final ApiService _apiService;
  final ChapterContentStore _contentStore;
  final CloudDataService _cloud = CloudDataService.instance;

  Chapter? _currentChapter;
  List<ChatMessage> _chatHistory = [];
  bool _isRecording = false;
  bool _isProcessing = false;
  String? _currentError;
  final List<_EditSnapshot> _undoStack = [];
  final List<_EditSnapshot> _redoStack = [];
  static const _typingGroupGap = Duration(milliseconds: 1200);
  DateTime? _lastTypingAt;
  int? _lastTypingRunStart;
  int _historyRevision = 0;
  StudioToolType? _activeStudioTool;
  String? _studioResult;
  String? _studioError;
  CenterPanelTab _centerTab = CenterPanelTab.notebook;
  ChapterMode _chapterMode = ChapterMode.liveLecture;
  bool _showChapterGuide = true;
  String? _courseId;
  int _localIdSeq = 0;

  /// 瀏覽器的時間只到毫秒，同一毫秒新增的段落不能共用同一個編號。
  String _nextLocalId() {
    _localIdSeq++;
    return '${DateTime.now().microsecondsSinceEpoch}_$_localIdSeq';
  }
  String? _courseName;
  String? _chapterName;
  List<String> _courseTerminology = const [];
  CourseLanguage _courseLanguage = CourseLanguage.zhTW;
  DateTime? _lastCloudSyncedAt;
  int _loadGeneration = 0;

  /// 本輪已從筆記拿掉、但舊辨識事件仍可能重送的事件鍵。
  /// 依帳號與章節保存，重新載入後仍有效。
  final Set<String> _closedEventKeys = {};
  String? _closedEventChapterId;

  /// 本機版本所依據的雲端版本時間；雲端仍停在此版本時，本機的刪減屬使用者有意編輯
  DateTime? _cloudBaseUpdatedAt;
  bool _isDraft = false;
  final ValueNotifier<NoteAnchorTarget?> noteAnchorHighlight = ValueNotifier(
    null,
  );
  Timer? _anchorHighlightTimer;

  EditorViewModel({
    required ApiService apiService,
    ChapterContentStore? contentStore,
  }) : _apiService = apiService,
       _contentStore = contentStore ?? ChapterContentStore.instance;

  Chapter? get currentChapter => _currentChapter;

  /// 快速筆記：尚未歸入任何課程章節，不寫入本機快取也不同步雲端
  bool get isDraft => _isDraft;
  List<ChatMessage> get chatHistory => _chatHistory;
  bool get isRecording => _isRecording;
  bool get isProcessing => _isProcessing;
  String? get currentError => _currentError;
  List<SpeechSegment> get segments => _currentChapter?.segments ?? [];
  List<NoteBlock> get blocks => _currentChapter?.blocks ?? [];
  bool get canUndo => _undoStack.isNotEmpty && !_isProcessing;
  bool get canRedo => _redoStack.isNotEmpty && !_isProcessing;

  /// 復原／重做時遞增；編輯框據此在仍有焦點時也改顯示還原後的文字
  int get historyRevision => _historyRevision;
  StudioToolType? get activeStudioTool => _activeStudioTool;
  String? get studioResult => _studioResult;
  String? get studioError => _studioError;
  CenterPanelTab get centerTab => _centerTab;
  ChapterMode get chapterMode => _chapterMode;
  bool get showChapterGuide => _showChapterGuide;
  bool get canRecord => _chapterMode != ChapterMode.review;
  String? get generatedOutput => _currentChapter?.generatedOutput;
  String? get generatedOutputTool => _currentChapter?.generatedOutputTool;
  bool get hasGeneratedOutput =>
      (_currentChapter?.generatedOutput?.trim().isNotEmpty ?? false);
  bool get hasContent => _currentChapter?.hasNoteContent ?? false;
  String get noteText => segments.map((s) => s.content).join('\n\n');
  String get aiContext => _currentChapter?.buildAiContext() ?? '';
  List<String> get courseTerminology => _courseTerminology;
  String? get courseName => _courseName;
  CourseLanguage get courseLanguage => _courseLanguage;
  bool get hasUnsavedCloudChanges {
    if (_currentChapter == null || !_currentChapter!.hasNoteContent) {
      return false;
    }
    final record = ChapterSyncStateStore.instance.get(_currentChapter!.id);
    if (record == null) return true;
    return record.dirty || record.conflictRemote != null;
  }

  Chapter? get conflictRemoteCopy {
    final id = _currentChapter?.id;
    if (id == null) return null;
    return ChapterSyncStateStore.instance.get(id)?.conflictRemote;
  }

  String get cloudSyncTooltip {
    if (_currentChapter == null || !_currentChapter!.hasNoteContent) {
      return '尚無內容';
    }
    if (_lastCloudSyncedAt == null) {
      return '尚未同步至雲端（本機已自動儲存）';
    }
    if (hasUnsavedCloudChanges) {
      return '有未同步變更（本機已儲存）';
    }
    final t = _lastCloudSyncedAt!;
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '已同步雲端 · $hh:$mm';
  }

  void setCourseContext(Course? course) {
    if (course == null) return;
    _courseId = course.id;
    _courseName = course.name;
    _courseTerminology = course.terminology;
    _courseLanguage = course.language;
  }

  int _nextBlockOrder() {
    if (_currentChapter == null || _currentChapter!.blocks.isEmpty) {
      return 0;
    }
    return _currentChapter!.blocks
            .map((b) => b.order)
            .reduce((a, b) => a > b ? a : b) +
        1;
  }

  void _updateBlock(
    String blockId,
    NoteBlock Function(NoteBlock block) update,
  ) {
    if (_currentChapter == null) return;

    _currentChapter = _currentChapter!.copyWith(
      blocks: _currentChapter!.blocks
          .map((b) => b.id == blockId ? update(b) : b)
          .toList(),
    );
    _persistLocal();
    notifyListeners();
  }

  int _insertAnchorForNewBlock() {
    if (_currentChapter == null) return 0;
    return _currentChapter!.segments.length;
  }

  /// 新增圖片區塊並觸發 OCR（錄音中可加入，插入在目前語音位置）
  Future<void> addImageBlock(List<int> bytes, String name) async {
    if (_currentChapter == null || bytes.isEmpty) return;

    final anchor = _insertAnchorForNewBlock();
    final block = NoteBlock(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      type: NoteBlockType.image,
      content: base64Encode(bytes),
      name: name,
      status: NoteBlockStatus.processing,
      createdAt: DateTime.now(),
      order: _nextBlockOrder(),
      insertAfterSegmentCount: anchor,
    );

    _saveUndoSnapshot();
    _currentChapter = _currentChapter!.copyWith(
      blocks: [..._currentChapter!.blocks, block],
    );
    _persistLocal();
    notifyListeners();

    // 背景上傳 Storage（不阻塞 OCR）
    unawaited(_uploadImageToCloud(block.id, block.content, name));

    await _processBlock(block.id);
  }

  Future<void> _uploadImageToCloud(
    String blockId,
    String base64Data,
    String name,
  ) async {
    if (_isDraft || !_cloud.isAvailable || _currentChapter == null) return;
    if (!AccountSession.instance.canSync) return;
    final token = AccountSession.instance.capture();
    final chapterId = _currentChapter!.id;
    try {
      final path = await _cloud.uploadImageBlock(
        chapterId: chapterId,
        blockId: blockId,
        base64Data: base64Data,
        fileName: name,
      );
      if (!AccountSession.instance.isCurrent(token)) return;
      if (_currentChapter?.id != chapterId) return;
      _updateBlock(blockId, (b) => b.copyWith(storageUrl: path));
    } catch (e) {
      debugPrint('Cloud image upload failed: $e');
    }
  }

  /// 新增連結區塊並觸發摘要
  Future<void> addLinkBlock(String url) async {
    if (_currentChapter == null || url.trim().isEmpty) return;

    final anchor = _insertAnchorForNewBlock();
    final block = NoteBlock(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      type: NoteBlockType.link,
      content: url.trim(),
      status: NoteBlockStatus.processing,
      createdAt: DateTime.now(),
      order: _nextBlockOrder(),
      insertAfterSegmentCount: anchor,
    );

    _saveUndoSnapshot();
    _currentChapter = _currentChapter!.copyWith(
      blocks: [..._currentChapter!.blocks, block],
    );
    _persistLocal();
    notifyListeners();

    await _processBlock(block.id);
  }

  void removeBlock(String blockId) {
    if (_currentChapter == null) return;

    _saveUndoSnapshot();
    _currentChapter = _currentChapter!.copyWith(
      blocks: _currentChapter!.blocks.where((b) => b.id != blockId).toList(),
    );
    _persistLocal();
    notifyListeners();
  }

  Future<void> retryBlockProcessing(String blockId) async {
    _updateBlock(
      blockId,
      (b) => b.copyWith(status: NoteBlockStatus.processing, errorMessage: null),
    );
    await _processBlock(blockId);
  }

  Future<void> _processBlock(String blockId) async {
    if (_currentChapter == null) return;
    final token = AccountSession.instance.capture();
    final chapterId = _currentChapter!.id;

    final block = _currentChapter!.blocks.firstWhere((b) => b.id == blockId);

    try {
      late final String extracted;
      switch (block.type) {
        case NoteBlockType.image:
          extracted = await _apiService.processImageBlock(
            chapterId: chapterId,
            blockId: blockId,
            base64Data: block.content,
            name: block.name ?? 'image',
            courseName: _currentChapter!.courseName,
          );
        case NoteBlockType.link:
          extracted = await _apiService.processLinkBlock(
            chapterId: chapterId,
            blockId: blockId,
            url: block.content,
            courseName: _currentChapter!.courseName,
          );
        default:
          return;
      }
      if (!AccountSession.instance.isCurrent(token) ||
          _currentChapter?.id != chapterId) {
        return;
      }

      _updateBlock(
        blockId,
        (b) => b.copyWith(
          status: NoteBlockStatus.ready,
          extractedText: extracted,
          errorMessage: null,
        ),
      );
    } catch (e) {
      if (!AccountSession.instance.isCurrent(token) ||
          _currentChapter?.id != chapterId) {
        return;
      }
      final message = _friendlyBlockError(e);
      _updateBlock(
        blockId,
        (b) => b.copyWith(status: NoteBlockStatus.error, errorMessage: message),
      );
      debugPrint('Block processing error: $e');
    }
  }

  String _friendlyBlockError(Object e) {
    final message = e.toString().replaceFirst('Exception: ', '');
    final lower = message.toLowerCase();
    if (lower.contains('env vars denied') ||
        lower.contains('gemini_api_key not set')) {
      return 'Gemini API Key 未載入。\n請確認 config/local.env 並重啟 n8n。';
    }
    if (message.contains('空白內容') || message.contains('env vars')) {
      return '圖片分析失敗。請重啟 n8n 並重新匯入 process-image 工作流。';
    }
    if (message.contains('429') || lower.contains('quota')) {
      return 'Gemini 配額已用完，請稍候再試。';
    }
    if (message.length > 100) {
      return '${message.substring(0, 100)}…';
    }
    return message;
  }

  /// 新增筆記圖片（相容舊 API）
  Future<void> addNoteImage(List<int> bytes, String name) =>
      addImageBlock(bytes, name);

  void removeNoteImage(String imageId) => removeBlock(imageId);

  /// 手動編輯筆記全文
  void updateNoteText(String text) {
    if (_currentChapter == null) return;

    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      _currentChapter = _currentChapter!.copyWith(segments: []);
    } else {
      _currentChapter = _currentChapter!.copyWith(
        segments: [
          SpeechSegment(
            id: _nextLocalId(),
            content: trimmed,
            status: 'manual',
            createdAt: DateTime.now(),
          ),
        ],
      );
    }

    _persistLocal();
    notifyListeners();
  }

  /// 手動編輯兩個圖片／連結之間的連續段落（空行分段，之後的錨點隨之位移）
  void replaceSegmentRun(int start, int count, String text) {
    final chapter = _currentChapter;
    if (chapter == null) return;
    if (start < 0 || count < 0 || start + count > chapter.segments.length) {
      return;
    }

    final result = run_edit.replaceSegmentRun(
      segments: chapter.segments,
      blocks: chapter.blocks,
      start: start,
      count: count,
      text: text,
    );

    // 連續打字合併成一個復原步驟；停頓或換到別段才另起一步
    final now = DateTime.now();
    final continuingTyping =
        _lastTypingRunStart == start &&
        _lastTypingAt != null &&
        now.difference(_lastTypingAt!) < _typingGroupGap;
    if (!continuingTyping) _saveUndoSnapshot();
    _lastTypingAt = now;
    _lastTypingRunStart = start;

    _closeMissingEventKeys(chapter.segments, result.segments);
    _currentChapter = chapter.copyWith(
      segments: result.segments,
      blocks: result.blocks,
    );
    _persistLocal();
    notifyListeners();
  }

  void dismissChapterGuide() {
    if (!_showChapterGuide) return;
    _showChapterGuide = false;
    notifyListeners();
  }

  void applyChapterMode(ChapterMode mode) {
    _chapterMode = mode;
    switch (mode) {
      case ChapterMode.liveLecture:
        _centerTab = CenterPanelTab.notebook;
      case ChapterMode.postClass:
        _centerTab = CenterPanelTab.notebook;
      case ChapterMode.review:
        if (hasGeneratedOutput) {
          _centerTab = CenterPanelTab.summary;
        } else if (segments.isNotEmpty || blocks.isNotEmpty) {
          _centerTab = CenterPanelTab.timeline;
        } else {
          _centerTab = CenterPanelTab.summary;
        }
    }
    notifyListeners();
  }

  /// 載入：本機快取與雲端並行比對，取較完整版本
  Future<void> loadChapter(
    String chapterId,
    String courseName, {
    ChapterMode? mode,
    String? chapterName,
  }) async {
    final generation = ++_loadGeneration;
    _isDraft = false;
    _cloudBaseUpdatedAt = null;
    _isProcessing = true;
    _currentError = null;
    _chatHistory = [];
    _clearSegmentHistory();
    _clearStudioState();
    _centerTab = CenterPanelTab.notebook;
    _lastCloudSyncedAt = null;
    _showChapterGuide = true;
    _chapterName = chapterName;
    notifyListeners();

    final token = AccountSession.instance.capture();
    await _contentStore.ensureLoaded();
    await ChapterSyncStateStore.instance.bindUser(token.userId);
    await ClosedEventStore.instance.bindUser(token.userId);
    if (generation != _loadGeneration ||
        !AccountSession.instance.isCurrent(token)) {
      return;
    }
    _closedEventChapterId = chapterId;
    _closedEventKeys
      ..clear()
      ..addAll(ClosedEventStore.instance.keysFor(chapterId));

    final local = _contentStore.get(chapterId);
    final record = ChapterSyncStateStore.instance.get(chapterId);
    Chapter? remote;
    var cloudReadable = !_cloud.isAvailable;
    try {
      if (_cloud.isAvailable) {
        final fetched = await _cloud.fetchChapterContent(chapterId);
        if (generation != _loadGeneration ||
            !AccountSession.instance.isCurrent(token)) {
          return;
        }
        cloudReadable = true;
        _cloudBaseUpdatedAt = fetched?.lastUpdated ?? record?.cloudBaseUpdatedAt;
        if (fetched != null && fetched.hasNoteContent) {
          remote = fetched;
        }
      } else {
        _cloudBaseUpdatedAt = record?.cloudBaseUpdatedAt;
      }
    } catch (e) {
      cloudReadable = false;
      debugPrint('Cloud chapter load failed: $e');
    }
    if (generation != _loadGeneration ||
        !AccountSession.instance.isCurrent(token)) {
      return;
    }

    if (!cloudReadable) {
      _currentChapter = (local ??
              Chapter(
                id: chapterId,
                courseName: courseName,
                lastUpdated: DateTime.now(),
              ))
          .copyWith(courseName: courseName);
      _currentError = '雲端狀態無法確認，已保留本機筆記，未覆寫雲端';
      if (_currentChapter!.hasNoteContent) {
        _persistLocal(markDirty: record?.dirty ?? true);
      }
      _finishChapterLoad(mode);
      return;
    }

    final pick = pickChapterVersion(
      chapterId: chapterId,
      courseName: courseName,
      local: local,
      remote: remote,
      lastSyncedHash: record?.syncedHash,
      cloudBaseUpdatedAt: record?.cloudBaseUpdatedAt ?? _cloudBaseUpdatedAt,
      localDirty: record?.dirty ?? false,
    );
    _currentChapter = pick.chapter;
    if (remote != null && _currentChapter != null) {
      _currentChapter = _mergeStorageUrls(_currentChapter!, remote);
    }
    _lastCloudSyncedAt = _contentStore.cloudSyncedAt(chapterId);

    if (pick.kind == ChapterPickKind.conflict && pick.conflictRemote != null) {
      await ChapterSyncStateStore.instance.saveConflict(
        chapterId,
        pick.conflictRemote!,
      );
      _currentError = '本機與雲端都有修改，已保留兩份，未丟棄任何一方';
      if (_currentChapter!.hasNoteContent) {
        _persistLocal();
      }
    } else if (pick.kind == ChapterPickKind.remote) {
      _currentError = local == null ? null : '已依最後同步基準載入雲端版本';
      if (_currentChapter!.hasNoteContent) {
        _persistLocal(markDirty: false);
        _markCloudSynced();
      }
    } else if (_currentChapter!.hasNoteContent) {
      _persistLocal(markDirty: record?.dirty ?? local != null);
    }

    _finishChapterLoad(mode);
  }

  void _finishChapterLoad(ChapterMode? mode) {
    if (mode != null) {
      applyChapterMode(mode);
    }
    _showChapterGuide = !hasContent;
    _isProcessing = false;
    notifyListeners();
  }

  /// 開始一份快速筆記（不屬於任何課程，離開時才決定存到哪裡）
  void startDraft() {
    ++_loadGeneration;
    _isDraft = true;
    _cloudBaseUpdatedAt = null;
    _currentChapter = Chapter(
      id: 'quick_${DateTime.now().microsecondsSinceEpoch}',
      courseName: '',
      lastUpdated: DateTime.now(),
    );
    _courseId = null;
    _courseName = null;
    _chapterName = null;
    _chapterMode = ChapterMode.liveLecture;
    _chatHistory = [];
    _closedEventChapterId = _currentChapter!.id;
    _closedEventKeys.clear();
    _clearSegmentHistory();
    _clearStudioState();
    _centerTab = CenterPanelTab.notebook;
    _lastCloudSyncedAt = null;
    _showChapterGuide = true;
    _currentError = null;
    _isProcessing = false;
    notifyListeners();
  }

  /// 把快速筆記存入指定章節；章節已有內容時接在原有筆記之後。
  /// 回傳是否同步雲端成功（失敗時仍已存本機）。
  Future<bool> saveDraftToChapter({
    required Course course,
    required CourseChapter chapter,
  }) async {
    if (_currentChapter == null || !_isDraft) return false;
    final draft = _currentChapter!;

    await _contentStore.ensureLoaded();
    await ChapterSyncStateStore.instance.bindUser(
      AccountSession.instance.userId,
    );
    Chapter? remote;
    var cloudReadable = !_cloud.isAvailable;
    try {
      if (_cloud.isAvailable) {
        final fetched = await _cloud.fetchChapterContent(chapter.id);
        cloudReadable = true;
        if (fetched != null && fetched.hasNoteContent) remote = fetched;
      }
    } catch (e) {
      cloudReadable = false;
      debugPrint('Cloud chapter load failed: $e');
    }
    if (!cloudReadable) {
      _currentError = '雲端狀態無法確認，快速筆記未寫入該章節';
      notifyListeners();
      return false;
    }
    final record = ChapterSyncStateStore.instance.get(chapter.id);
    final pick = pickChapterVersion(
      chapterId: chapter.id,
      courseName: course.name,
      local: _contentStore.get(chapter.id),
      remote: remote,
      lastSyncedHash: record?.syncedHash,
      cloudBaseUpdatedAt: record?.cloudBaseUpdatedAt,
      localDirty: record?.dirty ?? false,
    );
    if (pick.kind == ChapterPickKind.conflict && pick.conflictRemote != null) {
      await ChapterSyncStateStore.instance.saveConflict(
        chapter.id,
        pick.conflictRemote!,
      );
      _currentError = '目標章節有未合併衝突，快速筆記未覆寫';
      notifyListeners();
      return false;
    }
    final existing = pick.chapter;

    _isDraft = false;
    _currentChapter = _appendChapter(existing, draft).copyWith(
      id: chapter.id,
      courseName: course.name,
      lastUpdated: DateTime.now(),
    );
    setCourseContext(course);
    _chapterName = chapter.name;
    _chapterMode = chapter.mode;
    _closedEventChapterId = chapter.id;
    _closedEventKeys
      ..clear()
      ..addAll(ClosedEventStore.instance.keysFor(chapter.id));
    _clearSegmentHistory();
    _persistLocal();
    notifyListeners();
    return saveChapter();
  }

  Chapter _appendChapter(Chapter base, Chapter extra) {
    if (!base.hasNoteContent) return extra;

    final offset = base.segments.length;
    var nextOrder = base.blocks.isEmpty
        ? 0
        : base.blocks.map((b) => b.order).reduce((a, b) => a > b ? a : b) + 1;
    final baseBlocks = base.blocks
        .map(
          (b) => b.insertAfterSegmentCount < 0
              ? b.copyWith(insertAfterSegmentCount: offset)
              : b,
        )
        .toList();
    final movedBlocks = extra.blocks
        .map(
          (b) => b.copyWith(
            order: nextOrder++,
            insertAfterSegmentCount: b.insertAfterSegmentCount < 0
                ? -1
                : b.insertAfterSegmentCount + offset,
          ),
        )
        .toList();

    return base.copyWith(
      segments: [...base.segments, ...extra.segments],
      blocks: [...baseBlocks, ...movedBlocks],
      generatedOutput: base.generatedOutput ?? extra.generatedOutput,
      generatedOutputTool:
          base.generatedOutputTool ?? extra.generatedOutputTool,
    );
  }

  /// 離開編輯器：本地快取 + 同步至 Supabase（不覆寫較完整的雲端版本）
  Future<void> saveChapterOnExit() async {
    if (_currentChapter == null || _isDraft) return;
    if (_currentChapter!.segments.isEmpty && !_currentChapter!.hasNoteContent) {
      return;
    }
    if (_isRecording) return;

    _persistLocal();
    if (!await _canOverwriteCloud()) return;

    try {
      await _cloud.upsertChapterContent(
        _currentChapter!,
        courseId: _courseId,
        chapterName: _chapterName,
        chapterMode: _chapterMode,
        expectedCloudUpdatedAt: _cloudBaseUpdatedAt,
      );
      // 上傳後把 storage_url 寫回本機章節
      final refreshed = await _cloud.fetchChapterContent(_currentChapter!.id);
      if (refreshed != null) {
        _cloudBaseUpdatedAt = refreshed.lastUpdated;
        _currentChapter = _mergeStorageUrls(_currentChapter!, refreshed);
        _persistLocal(markDirty: false);
      }
      _markCloudSynced();
      debugPrint('Auto-saved chapter ${_currentChapter!.id} to Supabase');
    } catch (e) {
      debugPrint('Auto-save to cloud failed: $e');
      _persistLocal();
    }
  }

  /// 手動儲存至 Supabase
  Future<bool> saveChapter() async {
    if (_currentChapter == null) return false;

    _isProcessing = true;
    _currentError = null;
    notifyListeners();

    try {
      if (!await _canOverwriteCloud()) {
        return false;
      }

      _currentChapter = _currentChapter!.copyWith(lastUpdated: DateTime.now());
      _persistLocal();
      await _cloud.upsertChapterContent(
        _currentChapter!,
        courseId: _courseId,
        chapterName: _chapterName,
        chapterMode: _chapterMode,
        expectedCloudUpdatedAt: _cloudBaseUpdatedAt,
      );
      final refreshed = await _cloud.fetchChapterContent(_currentChapter!.id);
      if (refreshed != null) {
        _cloudBaseUpdatedAt = refreshed.lastUpdated;
        _currentChapter = _mergeStorageUrls(_currentChapter!, refreshed);
        _persistLocal(markDirty: false);
      }
      _markCloudSynced();
      return true;
    } catch (e) {
      _currentError = '儲存失敗: $e';
      debugPrint('Error saving chapter: $e');
      _persistLocal();
      return false;
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  /// 若雲端筆記明顯較完整，改還原雲端並跳過上傳
  Future<bool> _canOverwriteCloud() async {
    if (_currentChapter == null || !_currentChapter!.hasNoteContent) {
      return false;
    }
    if (!_cloud.isAvailable) {
      _currentError = '尚未登入雲端，僅已存本機快取';
      notifyListeners();
      return false;
    }

    try {
      final remote = await _cloud.fetchChapterContent(_currentChapter!.id);
      final record = ChapterSyncStateStore.instance.get(_currentChapter!.id);
      final check = decideCloudOverwrite(
        local: _currentChapter!,
        remote: remote,
        cloudReadable: true,
        lastSyncedHash: record?.syncedHash,
        cloudBaseUpdatedAt: record?.cloudBaseUpdatedAt ?? _cloudBaseUpdatedAt,
      );
      if (check.allowed) return true;

      if (check.decision == CloudOverwriteDecision.conflict && remote != null) {
        await ChapterSyncStateStore.instance.saveConflict(
          _currentChapter!.id,
          remote,
        );
        _currentError = '雲端在本機同步後又有變更，已保留兩份，未覆寫';
      } else {
        _currentError = check.reason;
      }
      _persistLocal();
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('Cloud overwrite check failed: $e');
      _currentError = '雲端狀態無法確認，僅已存本機快取';
      _persistLocal();
      notifyListeners();
      return false;
    }
  }

  /// 以雲端 storage_url 補齊本機區塊（保留本機 base64 以便離線顯示）
  Chapter _mergeStorageUrls(Chapter primary, Chapter other) {
    final urlById = <String, String>{
      for (final b in [...primary.blocks, ...other.blocks])
        if (b.storageUrl != null && b.storageUrl!.isNotEmpty)
          b.id: b.storageUrl!,
    };
    if (urlById.isEmpty) return primary;
    return primary.copyWith(
      blocks: primary.blocks
          .map(
            (b) =>
                urlById.containsKey(b.id) &&
                    (b.storageUrl == null || b.storageUrl!.isEmpty)
                ? b.copyWith(storageUrl: urlById[b.id])
                : b,
          )
          .toList(),
    );
  }

  void _markCloudSynced() {
    if (_currentChapter == null) return;
    final at = DateTime.now();
    _lastCloudSyncedAt = at;
    _contentStore.setCloudSyncedAt(_currentChapter!.id, at);
    unawaited(
      ChapterSyncStateStore.instance.markSynced(
        chapterId: _currentChapter!.id,
        hash: chapterFingerprint(_currentChapter!),
        cloudUpdatedAt: _cloudBaseUpdatedAt ?? at,
      ),
    );
    notifyListeners();
  }

  void _persistLocal({bool markDirty = true}) {
    if (_currentChapter == null) return;
    if (!AccountSession.instance.isBound && !_isDraft) return;
    _currentChapter = _currentChapter!.copyWith(lastUpdated: DateTime.now());
    if (hasContent) _showChapterGuide = false;
    if (_isDraft) return;
    _contentStore.save(_currentChapter!);
    if (markDirty && _currentChapter!.hasNoteContent) {
      final hash = chapterFingerprint(_currentChapter!);
      final record = ChapterSyncStateStore.instance.get(_currentChapter!.id);
      if (record?.syncedHash == hash && record?.conflictRemote == null) {
        return;
      }
      unawaited(
        ChapterSyncStateStore.instance.markDirty(_currentChapter!.id, hash),
      );
    }
  }

  SpeechCommitAction addSpeechSegment(
    String content,
    String fullContext, {
    bool replaceLast = false,
    int dropBefore = 0,
    String status = 'speech',
    bool isFinal = true,
    String? sessionId,
    String? source,
    String? eventId,
    int? eventRevision,
    double? audioStart,
    double? audioEnd,
  }) {
    if (_currentChapter == null) return SpeechCommitAction.ignore;

    final trimmed = content.trim();
    final segments = _currentChapter!.segments;
    final incomingKey = _speechEventKey(sessionId, source, eventId);
    if (incomingKey != null &&
        _closedEventKeys.contains(incomingKey) &&
        !_segmentsContainEvent(segments, sessionId, source, eventId)) {
      return SpeechCommitAction.ignore;
    }
    // replaceLast 與 dropBefore 不再用來刪除其他事件的段落。
    // 同一事件也不直接當成有效修正。
    final decision = decideSpeechCommit(
      segments: segments,
      incoming: IncomingSpeechEvent(
        text: trimmed,
        isFinal: isFinal,
        sessionId: sessionId,
        source: source,
        eventId: eventId,
        revision: eventRevision,
      ),
    );
    if (decision.action == SpeechCommitAction.ignore) {
      return decision.action;
    }

    if (decision.action == SpeechCommitAction.update &&
        decision.targetIndex != null) {
      final index = decision.targetIndex!;
      final current = segments[index];
      final updated = current.copyWith(
        content: trimmed,
        status: status,
        eventRevision: eventRevision,
        audioStart: audioStart,
        audioEnd: audioEnd,
      );
      final next = [...segments];
      next[index] = updated;
      _currentChapter = _currentChapter!.copyWith(segments: next);
      _persistLocal();
      notifyListeners();
      return decision.action;
    }

    final newSegment = SpeechSegment(
      id: _nextLocalId(),
      content: trimmed,
      status: status,
      createdAt: DateTime.now(),
      sessionId: sessionId,
      source: source,
      eventId: eventId,
      eventRevision: eventRevision,
      audioStart: audioStart,
      audioEnd: audioEnd,
    );

    _currentChapter = _currentChapter!.copyWith(
      segments: [...segments, newSegment],
    );

    _persistLocal();
    notifyListeners();
    return decision.action;
  }

  void setCenterTab(CenterPanelTab tab) {
    if (_centerTab == tab) return;
    _centerTab = tab;
    notifyListeners();
  }

  void jumpToAnchor(NoteAnchorTarget target) {
    switch (target.kind) {
      case NoteAnchorKind.block:
        _centerTab = CenterPanelTab.notebook;
      case NoteAnchorKind.segment:
        final hasInterleaved = blocks.any(
          (b) => b.type == NoteBlockType.image || b.type == NoteBlockType.link,
        );
        _centerTab = hasInterleaved
            ? CenterPanelTab.notebook
            : CenterPanelTab.timeline;
    }
    _flashAnchorHighlight(target);
  }

  void showAnchorInTimeline(NoteAnchorTarget target) {
    _centerTab = CenterPanelTab.timeline;
    _flashAnchorHighlight(target);
  }

  void jumpToSource(ChatSource source) {
    final verified = verifyChatSource(source, segments, blocks);
    if (!verified.accepted || verified.anchor == null) return;
    jumpToAnchor(verified.anchor!);
  }

  void _flashAnchorHighlight(NoteAnchorTarget target) {
    _anchorHighlightTimer?.cancel();
    noteAnchorHighlight.value = target;
    notifyListeners();
    _anchorHighlightTimer = Timer(const Duration(seconds: 2), () {
      if (noteAnchorHighlight.value == target) {
        noteAnchorHighlight.value = null;
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _anchorHighlightTimer?.cancel();
    noteAnchorHighlight.dispose();
    super.dispose();
  }

  bool _shouldOpenSummaryPage(StudioToolType tool) =>
      !tool.needsInput && !tool.appliesToNotebook;

  Future<void> selectStudioTool(StudioToolType tool) async {
    _activeStudioTool = tool;
    _studioResult = null;
    _studioError = null;

    if (tool.needsInput) {
      notifyListeners();
      return;
    }

    if (_currentChapter == null || !hasContent) {
      _studioError = '請先錄製或載入章節內容';
      notifyListeners();
      return;
    }

    if (tool.appliesToNotebook) {
      await _applyNotebookStudioTool(tool);
      return;
    }

    _isProcessing = true;
    notifyListeners();

    final token = AccountSession.instance.capture();
    final chapterId = _currentChapter!.id;
    try {
      _studioResult = await _apiService.callStudioTool(
        tool: tool,
        chapterId: chapterId,
        context: aiContext,
      );
      if (!AccountSession.instance.isCurrent(token) ||
          _currentChapter?.id != chapterId) {
        return;
      }

      if (_studioResult != null &&
          _studioResult!.trim().isNotEmpty &&
          _shouldOpenSummaryPage(tool)) {
        _currentChapter = _currentChapter!.copyWith(
          generatedOutput: _studioResult,
          generatedOutputTool: tool.name,
        );
        _centerTab = CenterPanelTab.summary;
        _persistLocal();
      }
    } catch (e) {
      if (!AccountSession.instance.isCurrent(token) ||
          _currentChapter?.id != chapterId) {
        return;
      }
      _studioError = e.toString().replaceFirst('Exception: ', '');
      debugPrint('Studio tool error: $e');
    } finally {
      if (AccountSession.instance.isCurrent(token)) {
        _isProcessing = false;
        notifyListeners();
      }
    }
  }

  Future<void> _applyNotebookStudioTool(StudioToolType tool) async {
    _isProcessing = true;
    notifyListeners();

    try {
      var formatted = '';

      if (tool == StudioToolType.formatTranscript) {
        final sourceText = noteText.trim();
        if (sourceText.isEmpty) {
          _studioError = '沒有可排版的筆記內容';
          return;
        }

        final preserveMarkdown = notebookHasMarkdown(
          noteText: sourceText,
          segmentTexts: segments.map((s) => s.content).toList(),
        );
        final transcript = buildFormatSource(
          segments,
          blocks,
          preserveMarkdown: preserveMarkdown,
        );

        final token = AccountSession.instance.capture();
        final chapterId = _currentChapter!.id;
        try {
          formatted = await _apiService.applyAiCorrection(
            instruction: autoFormatInstruction(
              courseName: _courseName ?? _currentChapter!.courseName,
              terminology: _courseTerminology,
              preserveMarkdown: preserveMarkdown,
              hasImageMarkers: interiorBlockAnchors(
                segments,
                blocks,
              ).isNotEmpty,
            ),
            transcript: transcript,
            preserveMarkdown: preserveMarkdown,
            actionLabel: '自動排版',
          );
        } catch (e) {
          debugPrint('AI format fallback to local: $e');
        }
        if (!AccountSession.instance.isCurrent(token) ||
            _currentChapter?.id != chapterId) {
          return;
        }

        if (formatted.trim().isEmpty && !preserveMarkdown) {
          formatted = formatTranscriptLocallyWithMarkers(segments, blocks);
        }

        formatted = polishFormattedTranscript(
          formatted,
          preserveMarkdown: preserveMarkdown,
        );

        if (formatted.trim().isEmpty) {
          _studioError = '排版失敗，請確認 n8n ai-fix 工作流是否運行';
          return;
        }

        _applyFormattedTranscriptText(formatted);
        _studioResult = stripImageMarkers(formatted);
        _centerTab = CenterPanelTab.notebook;
        _persistLocal();
        _studioError = null;
      } else {
        _studioError = '尚未支援此筆記工具';
      }
    } catch (e) {
      _studioError = e.toString().replaceFirst('Exception: ', '');
      debugPrint('Notebook studio tool error: $e');
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  void _clearStudioState() {
    _activeStudioTool = null;
    _studioResult = null;
    _studioError = null;
  }

  Future<void> applyAiCorrection(String instruction) async {
    if (_currentChapter == null || aiContext.trim().isEmpty) return;

    _isProcessing = true;
    _currentError = null;
    _activeStudioTool = StudioToolType.refine;
    _studioResult = null;
    _studioError = null;
    notifyListeners();

    final token = AccountSession.instance.capture();
    final chapterId = _currentChapter!.id;
    try {
      final fixedText = await _apiService.applyAiCorrection(
        instruction: instruction,
        transcript: aiContext,
      );
      if (!AccountSession.instance.isCurrent(token) ||
          _currentChapter?.id != chapterId) {
        return;
      }

      final newSegments = <SpeechSegment>[];
      for (final line in fixedText.split('\n')) {
        if (line.trim().isNotEmpty) {
          newSegments.add(
            SpeechSegment(
              id: _nextLocalId(),
              content: line.trim(),
              status: 'ai_fixed',
              createdAt: DateTime.now(),
            ),
          );
        }
      }

      _saveUndoSnapshot();
      _currentChapter = _currentChapter!.copyWith(segments: newSegments);
      _persistLocal();
    } catch (e) {
      if (!AccountSession.instance.isCurrent(token) ||
          _currentChapter?.id != chapterId) {
        return;
      }
      _currentError = 'AI 修正失敗: $e';
      debugPrint('Error in AI correction: $e');
    } finally {
      if (AccountSession.instance.isCurrent(token)) {
        _isProcessing = false;
        notifyListeners();
      }
    }
  }

  Future<void> askQuestion(String question) async {
    if (_currentChapter == null || question.isEmpty) return;

    _chatHistory.add(
      ChatMessage(role: 'user', content: question, timestamp: DateTime.now()),
    );

    _isProcessing = true;
    _currentError = null;
    notifyListeners();

    final token = AccountSession.instance.capture();
    final chapterId = _currentChapter!.id;
    try {
      final context = aiContext;
      final hasChapterContent = context.trim().isNotEmpty;

      final result = await _apiService.askChapterQuestion(
        chapterId: chapterId,
        userQuestion: question,
        context: context,
        courseName: _courseName ?? _currentChapter!.courseName,
        hasChapterContent: hasChapterContent,
        terminology: _courseTerminology,
      );
      if (!AccountSession.instance.isCurrent(token) ||
          _currentChapter?.id != chapterId) {
        return;
      }

      _chatHistory.add(
        ChatMessage(
          role: 'ai',
          content: result.answer,
          timestamp: DateTime.now(),
          chapterQa: hasChapterContent,
          sources: enrichChatSources(
            result.sources,
            _currentChapter!.segments,
            _currentChapter!.blocks,
          ),
        ),
      );
    } catch (e) {
      if (!AccountSession.instance.isCurrent(token) ||
          _currentChapter?.id != chapterId) {
        return;
      }
      final message = e.toString().replaceFirst('Exception: ', '');
      final isLocalError =
          message.contains('筆記內容為空') ||
          message.contains('章節內容為空') ||
          message.contains('缺少 context') ||
          message.contains('尚無筆記');
      final isQuota =
          message.contains('429') ||
          message.contains('quota') ||
          message.contains('Too Many Requests') ||
          (message.contains('配額') && !message.contains('n8n 回傳空白'));
      final isRespondIssue =
          message.contains('空白內容') ||
          message.contains('Invalid JSON') ||
          message.contains('Respond');
      _chatHistory.add(
        ChatMessage(
          role: 'ai',
          content: isLocalError
              ? '❌ $message'
              : isQuota
              ? '❌ Gemini API 配額已用完（429）。'
                    '免費版每分鐘約 20 次請求，請稍候 1–2 分鐘再試，'
                    '或到 n8n 換成付費 API Key / 其他模型。'
              : isRespondIssue
              ? '❌ n8n Respond 節點設定錯誤。'
                    'Respond With 選 JSON，Body 填物件表達式 '
                    '{ answer: output, sources: [] }，'
                    '不要用 JSON.stringify。'
              : '❌ 對話失敗：$message',
          timestamp: DateTime.now(),
        ),
      );
      _currentError = '提問失敗: $e';
      debugPrint('Error asking question: $e');
    } finally {
      if (AccountSession.instance.isCurrent(token)) {
        _isProcessing = false;
        notifyListeners();
      }
    }
  }

  void undo() {
    if (_currentChapter == null || _undoStack.isEmpty || _isProcessing) return;

    _redoStack.add(_snapshot());
    _applySnapshot(_undoStack.removeLast());
  }

  void redo() {
    if (_currentChapter == null || _redoStack.isEmpty || _isProcessing) return;

    _undoStack.add(_snapshot());
    _applySnapshot(_redoStack.removeLast());
  }

  /// 段落與圖片／連結（含錨點）一起保存，復原時被刪的區塊與圖片位置都能回來
  _EditSnapshot _snapshot() {
    final chapter = _currentChapter!;
    return (
      segments: List.unmodifiable(chapter.segments),
      blocks: List.unmodifiable(chapter.blocks),
    );
  }

  void _saveUndoSnapshot() {
    if (_currentChapter == null || _isRecording) return;

    _undoStack.add(_snapshot());
    if (_undoStack.length > _maxUndoSteps) _undoStack.removeAt(0);
    _redoStack.clear();
  }

  static const _maxUndoSteps = 100;

  void _applySnapshot(_EditSnapshot snapshot) {
    if (_currentChapter == null) return;

    // 仍存在的區塊沿用目前版本（OCR／摘要結果可能在快照後才完成），只還原位置
    final current = {for (final b in _currentChapter!.blocks) b.id: b};
    final restoredPending = <String>[];
    final blocks = snapshot.blocks.map((saved) {
      final now = current[saved.id];
      if (now != null) {
        return now.copyWith(
          insertAfterSegmentCount: saved.insertAfterSegmentCount,
        );
      }
      if (saved.status == NoteBlockStatus.processing) {
        restoredPending.add(saved.id);
      }
      return saved;
    }).toList();

    _currentChapter = _currentChapter!.copyWith(
      segments: [...snapshot.segments],
      blocks: blocks,
    );
    _lastTypingAt = null;
    _lastTypingRunStart = null;
    _historyRevision++;
    _persistLocal();
    notifyListeners();

    for (final id in restoredPending) {
      unawaited(_processBlock(id));
    }
  }

  void _clearSegmentHistory() {
    _undoStack.clear();
    _redoStack.clear();
    _lastTypingAt = null;
    _lastTypingRunStart = null;
  }

  Future<void> _persistClosedEventKeys() async {
    final chapterId = _closedEventChapterId ?? _currentChapter?.id;
    if (chapterId == null || chapterId.isEmpty) return;
    await ClosedEventStore.instance.replace(chapterId, _closedEventKeys);
  }

  String? _speechEventKey(String? sessionId, String? source, String? eventId) {
    if (sessionId == null || sessionId.isEmpty) return null;
    if (source == null || source.isEmpty) return null;
    if (eventId == null || eventId.isEmpty) return null;
    return '$sessionId|$source|$eventId';
  }

  bool _segmentsContainEvent(
    List<SpeechSegment> segments,
    String? sessionId,
    String? source,
    String? eventId,
  ) {
    return segments.any(
      (segment) =>
          segment.sessionId == sessionId &&
          segment.source == source &&
          segment.eventId == eventId,
    );
  }

  /// 測試入口：走正式排版寫回，不呼叫模型。
  @visibleForTesting
  void applyFormattedTranscriptForTest(String formattedText) {
    _applyFormattedTranscriptText(formattedText);
  }

  void _applyFormattedTranscriptText(String formatted) {
    final chapter = _currentChapter;
    if (chapter == null) return;
    final applied = applyFormattedTranscript(
      oldSegments: chapter.segments,
      blocks: chapter.blocks,
      formattedText: formatted,
    );
    _saveUndoSnapshot();
    _closeMissingEventKeys(chapter.segments, applied.segments);
    _currentChapter = chapter.copyWith(
      segments: applied.segments,
      blocks: applied.blocks,
    );
    _persistLocal();
    notifyListeners();
  }

  void _closeMissingEventKeys(
    List<SpeechSegment> before,
    List<SpeechSegment> after,
  ) {
    for (final segment in before) {
      final key = _speechEventKey(
        segment.sessionId,
        segment.source,
        segment.eventId,
      );
      if (key == null) continue;
      final stillPresent = after.any(
        (item) =>
            item.sessionId == segment.sessionId &&
            item.source == segment.source &&
            item.eventId == segment.eventId,
      );
      if (!stillPresent) _closedEventKeys.add(key);
    }
    unawaited(_persistClosedEventKeys());
  }

  void setRecordingStatus(bool isRecording) {
    final wasRecording = _isRecording;
    _isRecording = isRecording;
    // 錄音新增的段落不在快照裡，錄音前的復原步驟若還留著會把錄好的內容一併蓋掉
    if (!wasRecording && isRecording) _clearSegmentHistory();
    if (wasRecording && !isRecording) {
      _persistLocal();
    }
    notifyListeners();
  }

  void clearError() {
    _currentError = null;
    notifyListeners();
  }

  void clearChatHistory() {
    _chatHistory = [];
    notifyListeners();
  }
}
