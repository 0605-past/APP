import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../services/note_image_picker_service.dart';
import '../models/course.dart';
import '../models/studio_tool.dart';
import '../models/chapter.dart';
import '../models/chat_source.dart';
import '../models/note_anchor.dart';
import '../theme/app_theme.dart';
import '../services/course_store.dart';
import '../services/speech_recording_service.dart';
import '../services/lecture_audio_recorder.dart';
import '../services/teacher_filter_service.dart';
import '../models/lecture_session_log.dart';
import '../services/api_service.dart';
import '../services/panel_layout_store.dart';
import '../viewmodels/editor_viewmodel.dart';
import '../viewmodels/course_viewmodel.dart';
import '../widgets/studio_panel.dart';
import '../widgets/note_camera_capture_dialog.dart';
import '../widgets/voice_input_panel.dart';
import '../widgets/course_list_panel.dart';
import '../widgets/course_create_wizard.dart';
import '../widgets/chapter_create_wizard.dart';
import '../widgets/save_note_target_dialog.dart';
import '../utils/chapter_markdown_export.dart';
import '../utils/file_download.dart';
import '../utils/web_port_hint.dart';
import '../services/recent_session_store.dart';
import '../services/account_session.dart';

class SpeechEditorScreen extends StatefulWidget {
  final CourseChapter? courseChapter;
  final String courseName;
  final String? selectedCourseId;
  final Course? course;

  /// 從首頁「筆記」進入：先記錄，離開時才選擇存到哪個課程章節
  final bool quickNote;

  const SpeechEditorScreen({
    super.key,
    this.courseChapter,
    this.courseName = '智慧檢索助理',
    this.selectedCourseId,
    this.course,
    this.quickNote = false,
  });

  @override
  State<SpeechEditorScreen> createState() => _SpeechEditorScreenState();
}

class _SpeechEditorScreenState extends State<SpeechEditorScreen> {
  late SpeechRecordingService _recordingService;
  final LectureAudioRecorder _audioRecorder = LectureAudioRecorder();
  final LectureSessionLog _sessionLog = LectureSessionLog();

  /// 錄音時同步存原始音檔與時間戳（研究／聲紋實驗用）
  bool _archiveAudio = false;

  /// 老師聲紋過濾：錄音時只保留像老師的句子（需要本機 Python 伺服器）
  final TeacherFilterService _teacherFilter = TeacherFilterService();
  bool _teacherFilterEnabled = false;
  bool _teacherLocked = false;
  final List<FilteredSegment> _filtered = [];
  Future<void> _filterQueue = Future.value();
  TeacherLabel? _lastDecision;
  bool _filterWarned = false;
  late EditorViewModel _editorViewModel;
  late CourseViewModel _courseViewModel;
  late ApiService _apiService;

  final TextEditingController _refinementController = TextEditingController();
  final ScrollController _historyScrollController = ScrollController();
  final ScrollController _chatScrollController = ScrollController();
  final ScrollController _voiceScrollController = ScrollController();
  final ScrollController _summaryScrollController = ScrollController();
  final ScrollController _timelineScrollController = ScrollController();
  final ScrollController _studioResultScrollController = ScrollController();

  final ValueNotifier<String> _liveTextNotifier = ValueNotifier('');
  bool _leftPanelExpanded = true;
  bool _rightPanelExpanded = true;

  @override
  void initState() {
    super.initState();

    // 初始化服務
    _apiService = ApiService();
    _editorViewModel = EditorViewModel(apiService: _apiService);
    _courseViewModel = CourseViewModel(apiService: _apiService);

    unawaited(_loadPanelLayout());
    unawaited(CourseStore.instance.ensureLoaded());

    final store = CourseStore.instance;
    final selectedCourse =
        widget.course ??
        (widget.selectedCourseId != null
            ? store.findCourseById(widget.selectedCourseId!)
            : null);

    if (widget.quickNote) {
      _editorViewModel.startDraft();
    } else {
      final currentSessionId = widget.courseChapter?.id ?? '1777933770339';
      _editorViewModel.loadChapter(
        currentSessionId,
        widget.courseName,
        mode: widget.courseChapter?.mode,
        chapterName: widget.courseChapter?.name,
      );
    }
    if (selectedCourse != null) {
      _editorViewModel.setCourseContext(selectedCourse);
    }
    if (widget.courseChapter != null) {
      unawaited(
        RecentSessionStore.instance.save(
          RecentSession(
            courseId: selectedCourse?.id ?? widget.selectedCourseId ?? '',
            courseName: widget.courseName,
            chapterId: widget.courseChapter!.id,
            chapterName: widget.courseChapter!.name,
          ),
        ),
      );
    }
    _courseViewModel.loadCourses(
      selectedCourse: selectedCourse,
      selectedChapter: widget.courseChapter,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showWebPortHintIfNeeded(context);
    });

    // 初始化錄音服務
    _recordingService = SpeechRecordingService(
      onTrace: (kind, detail) => _sessionLog.addTrace(kind, detail),
      onNotice: (message) {
        if (mounted) _showMessage(message);
      },
      asrSessionProvider: () async {
        // Whisper 辨識與老師聲紋共用同一個音訊串流場次
        final error = await _teacherFilter.ensureStarted();
        final sid = _teacherFilter.sessionId;
        if (error != null || sid == null) {
          // 沒開伺服器是常態（只用 Chrome 辨識），不用吵使用者
          return null;
        }
        return AsrSession(baseUrl: _teacherFilter.baseUrl, sessionId: sid);
      },
      onTextUpdated: (tempText) {
        _liveTextNotifier.value = tempText;
        _sessionLog.onLiveText(tempText);
      },
      onSegmentCommitted: (
        content,
        fullContext, {
        replaceLast = false,
        dropBefore = 0,
        audioStart,
        audioEnd,
        sessionId,
        source,
        eventId,
        eventRevision,
        isFinal = true,
      }) {
        _sessionLog.onCommit(
          content,
          replaceLast: replaceLast,
          dropBefore: dropBefore,
        );
        if (_teacherLocked && _teacherFilter.isActive) {
          final entry = _sessionLog.entries.isEmpty
              ? null
              : _sessionLog.entries.last;
          _enqueueFilteredCommit(
            content,
            fullContext,
            replaceLast,
            dropBefore,
            // Whisper 有精確的音訊時間；Chrome 只能用「文字出現／存檔」的時間近似並放寬
            audioStart != null
                ? _teacherFilter.wallAt(audioStart)
                : (entry == null
                      ? null
                      : _sessionLog.wallTime(entry.startMs - 1500)),
            audioEnd != null
                ? _teacherFilter.wallAt(audioEnd)
                : (entry == null
                      ? null
                      : _sessionLog.wallTime(entry.committedMs + 300)),
            sessionId: sessionId,
            source: source,
            eventId: eventId,
            eventRevision: eventRevision,
            isFinal: isFinal,
            segmentAudioStart: audioStart,
            segmentAudioEnd: audioEnd,
          );
          return;
        }
        _lastDecision = TeacherLabel.teacher;
        _editorViewModel.addSpeechSegment(
          content,
          fullContext,
          replaceLast: replaceLast,
          dropBefore: dropBefore,
          sessionId: sessionId,
          source: source,
          eventId: eventId,
          eventRevision: eventRevision,
          isFinal: isFinal,
          audioStart: audioStart,
          audioEnd: audioEnd,
        );
      },
      onStatusChanged: (isRecording) {
        _editorViewModel.setRecordingStatus(isRecording);
        if (isRecording) {
          _sessionLog.begin();
          if (_archiveAudio) unawaited(_startAudioArchive());
          if (_teacherFilterEnabled) unawaited(_startTeacherFilter());
        } else {
          unawaited(_finishAudioArchive());
          unawaited(_stopTeacherFilter());
        }
      },
      terminology: selectedCourse?.terminology ?? const [],
      courseName: selectedCourse?.name ?? widget.courseName,
      localeId: selectedCourse?.language.sttLocaleHint ?? 'zh-TW',
    );

    AccountSession.instance.attachEditor(
      stopRecording: _stopRecordingForLogout,
      flushEditor: () async {
        await _editorViewModel.saveChapterOnExit();
        return !_editorViewModel.hasUnsavedCloudChanges;
      },
    );
  }

  Future<void> _stopRecordingForLogout() async {
    if (_recordingService.isRecording) {
      _recordingService.toggleRecording();
      for (var i = 0; i < 80 && _recordingService.isRecording; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    await _finishAudioArchive();
    await _teacherFilter.stop();
    _filtered.clear();
    _teacherLocked = false;
  }

  // ───────── 老師聲紋過濾 ─────────

  Future<void> _startTeacherFilter() async {
    setState(() {
      _filtered.clear();
      _teacherLocked = false;
    });
    _lastDecision = null;
    _filterWarned = false;
    // 若 Whisper 已經建立場次就沿用，不要重開串流
    final error = await _teacherFilter.ensureStarted();
    if (!mounted) return;
    if (error != null) {
      _showMessage('$error（先照常記錄，不過濾）');
      return;
    }
    _showMessage('老師聲紋過濾已啟動：老師開始講課時，請按「這是老師」');
  }

  Future<void> _stopTeacherFilter() async {
    await _filterQueue;
    await _teacherFilter.stop();
    if (!mounted) return;
    setState(() => _teacherLocked = false);
  }

  Future<void> _lockTeacher() async {
    if (!_teacherFilter.isActive) {
      _showMessage('老師聲紋過濾尚未啟動');
      return;
    }
    final result = await _teacherFilter.lock();
    if (!mounted) return;
    if (result.ok) setState(() => _teacherLocked = true);
    _showMessage(result.message);
  }

  void _toggleTeacherFilter() {
    if (_editorViewModel.isRecording) return;
    setState(() => _teacherFilterEnabled = !_teacherFilterEnabled);
    _showMessage(
      _teacherFilterEnabled
          ? '已開啟老師聲紋過濾：錄音時按「這是老師」後，只保留老師的句子（需先啟動聲紋伺服器）'
          : '已關閉老師聲紋過濾',
    );
  }

  /// 鎖定老師後，每一句都先問伺服器是不是老師；用佇列保證順序不亂
  void _enqueueFilteredCommit(
    String content,
    String fullContext,
    bool replaceLast,
    int dropBefore,
    DateTime? start,
    DateTime? end, {
    String? sessionId,
    String? source,
    String? eventId,
    int? eventRevision,
    bool isFinal = true,
    double? segmentAudioStart,
    double? segmentAudioEnd,
  }) {
    _filterQueue = _filterQueue.then((_) async {
      TeacherLabel decision;
      double? score;
      final reuse = replaceLast && _lastDecision != null;
      if (reuse) {
        // STT 只是修正上一句文字，沿用上一句的判斷
        decision = _lastDecision!;
      } else if (start == null || end == null) {
        decision = TeacherLabel.uncertain;
      } else {
        try {
          final r = await _teacherFilter.classify(start, end);
          decision = r.label;
          score = r.score;
        } catch (_) {
          decision = TeacherLabel.teacher; // 伺服器故障時寧可多收，也不要漏筆記
          if (!_filterWarned) {
            _filterWarned = true;
            _showMessage('老師聲紋伺服器沒有回應，暫時不過濾（內容照常收進筆記）');
          }
        }
      }
      if (!mounted) return;
      switch (decision) {
        case TeacherLabel.teacher:
        case TeacherLabel.uncertain:
          _editorViewModel.addSpeechSegment(
            content,
            fullContext,
            replaceLast: reuse && _lastDecision != TeacherLabel.other,
            dropBefore: reuse && _lastDecision != TeacherLabel.other
                ? dropBefore
                : 0,
            status: decision == TeacherLabel.uncertain ? 'uncertain' : 'speech',
            sessionId: sessionId,
            source: source,
            eventId: eventId,
            eventRevision: eventRevision,
            isFinal: isFinal,
            audioStart: segmentAudioStart,
            audioEnd: segmentAudioEnd,
          );
        case TeacherLabel.other:
          if (reuse && _filtered.isNotEmpty) {
            _filtered.last.text = content;
          } else {
            _filtered.add(
              FilteredSegment(text: content, score: score, at: DateTime.now()),
            );
          }
      }
      _lastDecision = decision;
      setState(() {});
    });
  }

  Future<void> _showFilteredDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surfaceElevated,
          title: Text('已過濾的句子（${_filtered.length}）'),
          content: SizedBox(
            width: 520,
            height: 420,
            child: _filtered.isEmpty
                ? const Center(child: Text('目前沒有被過濾的句子'))
                : ListView.separated(
                    itemCount: _filtered.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final item = _filtered[_filtered.length - 1 - i];
                      final t = item.at;
                      String two(int v) => v.toString().padLeft(2, '0');
                      return ListTile(
                        dense: true,
                        title: Text(item.text),
                        subtitle: Text(
                          '${two(t.hour)}:${two(t.minute)}:${two(t.second)}'
                          '${item.score == null ? '' : '  · 相似度 ${item.score!.toStringAsFixed(2)}'}',
                        ),
                        trailing: item.restored
                            ? const Text('已加入')
                            : TextButton(
                                onPressed: () {
                                  _editorViewModel.addSpeechSegment(
                                    item.text,
                                    item.text,
                                  );
                                  item.restored = true;
                                  setDialogState(() {});
                                },
                                child: const Text('加入筆記'),
                              ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('關閉'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startAudioArchive() async {
    final ok = await _audioRecorder.start();
    if (!ok) {
      _showMessage(
        '無法開啟錄音存檔：${_audioRecorder.lastError ?? '請確認麥克風權限'}（即時逐字稿不受影響）',
      );
    }
  }

  /// 停止錄音後，提供音檔與時間戳 JSON 下載
  Future<void> _finishAudioArchive() async {
    if (!_archiveAudio) {
      // 沒開錄音存檔時，仍提供辨識過程的診斷記錄，方便找出漏字／斷線原因
      if (!mounted || _sessionLog.trace.isEmpty) return;
      final started = _sessionLog.startedAt ?? DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final name =
          'stt_trace_${started.year}${two(started.month)}${two(started.day)}_'
          '${two(started.hour)}${two(started.minute)}${two(started.second)}.json';
      final diag = const JsonEncoder.withIndent('  ').convert(
        _sessionLog.toJson(
          courseName: _editorViewModel.courseName ?? widget.courseName,
          chapterName: _courseViewModel.selectedChapter?.name ?? '診斷',
        ),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(minutes: 3),
          content: const Text('本次辨識的診斷記錄（沒開錄音存檔，只含文字事件）'),
          action: SnackBarAction(
            label: '下載診斷記錄',
            onPressed: () async {
              final saved = await downloadTextFile(name, diag);
              if (!mounted) return;
              _showMessage(saved ? '已下載 $name' : '此平台不支援下載');
            },
          ),
        ),
      );
      return;
    }
    final clip = await _audioRecorder.stop();
    if (!mounted || (clip == null && _sessionLog.isEmpty)) return;

    final chapterName =
        _courseViewModel.selectedChapter?.name ??
        widget.courseChapter?.name ??
        '課堂錄音';
    final courseName = _editorViewModel.courseName ?? widget.courseName;
    final started = _sessionLog.startedAt ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp =
        '${started.year}${two(started.month)}${two(started.day)}_'
        '${two(started.hour)}${two(started.minute)}${two(started.second)}';
    final safeName = chapterName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final base = 'lecture_${safeName}_$stamp';
    final audioFile = clip == null ? null : '$base.${clip.extension}';

    final json = const JsonEncoder.withIndent('  ').convert(
      _sessionLog.toJson(
        courseName: courseName,
        chapterName: chapterName,
        audioFile: audioFile,
        audioMime: clip?.mimeType,
        audioDurationMs: clip?.durationMs,
      ),
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(minutes: 3),
        content: Text(
          clip == null
              ? '錄音存檔沒有取得音訊：${_audioRecorder.lastError ?? '原因不明'}，仍可下載時間戳記錄'
              : '錄音存檔完成（${(clip.durationMs / 1000).round()} 秒）',
        ),
        action: SnackBarAction(
          label: '下載音檔＋時間戳',
          onPressed: () async {
            if (clip != null) {
              await downloadBytesFile(audioFile!, clip.bytes, clip.mimeType);
            }
            final saved = await downloadTextFile('$base.json', json);
            if (!mounted) return;
            _showMessage(saved ? '已下載 $base' : '此平台不支援下載，已複製時間戳 JSON');
          },
        ),
      ),
    );
  }

  void _toggleArchiveAudio() {
    if (_editorViewModel.isRecording) return;
    setState(() => _archiveAudio = !_archiveAudio);
    _showMessage(
      _archiveAudio
          ? '已開啟錄音存檔：下次錄音會同時保存原始音訊與時間戳'
          : '已關閉錄音存檔',
    );
  }

  void _syncRecordingSpeechHints(Course? course) {
    _recordingService.updateSpeechHints(
      terminology: course?.terminology ?? _editorViewModel.courseTerminology,
      courseName:
          course?.name ?? _editorViewModel.courseName ?? widget.courseName,
      localeId:
          course?.language.sttLocaleHint ??
          _editorViewModel.courseLanguage.sttLocaleHint,
    );
  }

  Future<void> _loadPanelLayout() async {
    await PanelLayoutStore.instance.load();
    if (!mounted) return;
    final left = PanelLayoutStore.instance.leftExpanded;
    final right = PanelLayoutStore.instance.rightExpanded;
    if (left != _leftPanelExpanded || right != _rightPanelExpanded) {
      setState(() {
        _leftPanelExpanded = left;
        _rightPanelExpanded = right;
      });
    }
  }

  void _toggleLeftPanel() {
    setState(() => _leftPanelExpanded = !_leftPanelExpanded);
    unawaited(PanelLayoutStore.instance.setLeftExpanded(_leftPanelExpanded));
  }

  void _toggleRightPanel() {
    setState(() => _rightPanelExpanded = !_rightPanelExpanded);
    unawaited(PanelLayoutStore.instance.setRightExpanded(_rightPanelExpanded));
  }

  @override
  void dispose() {
    AccountSession.instance.detachEditor();
    unawaited(_editorViewModel.saveChapterOnExit());
    _refinementController.dispose();
    _historyScrollController.dispose();
    _chatScrollController.dispose();
    _voiceScrollController.dispose();
    _summaryScrollController.dispose();
    _timelineScrollController.dispose();
    _studioResultScrollController.dispose();
    _liveTextNotifier.dispose();
    _recordingService.dispose();
    _audioRecorder.dispose();
    unawaited(_teacherFilter.stop());
    _editorViewModel.dispose();
    _courseViewModel.dispose();
    super.dispose();
  }

  // 從資料庫(經由 n8n) 載入內容 - 已移至 ViewModel
  /// 輔助方法：滾動到底部
  void _scrollToBottom(ScrollController controller) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (controller.hasClients && mounted) {
        controller.animateTo(
          controller.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// 輔助方法：顯示 SnackBar 訊息
  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// 顯示新增課程精靈
  Future<void> _showAddCourseDialog() async {
    final draft = await CourseCreateWizard.show(context);
    if (draft == null) return;

    await _courseViewModel.addCourse(
      name: draft.name,
      description: draft.description,
      semester: draft.semester,
      language: draft.language,
      terminology: draft.terminology,
    );
    _showMessage('✅ 課程已新增');
  }

  /// 顯示新增章節精靈
  Future<void> _showAddChapterDialog(Course course) async {
    if (_editorViewModel.isRecording) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('無法新增章節'),
          content: const Text('請先停止錄音後，再新增章節。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('確定'),
            ),
          ],
        ),
      );
      return;
    }

    final draft = await ChapterCreateWizard.show(
      context,
      courseName: course.name,
    );
    if (draft == null) return;

    final keepChapterId = _editorViewModel.currentChapter?.id;
    final chapter = await _courseViewModel.addChapter(
      course,
      draft.name,
      mode: draft.mode,
    );
    if (chapter == null) return;

    final updatedCourse = CourseStore.instance.findCourseById(course.id);
    if (keepChapterId != null && updatedCourse != null) {
      for (final c in updatedCourse.chapters) {
        if (c.id == keepChapterId) {
          _courseViewModel.selectChapter(c);
          break;
        }
      }
    }

    _showMessage('✅ 章節「${chapter.name}」已建立');
  }

  /// 處理點擊「開始/停止錄音」按鈕
  void _handleToggleRecording() {
    if (!_editorViewModel.isRecording &&
        _editorViewModel.chapterMode == ChapterMode.review) {
      _showMessage('複習模式不提供錄音，請使用摘要與問答');
      return;
    }
    _recordingService.toggleRecording();
  }

  /// 處理工作室工具選擇
  void _handleStudioToolSelected(StudioToolType tool) async {
    await _editorViewModel.selectStudioTool(tool);
    if (tool.needsInput) return;
    if (tool.appliesToNotebook) {
      _scrollToBottom(_voiceScrollController);
      return;
    }
    if (_editorViewModel.hasGeneratedOutput) {
      _scrollToBottom(_summaryScrollController);
    } else {
      _scrollToBottom(_studioResultScrollController);
    }
  }

  void _openSummaryPage() {
    _editorViewModel.setCenterTab(CenterPanelTab.summary);
    _scrollToBottom(_summaryScrollController);
  }

  void _openNotebookPage() {
    _editorViewModel.setCenterTab(CenterPanelTab.notebook);
    _scrollToBottom(_voiceScrollController);
  }

  void _handleSourceTap(ChatSource source) {
    _editorViewModel.jumpToSource(source);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_editorViewModel.centerTab == CenterPanelTab.timeline) {
        _scrollToBottom(_timelineScrollController);
      } else {
        _scrollToBottom(_voiceScrollController);
      }
    });
  }

  void _handleTimelineItemTap(NoteAnchorTarget target) {
    _editorViewModel.jumpToAnchor(target);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_editorViewModel.centerTab == CenterPanelTab.timeline) {
        _scrollToBottom(_timelineScrollController);
      } else {
        _scrollToBottom(_voiceScrollController);
      }
    });
  }

  void _handleShowBlockInTimeline(NoteAnchorTarget target) {
    _editorViewModel.showAnchorInTimeline(target);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToBottom(_timelineScrollController);
    });
  }

  /// 快速筆記有內容時，詢問是否儲存；回傳 true 代表可以離開／切換
  Future<bool> _resolveDraftBeforeLeaving({String action = '離開'}) async {
    if (!_editorViewModel.isDraft || !_editorViewModel.hasContent) return true;

    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('要儲存這份筆記嗎？'),
        content: Text('這份筆記還沒有歸入任何課程，$action後未儲存的內容將會消失。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'stay'),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'discard'),
            child: const Text('不儲存'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'save'),
            child: const Text('儲存'),
          ),
        ],
      ),
    );
    if (!mounted) return false;
    if (choice == 'discard') return true;
    if (choice == 'save') return _saveDraftToCourse();
    return false;
  }

  /// 選擇課程／章節（可新增）並把快速筆記存進去
  Future<bool> _saveDraftToCourse() async {
    await CourseStore.instance.ensureLoaded();
    if (!mounted) return false;
    final target = await SaveNoteTargetDialog.show(
      context,
      courses: _courseViewModel.courses,
    );
    if (target == null || !mounted) return false;

    var course = target.course;
    course ??= await _courseViewModel.addCourse(name: target.newCourseName);
    if (course == null) {
      _showMessage('❌ 新增課程失敗');
      return false;
    }

    var chapter = target.chapter;
    chapter ??= await _courseViewModel.addChapter(
      course,
      target.newChapterName,
    );
    if (chapter == null) {
      _showMessage('❌ 新增章節失敗');
      return false;
    }
    course = CourseStore.instance.findCourseById(course.id) ?? course;

    final synced = await _editorViewModel.saveDraftToChapter(
      course: course,
      chapter: chapter,
    );
    if (!mounted) return true;

    _courseViewModel.selectCourse(course);
    _courseViewModel.selectChapter(chapter);
    _syncRecordingSpeechHints(course);
    unawaited(
      RecentSessionStore.instance.save(
        RecentSession(
          courseId: course.id,
          courseName: course.name,
          chapterId: chapter.id,
          chapterName: chapter.name,
        ),
      ),
    );
    unawaited(CourseStore.instance.touchChapter(course.id, chapter.id));
    _showMessage(
      synced
          ? '✅ 已存到「${course.name} / ${chapter.name}」'
          : '已存到「${course.name} / ${chapter.name}」（本機），雲端同步失敗',
    );
    return true;
  }

  Future<bool> _confirmLeaveIfNeeded() async {
    if (_editorViewModel.isRecording) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('錄音進行中'),
          content: const Text('離開前請先停止錄音，否則可能遺失未儲存的語音內容。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('留下'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('仍要離開'),
            ),
          ],
        ),
      );
      return ok ?? false;
    }

    if (_editorViewModel.isDraft) return _resolveDraftBeforeLeaving();
    if (!_editorViewModel.hasUnsavedCloudChanges) return true;

    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('尚未同步雲端'),
        content: const Text('本章節已儲存在本機，但尚未上傳至雲端。要離開前先同步嗎？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'stay'),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'leave'),
            child: const Text('直接離開'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'save'),
            child: const Text('同步後離開'),
          ),
        ],
      ),
    );

    if (choice == 'save') {
      final ok = await _editorViewModel.saveChapter();
      if (!mounted) return false;
      if (ok) {
        _showMessage('✅ 已同步至雲端');
        return true;
      }
      _showMessage('❌ 雲端同步失敗，本機內容仍保留');
      return false;
    }
    return choice == 'leave';
  }

  Future<void> _handleExportChapter() async {
    final chapter = _editorViewModel.currentChapter;
    if (chapter == null || !chapter.hasNoteContent) {
      _showMessage('尚無可匯出的章節內容');
      return;
    }

    final chapterName =
        _courseViewModel.selectedChapter?.name ??
        widget.courseChapter?.name ??
        chapter.id;
    final markdown = exportChapterMarkdown(chapter, chapterTitle: chapterName);
    final filename =
        '${chapterName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.md';

    final downloaded = await downloadTextFile(filename, markdown);
    if (!mounted) return;
    _showMessage(downloaded ? '已下載 $filename' : '已複製章節 Markdown 到剪貼簿');
  }

  Future<void> _askSuggestedQuestion(String question) async {
    _refinementController.text = question;
    await _handleAskQuestion();
  }

  Future<void> _handleQuickInsertImage() async {
    if (_editorViewModel.isProcessing) return;
    if (_editorViewModel.chapterMode == ChapterMode.review) {
      _showMessage('複習模式請使用摘要與問答');
      return;
    }
    await _handleAddImage();
  }

  Future<void> _handleAskQuestion() async {
    final question = _refinementController.text.trim();
    if (question.isEmpty) {
      _showMessage('請輸入提問');
      return;
    }
    _refinementController.clear();
    await _editorViewModel.askQuestion(question);
    _scrollToBottom(_chatScrollController);
  }

  /// 處理復原 AI 精煉
  void _handleUndo() {
    _editorViewModel.undo();
    _showMessage('↩ 已復原上一步');
  }

  /// 處理重做 AI 精煉
  void _handleRedo() {
    _editorViewModel.redo();
    _showMessage("↪ 已重做");
  }

  Future<void> _handleAddContent(NoteContentAction action) async {
    if (_editorViewModel.isProcessing) return;
    switch (action) {
      case NoteContentAction.image:
        await _handleAddImage();
      case NoteContentAction.link:
        if (_editorViewModel.isRecording) {
          _showMessage('錄音中請先插入圖片；連結請停止錄音後再加入');
          return;
        }
        await _handleAddLink();
    }
  }

  Future<void> _handleAddLink() async {
    if (_editorViewModel.isRecording || _editorViewModel.isProcessing) return;

    final controller = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        title: const Text('插入連結'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'https://…',
            prefixIcon: Icon(Icons.link),
          ),
          keyboardType: TextInputType.url,
          onSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('加入'),
          ),
        ],
      ),
    );

    if (url == null || url.isEmpty || !mounted) return;

    await _editorViewModel.addLinkBlock(url);
    _showMessage('已加入連結，正在分析…');
  }

  Future<void> _handleAddImage() async {
    if (_editorViewModel.isProcessing) return;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(kIsWeb ? '從本機選擇' : '從相簿選擇'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('拍攝投影片或白板'),
              subtitle: const Text('使用電腦鏡頭或 USB 攝像頭'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );

    if (source == null || !mounted) return;

    try {
      if (!mounted) return;
      final PickedNoteImage? picked;
      if (source == ImageSource.camera) {
        if (kIsWeb) {
          picked = await showNoteCameraCaptureDialog(context);
        } else {
          picked = await NoteImagePickerService.pickFromCamera();
        }
      } else {
        picked = await NoteImagePickerService.pickFromGallery();
      }
      if (!mounted) return;
      if (picked == null || !mounted) return;

      await _editorViewModel.addImageBlock(picked.bytes, picked.name);
      _showMessage(
        _editorViewModel.isRecording
            ? '✅ 已插入圖片（在目前語音位置），背景分析中…'
            : '✅ 已新增圖片，正在 OCR 分析…',
      );
    } on MissingPluginException {
      _showMessage('❌ 圖片插件尚未載入。請完全停止 App，再重新執行 flutter run（不可只用 Hot Reload）');
    } catch (e) {
      _showMessage('❌ 無法新增圖片: $e');
    }
  }

  void _handleRemoveBlock(String blockId) {
    _editorViewModel.removeBlock(blockId);
    _showMessage('已移除內容');
  }

  Future<void> _handleRetryBlock(String blockId) async {
    await _editorViewModel.retryBlockProcessing(blockId);
    _showMessage('🔄 重新分析中…');
  }

  /// 處理點擊「儲存」按鈕
  void _handleSave() async {
    if (_editorViewModel.isDraft) {
      await _saveDraftToCourse();
      return;
    }
    final success = await _editorViewModel.saveChapter();
    if (success) {
      _showMessage("✅ 課堂內容已儲存");
    } else {
      _showMessage("❌ 儲存失敗");
    }
  }

  /// 處理選擇課程
  void _handleSelectCourse(Course course) {
    // 檢查是否正在錄音
    if (_editorViewModel.isRecording) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("無法切換課程"),
          content: const Text("請先停止錄音後，再切換到其他課程。"),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("確定"),
            ),
          ],
        ),
      );
      return;
    }

    _courseViewModel.selectCourse(course);
    _editorViewModel.setCourseContext(course);
    _syncRecordingSpeechHints(course);
  }

  /// 處理選擇章節
  Future<void> _handleSelectChapter(Course course, int chapterIndex) async {
    // 檢查是否正在錄音
    if (_editorViewModel.isRecording) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("無法切換章節"),
          content: const Text("請先停止錄音後，再切換到其他章節。"),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("確定"),
            ),
          ],
        ),
      );
      return;
    }

    final chapter = course.chapters[chapterIndex];
    if (!await _resolveDraftBeforeLeaving(action: '切換章節')) return;
    if (!mounted) return;
    _courseViewModel.selectChapter(chapter);
    _editorViewModel.setCourseContext(course);
    _syncRecordingSpeechHints(course);
    _editorViewModel.loadChapter(
      chapter.id,
      course.name,
      mode: chapter.mode,
      chapterName: chapter.name,
    );
    unawaited(
      RecentSessionStore.instance.save(
        RecentSession(
          courseId: course.id,
          courseName: course.name,
          chapterId: chapter.id,
          chapterName: chapter.name,
        ),
      ),
    );
    unawaited(CourseStore.instance.touchChapter(course.id, chapter.id));
    _scrollToBottom(_voiceScrollController);
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: {
        LogicalKeySet(
          LogicalKeyboardKey.control,
          LogicalKeyboardKey.shift,
          LogicalKeyboardKey.keyI,
        ): const _InsertImageIntent(),
      },
      child: Actions(
        actions: {
          _InsertImageIntent: CallbackAction<_InsertImageIntent>(
            onInvoke: (_) {
              unawaited(_handleQuickInsertImage());
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) async {
              if (didPop) {
                unawaited(_editorViewModel.saveChapterOnExit());
                return;
              }
              final ok = await _confirmLeaveIfNeeded();
              if (ok && context.mounted) {
                unawaited(_editorViewModel.saveChapterOnExit());
                Navigator.of(context).pop();
              }
            },
            child: Scaffold(
              backgroundColor: AppColors.background,
              appBar: AppBar(
                title: ListenableBuilder(
                  listenable: Listenable.merge([
                    _courseViewModel,
                    _editorViewModel,
                  ]),
                  builder: (context, _) {
                    final isDraft = _editorViewModel.isDraft;
                    final courseName = isDraft
                        ? '筆記'
                        : _courseViewModel.selectedCourse?.name ??
                              widget.courseName;
                    final chapterName = isDraft
                        ? '尚未歸入課程・儲存時可選擇課程與章節'
                        : _courseViewModel.selectedChapter?.name ??
                              widget.courseChapter?.name ??
                              '未選擇章節';

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          courseName,
                          style: const TextStyle(fontSize: 18),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          chapterName,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.normal,
                            color: AppColors.textSecondary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    );
                  },
                ),
                actions: [
                  ListenableBuilder(
                    listenable: _editorViewModel,
                    builder: (context, _) {
                      return _editorViewModel.hasContent
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (!_editorViewModel.isDraft)
                                  Tooltip(
                                    message: _editorViewModel.cloudSyncTooltip,
                                    child: Icon(
                                      _editorViewModel.hasUnsavedCloudChanges
                                          ? Icons.cloud_sync_outlined
                                          : Icons.cloud_done_outlined,
                                      size: 20,
                                      color:
                                          _editorViewModel
                                              .hasUnsavedCloudChanges
                                          ? AppColors.accent
                                          : AppColors.accentTeal,
                                    ),
                                  ),
                                IconButton(
                                  icon: const Icon(Icons.download_outlined),
                                  tooltip: '匯出 Markdown',
                                  onPressed: _handleExportChapter,
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(right: 16),
                                  child: IconButton(
                                    icon: Icon(
                                      _editorViewModel.isDraft
                                          ? Icons.save_outlined
                                          : _editorViewModel
                                                .hasUnsavedCloudChanges
                                          ? Icons.cloud_upload_outlined
                                          : Icons.cloud_sync_outlined,
                                    ),
                                    tooltip: _editorViewModel.isDraft
                                        ? '儲存到課程…'
                                        : _editorViewModel.cloudSyncTooltip,
                                    onPressed: _handleSave,
                                  ),
                                ),
                              ],
                            )
                          : const SizedBox();
                    },
                  ),
                ],
              ),
              body: ListenableBuilder(
                listenable: Listenable.merge([
                  _editorViewModel,
                  _courseViewModel,
                ]),
                builder: (context, _) {
                  return Row(
                    children: [
                      CourseListPanel(
                        courses: _courseViewModel.courses,
                        selectedCourse: _courseViewModel.selectedCourse,
                        selectedChapter: _courseViewModel.selectedChapter,
                        isExpanded: _leftPanelExpanded,
                        onToggleExpanded: _toggleLeftPanel,
                        onAddCourse: _showAddCourseDialog,
                        onAddChapter: _showAddChapterDialog,
                        onSelectCourse: _handleSelectCourse,
                        onSelectChapter: _handleSelectChapter,
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(
                        flex: 5,
                        child: VoiceInputPanel(
                          segments: _editorViewModel.segments,
                          blocks: _editorViewModel.blocks,
                          noteText: _editorViewModel.noteText,
                          isRecording: _editorViewModel.isRecording,
                          liveTextListenable: _liveTextNotifier,
                          isProcessing: _editorViewModel.isProcessing,
                          centerTab: _editorViewModel.centerTab,
                          generatedOutput: _editorViewModel.generatedOutput,
                          generatedOutputTool:
                              _editorViewModel.generatedOutputTool,
                          scrollController: _voiceScrollController,
                          summaryScrollController: _summaryScrollController,
                          timelineScrollController: _timelineScrollController,
                          highlightAnchorListenable:
                              _editorViewModel.noteAnchorHighlight,
                          onTimelineItemTap: _handleTimelineItemTap,
                          onShowBlockInTimeline: _handleShowBlockInTimeline,
                          chapterMode: _editorViewModel.chapterMode,
                          showChapterGuide: _editorViewModel.showChapterGuide,
                          onDismissChapterGuide:
                              _editorViewModel.dismissChapterGuide,
                          sttStatusListenable: _recordingService.sttStatus,
                          courseName:
                              _editorViewModel.courseName ?? widget.courseName,
                          hasNoteContent: _editorViewModel.hasContent,
                          onSuggestedQuestion: _askSuggestedQuestion,
                          onToggleRecording: _handleToggleRecording,
                          teacherFilterEnabled: _teacherFilterEnabled,
                          onToggleTeacherFilter: _teacherFilter.isSupported
                              ? _toggleTeacherFilter
                              : null,
                          teacherLocked: _teacherLocked,
                          filteredCount: _filtered.length,
                          onLockTeacher: _lockTeacher,
                          onShowFiltered: _showFilteredDialog,
                          archiveAudioEnabled: _archiveAudio,
                          onToggleArchiveAudio: _audioRecorder.isSupported
                              ? _toggleArchiveAudio
                              : null,
                          onNoteChanged: _editorViewModel.updateNoteText,
                          onSegmentRunChanged:
                              _editorViewModel.replaceSegmentRun,
                          onCenterTabChanged: _editorViewModel.setCenterTab,
                          onAddContent: _handleAddContent,
                          onRemoveBlock: _handleRemoveBlock,
                          onRetryBlock: _handleRetryBlock,
                          canUndo: _editorViewModel.canUndo,
                          canRedo: _editorViewModel.canRedo,
                          onUndo: _handleUndo,
                          onRedo: _handleRedo,
                          historyRevision: _editorViewModel.historyRevision,
                        ),
                      ),
                      const VerticalDivider(width: 1),
                      StudioPanel(
                        chatHistory: _editorViewModel.chatHistory,
                        isProcessing: _editorViewModel.isProcessing,
                        hasContent: _editorViewModel.hasContent,
                        isExpanded: _rightPanelExpanded,
                        onToggleExpanded: _toggleRightPanel,
                        activeTool: _editorViewModel.activeStudioTool,
                        studioResult: _editorViewModel.studioResult,
                        studioError: _editorViewModel.studioError,
                        controller: _refinementController,
                        chatScrollController: _chatScrollController,
                        resultScrollController: _studioResultScrollController,
                        onToolSelected: _handleStudioToolSelected,
                        onAskQuestion: _handleAskQuestion,
                        onOpenSummaryPage: _openSummaryPage,
                        onOpenNotebookPage: _openNotebookPage,
                        onSourceTap: _handleSourceTap,
                        hasCenterSummary: _editorViewModel.hasGeneratedOutput,
                        courseName:
                            _editorViewModel.courseName ?? widget.courseName,
                        summaryMarkdown: _editorViewModel.generatedOutput,
                        onSuggestedQuestion: _askSuggestedQuestion,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InsertImageIntent extends Intent {
  const _InsertImageIntent();
}
