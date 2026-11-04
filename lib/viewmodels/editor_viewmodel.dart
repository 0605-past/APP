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
import '../services/api_service.dart';
import '../services/chapter_content_store.dart';
import '../services/cloud_data_service.dart';
import '../utils/chapter_content_merge.dart';
import '../utils/transcript_formatter.dart';
import '../utils/text_dedupe.dart';
import '../utils/chat_source_resolver.dart';
import '../utils/markdown_heuristics.dart';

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
  final List<List<SpeechSegment>> _undoStack = [];
  final List<List<SpeechSegment>> _redoStack = [];
  StudioToolType? _activeStudioTool;
  String? _studioResult;
  String? _studioError;
  CenterPanelTab _centerTab = CenterPanelTab.notebook;
  ChapterMode _chapterMode = ChapterMode.liveLecture;
  bool _showChapterGuide = true;
  String? _courseId;
  String? _courseName;
  String? _chapterName;
  List<String> _courseTerminology = const [];
  CourseLanguage _courseLanguage = CourseLanguage.zhTW;
  DateTime? _lastCloudSyncedAt;
  int _loadGeneration = 0;
  final ValueNotifier<NoteAnchorTarget?> noteAnchorHighlight =
      ValueNotifier(null);
  Timer? _anchorHighlightTimer;

  EditorViewModel({
    required ApiService apiService,
    ChapterContentStore? contentStore,
  }) : _apiService = apiService,
       _contentStore = contentStore ?? ChapterContentStore.instance;

  Chapter? get currentChapter => _currentChapter;
  List<ChatMessage> get chatHistory => _chatHistory;
  bool get isRecording => _isRecording;
  bool get isProcessing => _isProcessing;
  String? get currentError => _currentError;
  List<SpeechSegment> get segments => _currentChapter?.segments ?? [];
  List<NoteBlock> get blocks => _currentChapter?.blocks ?? [];
  bool get canUndo => _undoStack.isNotEmpty && !_isProcessing;
  bool get canRedo => _redoStack.isNotEmpty && !_isProcessing;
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
    if (_lastCloudSyncedAt == null) return true;
    return _currentChapter!.lastUpdated.isAfter(_lastCloudSyncedAt!);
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

  void _updateBlock(String blockId, NoteBlock Function(NoteBlock block) update) {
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
    if (!_cloud.isAvailable || _currentChapter == null) return;
    try {
      final path = await _cloud.uploadImageBlock(
        chapterId: _currentChapter!.id,
        blockId: blockId,
        base64Data: base64Data,
        fileName: name,
      );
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

    _currentChapter = _currentChapter!.copyWith(
      blocks: [..._currentChapter!.blocks, block],
    );
    _persistLocal();
    notifyListeners();

    await _processBlock(block.id);
  }

  void removeBlock(String blockId) {
    if (_currentChapter == null) return;

    _currentChapter = _currentChapter!.copyWith(
      blocks: _currentChapter!.blocks.where((b) => b.id != blockId).toList(),
    );
    _persistLocal();
    notifyListeners();
  }

  Future<void> retryBlockProcessing(String blockId) async {
    _updateBlock(
      blockId,
      (b) => b.copyWith(
        status: NoteBlockStatus.processing,
        errorMessage: null,
      ),
    );
    await _processBlock(blockId);
  }

  Future<void> _processBlock(String blockId) async {
    if (_currentChapter == null) return;

    final block = _currentChapter!.blocks.firstWhere((b) => b.id == blockId);

    try {
      late final String extracted;
      switch (block.type) {
        case NoteBlockType.image:
          extracted = await _apiService.processImageBlock(
            chapterId: _currentChapter!.id,
            blockId: blockId,
            base64Data: block.content,
            name: block.name ?? 'image',
            courseName: _currentChapter!.courseName,
          );
        case NoteBlockType.link:
          extracted = await _apiService.processLinkBlock(
            chapterId: _currentChapter!.id,
            blockId: blockId,
            url: block.content,
            courseName: _currentChapter!.courseName,
          );
        default:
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
      final message = _friendlyBlockError(e);
      _updateBlock(
        blockId,
        (b) => b.copyWith(
          status: NoteBlockStatus.error,
          errorMessage: message,
        ),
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
            id: DateTime.now().microsecondsSinceEpoch.toString(),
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

  /// 停止錄音時合併片段為完整筆記
  void _consolidateNote() {
    if (_currentChapter == null || segments.isEmpty) return;

    final merged = noteText.trim();
    if (merged.isEmpty) return;

    _currentChapter = _currentChapter!.copyWith(
      segments: [
        SpeechSegment(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          content: merged,
          status: 'indexed',
          createdAt: DateTime.now(),
        ),
      ],
    );
    _persistLocal();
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

    await _contentStore.ensureLoaded();
    if (generation != _loadGeneration) return;

    final local = _contentStore.get(chapterId);
    Chapter? remote;
    try {
      final fetched = await _cloud.fetchChapterContent(chapterId);
      if (fetched != null && fetched.hasNoteContent) {
        remote = fetched;
      }
    } catch (e) {
      debugPrint('Cloud chapter load failed: $e');
    }
    if (generation != _loadGeneration) return;

    _currentChapter = pickBestChapter(
      chapterId: chapterId,
      courseName: courseName,
      local: local,
      remote: remote,
    );
    // 合併雲端 storage_url 回本機有 base64 的區塊
    if (remote != null && _currentChapter != null) {
      _currentChapter = _mergeStorageUrls(_currentChapter!, remote);
    }
    _lastCloudSyncedAt = _contentStore.cloudSyncedAt(chapterId);

    if (remote != null &&
        local != null &&
        chapterContentWeight(remote) > chapterContentWeight(local) + 50) {
      _currentError = '已從雲端還原較完整的筆記（本機快取較舊或為空）';
    } else if (remote != null && local == null && _currentChapter!.hasNoteContent) {
      _currentError = null;
      debugPrint('Chapter $chapterId restored from cloud');
    }

    if (_currentChapter!.hasNoteContent) {
      _persistLocal();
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

  /// 離開編輯器：本地快取 + 同步至 Supabase（不覆寫較完整的雲端版本）
  Future<void> saveChapterOnExit() async {
    if (_currentChapter == null) return;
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
      );
      // 上傳後把 storage_url 寫回本機章節
      final refreshed = await _cloud.fetchChapterContent(_currentChapter!.id);
      if (refreshed != null) {
        _currentChapter = _mergeStorageUrls(_currentChapter!, refreshed);
        _persistLocal();
      }
      _markCloudSynced();
      debugPrint('Auto-saved chapter ${_currentChapter!.id} to Supabase');
    } catch (e) {
      debugPrint('Auto-save to cloud failed: $e');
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
      );
      final refreshed = await _cloud.fetchChapterContent(_currentChapter!.id);
      if (refreshed != null) {
        _currentChapter = _mergeStorageUrls(_currentChapter!, refreshed);
        _persistLocal();
      }
      _markCloudSynced();
      return true;
    } catch (e) {
      _currentError = '儲存失敗: $e';
      debugPrint('Error saving chapter: $e');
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
      if (remote == null) return true;
      if (!shouldSkipCloudOverwrite(local: _currentChapter!, remote: remote)) {
        return true;
      }

      _currentChapter = _mergeStorageUrls(
        remote.copyWith(courseName: _currentChapter!.courseName),
        _currentChapter!,
      );
      _persistLocal();
      _currentError = '雲端已有較完整筆記，已保留雲端版本（未覆寫）。';
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('Cloud overwrite check skipped: $e');
      return true;
    }
  }

  /// 以雲端 storage_url 補齊本機區塊（保留本機 base64 以便離線顯示）
  Chapter _mergeStorageUrls(Chapter primary, Chapter other) {
    final urlById = <String, String>{
      for (final b in [...primary.blocks, ...other.blocks])
        if (b.storageUrl != null && b.storageUrl!.isNotEmpty) b.id: b.storageUrl!,
    };
    if (urlById.isEmpty) return primary;
    return primary.copyWith(
      blocks: primary.blocks
          .map(
            (b) => urlById.containsKey(b.id) &&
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
    notifyListeners();
  }

  void _persistLocal() {
    if (_currentChapter == null) return;
    _currentChapter = _currentChapter!.copyWith(lastUpdated: DateTime.now());
    if (hasContent) _showChapterGuide = false;
    _contentStore.save(_currentChapter!);
  }

  void addSpeechSegment(
    String content,
    String fullContext, {
    bool replaceLast = false,
  }) {
    if (_currentChapter == null) return;

    final trimmed = content.trim();
    if (trimmed.isEmpty) return;

    final segments = _currentChapter!.segments;
    if (segments.isNotEmpty) {
      final last = segments.last.content.trim();
      if (isNearDuplicateText(last, trimmed)) return;
      if (replaceLast || isLikelySttRevision(last, trimmed)) {
        final preferred = pickPreferredSttHypothesis(last, trimmed);
        if (preferred == last) return;
        final updated = segments.last.copyWith(content: preferred);
        _currentChapter = _currentChapter!.copyWith(
          segments: [...segments.sublist(0, segments.length - 1), updated],
        );
        _persistLocal();
        notifyListeners();
        return;
      }
    }

    final newSegment = SpeechSegment(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      content: trimmed,
      status: 'uploading',
      createdAt: DateTime.now(),
    );

    _currentChapter = _currentChapter!.copyWith(
      segments: [..._currentChapter!.segments, newSegment],
    );

    _persistLocal();
    notifyListeners();
    _processEmbeddingForSegment(newSegment);
  }

  Future<void> _processEmbeddingForSegment(SpeechSegment segment) async {
    try {
      final success = await _apiService.processVectorEmbedding(
        fileId: _currentChapter!.id,
        content: segment.content,
      );

      if (success) {
        _updateSegmentStatus(segment.id, 'indexed');
      }
    } catch (e) {
      _updateSegmentStatus(segment.id, 'error');
      debugPrint('Error processing embedding: $e');
    }
  }

  void _updateSegmentStatus(String segmentId, String newStatus) {
    if (_currentChapter == null) return;

    final updatedSegments = _currentChapter!.segments.map((segment) {
      if (segment.id == segmentId) {
        return segment.copyWith(status: newStatus);
      }
      return segment;
    }).toList();

    _currentChapter = _currentChapter!.copyWith(segments: updatedSegments);
    _persistLocal();
    notifyListeners();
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
          (b) =>
              b.type == NoteBlockType.image || b.type == NoteBlockType.link,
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
    final target = resolveChatSource(source, segments, blocks);
    if (target == null) return;
    jumpToAnchor(target);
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

    try {
      _studioResult = await _apiService.callStudioTool(
        tool: tool,
        chapterId: _currentChapter!.id,
        context: aiContext,
      );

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
      _studioError = e.toString().replaceFirst('Exception: ', '');
      debugPrint('Studio tool error: $e');
    } finally {
      _isProcessing = false;
      notifyListeners();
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
        final transcript = preserveMarkdown
            ? sourceText
            : buildNumberedTranscript(segments);

        try {
          formatted = await _apiService.applyAiCorrection(
            instruction: autoFormatInstruction(
              courseName: _courseName ?? _currentChapter!.courseName,
              terminology: _courseTerminology,
              preserveMarkdown: preserveMarkdown,
            ),
            transcript: transcript,
            preserveMarkdown: preserveMarkdown,
            actionLabel: '自動排版',
          );
        } catch (e) {
          debugPrint('AI format fallback to local: $e');
        }

        if (formatted.trim().isEmpty && !preserveMarkdown) {
          formatted = formatTranscriptLocally(segments);
        }

        formatted = polishFormattedTranscript(
          formatted,
          preserveMarkdown: preserveMarkdown,
        );

        if (formatted.trim().isEmpty) {
          _studioError = '排版失敗，請確認 n8n ai-fix 工作流是否運行';
          return;
        }

        final applied = applyFormattedTranscript(
          oldSegments: segments,
          blocks: blocks,
          formattedText: formatted,
        );

        _saveUndoSnapshot();
        _currentChapter = _currentChapter!.copyWith(
          segments: applied.segments,
          blocks: applied.blocks,
        );
        _studioResult = formatted;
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

    try {
      final fixedText = await _apiService.applyAiCorrection(
        instruction: instruction,
        transcript: aiContext,
      );

      final newSegments = <SpeechSegment>[];
      for (final line in fixedText.split('\n')) {
        if (line.trim().isNotEmpty) {
          newSegments.add(
            SpeechSegment(
              id: DateTime.now().microsecondsSinceEpoch.toString(),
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
      _currentError = 'AI 修正失敗: $e';
      debugPrint('Error in AI correction: $e');
    } finally {
      _isProcessing = false;
      notifyListeners();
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

    try {
      final context = aiContext;
      final hasChapterContent = context.trim().isNotEmpty;

      final result = await _apiService.askChapterQuestion(
        chapterId: _currentChapter!.id,
        userQuestion: question,
        context: context,
        courseName: _courseName ?? _currentChapter!.courseName,
        hasChapterContent: hasChapterContent,
        terminology: _courseTerminology,
      );

      _chatHistory.add(
        ChatMessage(
          role: 'ai',
          content: result.answer,
          timestamp: DateTime.now(),
          sources: enrichChatSources(
            result.sources,
            _currentChapter!.segments,
            _currentChapter!.blocks,
          ),
        ),
      );
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      final isLocalError = message.contains('筆記內容為空') ||
          message.contains('章節內容為空') ||
          message.contains('缺少 context') ||
          message.contains('尚無筆記');
      final isQuota = message.contains('429') ||
          message.contains('quota') ||
          message.contains('Too Many Requests') ||
          (message.contains('配額') && !message.contains('n8n 回傳空白'));
      final isRespondIssue = message.contains('空白內容') ||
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
      _isProcessing = false;
      notifyListeners();
    }
  }

  void undo() {
    if (_currentChapter == null || _undoStack.isEmpty || _isProcessing) return;

    _redoStack.add(_cloneSegments(_currentChapter!.segments));
    _applySegments(_undoStack.removeLast());
  }

  void redo() {
    if (_currentChapter == null || _redoStack.isEmpty || _isProcessing) return;

    _undoStack.add(_cloneSegments(_currentChapter!.segments));
    _applySegments(_redoStack.removeLast());
  }

  List<SpeechSegment> _cloneSegments(List<SpeechSegment> segments) {
    return segments
        .map(
          (segment) => SpeechSegment(
            id: segment.id,
            content: segment.content,
            status: segment.status,
            createdAt: segment.createdAt,
          ),
        )
        .toList();
  }

  void _saveUndoSnapshot() {
    if (_currentChapter == null) return;

    _undoStack.add(_cloneSegments(_currentChapter!.segments));
    _redoStack.clear();
  }

  void _applySegments(List<SpeechSegment> segments) {
    if (_currentChapter == null) return;

    _currentChapter = _currentChapter!.copyWith(segments: segments);
    _persistLocal();
    notifyListeners();
  }

  void _clearSegmentHistory() {
    _undoStack.clear();
    _redoStack.clear();
  }

  void setRecordingStatus(bool isRecording) {
    final wasRecording = _isRecording;
    _isRecording = isRecording;
    if (wasRecording && !isRecording) {
      _consolidateNote();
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
