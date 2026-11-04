import 'dart:async';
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
import '../services/api_service.dart';
import '../services/panel_layout_store.dart';
import '../viewmodels/editor_viewmodel.dart';
import '../viewmodels/course_viewmodel.dart';
import '../widgets/studio_panel.dart';
import '../widgets/voice_input_panel.dart';
import '../widgets/course_list_panel.dart';
import '../widgets/course_create_wizard.dart';
import '../widgets/chapter_create_wizard.dart';
import '../utils/chapter_markdown_export.dart';
import '../utils/file_download.dart';
import '../utils/web_port_hint.dart';
import '../services/recent_session_store.dart';

class SpeechEditorScreen extends StatefulWidget {
  final CourseChapter? courseChapter;
  final String courseName;
  final String? selectedCourseId;
  final Course? course;

  const SpeechEditorScreen({
    super.key,
    this.courseChapter,
    this.courseName = '智慧檢索助理',
    this.selectedCourseId,
    this.course,
  });

  @override
  State<SpeechEditorScreen> createState() => _SpeechEditorScreenState();
}

class _SpeechEditorScreenState extends State<SpeechEditorScreen> {
  late SpeechRecordingService _recordingService;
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
    final selectedCourse = widget.course ??
        (widget.selectedCourseId != null
            ? store.findCourseById(widget.selectedCourseId!)
            : null);

    final currentSessionId = widget.courseChapter?.id ?? '1777933770339';
    _editorViewModel.loadChapter(
      currentSessionId,
      widget.courseName,
      mode: widget.courseChapter?.mode,
      chapterName: widget.courseChapter?.name,
    );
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
      onTextUpdated: (tempText) {
        _liveTextNotifier.value = tempText;
      },
      onSegmentCommitted: (content, fullContext, {replaceLast = false}) {
        _editorViewModel.addSpeechSegment(
          content,
          fullContext,
          replaceLast: replaceLast,
        );
      },
      onStatusChanged: (isRecording) {
        _editorViewModel.setRecordingStatus(isRecording);
      },
      terminology: selectedCourse?.terminology ?? const [],
      courseName: selectedCourse?.name ?? widget.courseName,
      localeId: selectedCourse?.language.sttLocaleHint ?? 'zh-TW',
    );
  }

  void _syncRecordingSpeechHints(Course? course) {
    _recordingService.updateSpeechHints(
      terminology: course?.terminology ?? _editorViewModel.courseTerminology,
      courseName: course?.name ?? _editorViewModel.courseName ?? widget.courseName,
      localeId: course?.language.sttLocaleHint ??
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

    final draft = await ChapterCreateWizard.show(context, courseName: course.name);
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

    if (!_editorViewModel.hasUnsavedCloudChanges) return true;

    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('尚未同步雲端'),
        content: const Text(
          '本章節已儲存在本機，但尚未上傳至雲端。要離開前先同步嗎？',
        ),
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
    _showMessage('↩ 已還原至排版／編輯前');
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

    ImageSource? source;
    if (kIsWeb) {
      source = ImageSource.gallery;
    } else {
      source = await showModalBottomSheet<ImageSource>(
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
                title: const Text('從相簿選擇'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('拍照'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
            ],
          ),
        ),
      );
    }

    if (source == null || !mounted) return;

    try {
      final picked = source == ImageSource.camera
          ? await NoteImagePickerService.pickFromCamera()
          : await NoteImagePickerService.pickFromGallery();
      if (picked == null || !mounted) return;

      await _editorViewModel.addImageBlock(picked.bytes, picked.name);
      _showMessage(
        _editorViewModel.isRecording
            ? '✅ 已插入圖片（在目前語音位置），背景分析中…'
            : '✅ 已新增圖片，正在 OCR 分析…',
      );
    } on MissingPluginException {
      _showMessage(
        '❌ 圖片插件尚未載入。請完全停止 App，再重新執行 flutter run（不可只用 Hot Reload）',
      );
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
  void _handleSelectChapter(Course course, int chapterIndex) {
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
          listenable: _courseViewModel,
          builder: (context, _) {
            final courseName =
                _courseViewModel.selectedCourse?.name ?? widget.courseName;
            final chapterName =
                _courseViewModel.selectedChapter?.name ??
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
                        Tooltip(
                          message: _editorViewModel.cloudSyncTooltip,
                          child: Icon(
                            _editorViewModel.hasUnsavedCloudChanges
                                ? Icons.cloud_off_outlined
                                : Icons.cloud_done_outlined,
                            size: 20,
                            color: _editorViewModel.hasUnsavedCloudChanges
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
                              _editorViewModel.hasUnsavedCloudChanges
                                  ? Icons.cloud_upload_outlined
                                  : Icons.cloud_sync_outlined,
                            ),
                            tooltip: _editorViewModel.cloudSyncTooltip,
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
        listenable: Listenable.merge([_editorViewModel, _courseViewModel]),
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
                  generatedOutputTool: _editorViewModel.generatedOutputTool,
                  scrollController: _voiceScrollController,
                  summaryScrollController: _summaryScrollController,
                  timelineScrollController: _timelineScrollController,
                  highlightAnchorListenable: _editorViewModel.noteAnchorHighlight,
                  onTimelineItemTap: _handleTimelineItemTap,
                  onShowBlockInTimeline: _handleShowBlockInTimeline,
                  chapterMode: _editorViewModel.chapterMode,
                  showChapterGuide: _editorViewModel.showChapterGuide,
                  onDismissChapterGuide: _editorViewModel.dismissChapterGuide,
                  sttStatusListenable: _recordingService.sttStatus,
                  courseName: _editorViewModel.courseName ?? widget.courseName,
                  hasNoteContent: _editorViewModel.hasContent,
                  onSuggestedQuestion: _askSuggestedQuestion,
                  onToggleRecording: _handleToggleRecording,
                  onNoteChanged: _editorViewModel.updateNoteText,
                  onCenterTabChanged: _editorViewModel.setCenterTab,
                  onAddContent: _handleAddContent,
                  onRemoveBlock: _handleRemoveBlock,
                  onRetryBlock: _handleRetryBlock,
                  canUndo: _editorViewModel.canUndo,
                  canRedo: _editorViewModel.canRedo,
                  onUndo: _handleUndo,
                  onRedo: _handleRedo,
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
                courseName: _editorViewModel.courseName ?? widget.courseName,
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
