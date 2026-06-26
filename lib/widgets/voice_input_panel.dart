import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/chapter.dart';
import '../models/course.dart';
import '../models/speech_segment.dart';
import '../models/note_block.dart';
import '../theme/app_theme.dart';
import 'notebook_line.dart';
import 'embedded_note_block.dart';
import '../models/note_anchor.dart';
import 'chapter_summary_page.dart';
import 'chapter_timeline_page.dart';
import 'notebook_document.dart';
import 'notebook_paper.dart';
import 'notebook_markdown_body.dart';
import 'empty_chapter_guide.dart';
import '../utils/markdown_heuristics.dart';

enum NoteContentAction { image, link }

/// 中間面板：筆記本 + 摘要頁
class VoiceInputPanel extends StatefulWidget {
  final List<SpeechSegment> segments;
  final List<NoteBlock> blocks;
  final String noteText;
  final bool isRecording;
  final ValueListenable<String> liveTextListenable;
  final bool isProcessing;
  final CenterPanelTab centerTab;
  final String? generatedOutput;
  final String? generatedOutputTool;
  final ScrollController scrollController;
  final ScrollController summaryScrollController;
  final ScrollController timelineScrollController;
  final ValueListenable<NoteAnchorTarget?> highlightAnchorListenable;
  final ValueChanged<NoteAnchorTarget>? onTimelineItemTap;
  final ValueChanged<NoteAnchorTarget>? onShowBlockInTimeline;
  final ChapterMode chapterMode;
  final bool showChapterGuide;
  final VoidCallback? onDismissChapterGuide;
  final ValueListenable<String>? sttStatusListenable;
  final String? courseName;
  final bool hasNoteContent;
  final ValueChanged<String>? onSuggestedQuestion;
  final VoidCallback onToggleRecording;
  final ValueChanged<String> onNoteChanged;
  final ValueChanged<CenterPanelTab> onCenterTabChanged;
  final ValueChanged<NoteContentAction>? onAddContent;
  final ValueChanged<String>? onRemoveBlock;
  final ValueChanged<String>? onRetryBlock;
  final bool canUndo;
  final bool canRedo;
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;

  const VoiceInputPanel({
    super.key,
    required this.segments,
    this.blocks = const [],
    required this.noteText,
    required this.isRecording,
    required this.liveTextListenable,
    required this.isProcessing,
    required this.centerTab,
    this.generatedOutput,
    this.generatedOutputTool,
    required this.scrollController,
    required this.summaryScrollController,
    required this.timelineScrollController,
    required this.highlightAnchorListenable,
    this.onTimelineItemTap,
    this.onShowBlockInTimeline,
    this.chapterMode = ChapterMode.liveLecture,
    this.showChapterGuide = false,
    this.onDismissChapterGuide,
    this.sttStatusListenable,
    this.courseName,
    this.hasNoteContent = false,
    this.onSuggestedQuestion,
    required this.onToggleRecording,
    required this.onNoteChanged,
    required this.onCenterTabChanged,
    this.onAddContent,
    this.onRemoveBlock,
    this.onRetryBlock,
    this.canUndo = false,
    this.canRedo = false,
    this.onUndo,
    this.onRedo,
  });

  @override
  State<VoiceInputPanel> createState() => _VoiceInputPanelState();
}

class _VoiceInputPanelState extends State<VoiceInputPanel> {
  late TextEditingController _noteController;
  final FocusNode _noteFocus = FocusNode();
  final Map<String, GlobalKey> _anchorKeys = {};
  bool _markdownPreview = false;

  GlobalKey _anchorKey(NoteAnchorTarget anchor) =>
      _anchorKeys.putIfAbsent(anchor.cacheKey, GlobalKey.new);

  bool _isAnchorHighlighted(NoteAnchorTarget anchor) {
    final current = widget.highlightAnchorListenable.value;
    return current != null && current == anchor;
  }

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(text: widget.noteText);
    widget.highlightAnchorListenable.addListener(_onHighlightAnchorChanged);
    _noteFocus.addListener(_onNoteFocusChanged);
  }

  @override
  void didUpdateWidget(VoiceInputPanel oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!widget.isRecording &&
        !_noteFocus.hasFocus &&
        widget.noteText != _noteController.text) {
      _noteController.text = widget.noteText;
    }

    if (!oldWidget.isRecording && widget.isRecording) {
      _noteFocus.unfocus();
      _markdownPreview = false;
    }
  }

  @override
  void dispose() {
    widget.highlightAnchorListenable.removeListener(_onHighlightAnchorChanged);
    _noteFocus.removeListener(_onNoteFocusChanged);
    _noteController.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  void _onNoteFocusChanged() {
    if (_noteFocus.hasFocus && _markdownPreview) {
      setState(() => _markdownPreview = false);
    }
  }

  void _onHighlightAnchorChanged() {
    if (!mounted) return;
    setState(() {});
    final anchor = widget.highlightAnchorListenable.value;
    if (anchor == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToAnchor(anchor));
  }

  void _scrollToAnchor(NoteAnchorTarget anchor) {
    final key = _anchorKeys[anchor.cacheKey];
    final context = key?.currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
      alignment: 0.15,
    );
  }

  Widget _wrapAnchor({
    required NoteAnchorTarget anchor,
    required Widget child,
    EdgeInsets padding = EdgeInsets.zero,
  }) {
    final highlighted = _isAnchorHighlighted(anchor);
    return AnimatedContainer(
      key: _anchorKey(anchor),
      duration: const Duration(milliseconds: 220),
      padding: padding,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: highlighted
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: AppColors.accent.withValues(alpha: 0.1),
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.55),
              ),
            )
          : null,
      child: Padding(
        padding: highlighted ? const EdgeInsets.all(8) : EdgeInsets.zero,
        child: child,
      ),
    );
  }

  bool get _notebookHasMarkdown => notebookHasMarkdown(
        noteText: widget.noteText,
        segmentTexts: widget.segments.map((s) => s.content).toList(),
      );

  bool get _showMarkdownPreview =>
      _markdownPreview &&
      _notebookHasMarkdown &&
      !widget.isRecording &&
      !_noteFocus.hasFocus;

  Widget _buildSegmentContent(String content) {
    if (_showMarkdownPreview && looksLikeMarkdown(content)) {
      return NotebookMarkdownBody(data: content);
    }
    return SelectableText(
      content,
      style: const TextStyle(
        fontSize: 16,
        height: 1.65,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget _buildNotebookView() {
    final mediaBlocks = widget.blocks
        .where(
          (b) => b.type == NoteBlockType.image || b.type == NoteBlockType.link,
        )
        .toList();
    final hasInterleaved = mediaBlocks.isNotEmpty;

    return NotebookScrollArea(
      scrollController: widget.scrollController,
      builder: (minHeight) {
        const lineHeight = 16.0 * 1.65;
        final minLines = (minHeight / lineHeight).floor().clamp(14, 120);

        if (!hasInterleaved) {
          if (_showMarkdownPreview) {
            return GestureDetector(
              onTap: () {
                setState(() => _markdownPreview = false);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _noteFocus.requestFocus();
                });
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NotebookMarkdownBody(data: _noteController.text),
                  const SizedBox(height: 8),
                  Text(
                    '點一下筆記可繼續編輯',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.showChapterGuide && widget.noteText.trim().isEmpty)
                EmptyChapterGuide(
                  mode: widget.chapterMode,
                  onDismiss: widget.onDismissChapterGuide ?? () {},
                  onStartRecording: widget.chapterMode == ChapterMode.liveLecture
                      ? widget.onToggleRecording
                      : null,
                ),
              if (_notebookHasMarkdown && !_showMarkdownPreview)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: widget.isProcessing
                          ? null
                          : () => setState(() => _markdownPreview = true),
                      icon: const Icon(Icons.article_outlined, size: 18),
                      label: const Text('Markdown 預覽'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.accent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ),
                ),
              TextField(
                controller: _noteController,
                focusNode: _noteFocus,
                maxLines: null,
                minLines: minLines,
                enabled: !widget.isProcessing,
                cursorColor: AppColors.accent,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  height: 1.65,
                ),
                decoration: NotebookPaper.notebookInputDecoration(
                  hintText: widget.noteText.isEmpty
                      ? '點擊「開始」錄音，或直接在此輸入筆記…'
                      : null,
                  hintStyle: TextStyle(
                    color: AppColors.textMuted.withValues(alpha: 0.8),
                    fontSize: 16,
                    height: 1.65,
                  ),
                ),
                onChanged: widget.onNoteChanged,
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.showChapterGuide &&
                widget.segments.isEmpty &&
                mediaBlocks.isEmpty)
              EmptyChapterGuide(
                mode: widget.chapterMode,
                onDismiss: widget.onDismissChapterGuide ?? () {},
                onStartRecording: widget.chapterMode == ChapterMode.liveLecture
                    ? widget.onToggleRecording
                    : null,
              ),
            ...NotebookDocument.buildInterleaved(
              segments: widget.segments,
              blocks: mediaBlocks,
              segmentBuilder: (index, segment) => _wrapAnchor(
                anchor: NoteAnchorTarget.segment(index),
                child: _buildSegmentContent(segment.content),
              ),
              anchorBlocksBuilder: (anchor, anchorBlocks) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.start,
                  children: anchorBlocks
                      .map(
                        (b) => _wrapAnchor(
                          anchor: NoteAnchorTarget.block(b.id),
                          child: _buildInlineBlock(b),
                        ),
                      )
                      .toList(),
                ),
              ),
              blockBuilder: (block) => _wrapAnchor(
                anchor: NoteAnchorTarget.block(block.id),
                child: _buildInlineBlock(block),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildInlineBlock(NoteBlock block, {bool pending = false}) {
    return EmbeddedNoteBlock(
      key: ValueKey('note_block_${block.id}'),
      block: block,
      compact: true,
      onRemove: widget.onRemoveBlock == null
          ? null
          : () => widget.onRemoveBlock!(block.id),
      onRetry: widget.onRetryBlock == null
          ? null
          : () => widget.onRetryBlock!(block.id),
      onTapImage: block.type == NoteBlockType.image
          ? () => _showImagePreview(context, block)
          : null,
      onShowInTimeline: widget.onShowBlockInTimeline == null
          ? null
          : () => widget.onShowBlockInTimeline!(
                NoteAnchorTarget.block(block.id),
              ),
      showLocalOnlyBadge:
          block.type == NoteBlockType.image && block.content.isNotEmpty,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceCenter,
      child: Column(
        children: [
          _buildToolbar(),
          Expanded(
            child: widget.isRecording
                ? _buildRecordingView()
                : _buildMainContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent() {
    if (widget.centerTab == CenterPanelTab.summary) {
      return ChapterSummaryPage(
        generatedOutput: widget.generatedOutput,
        generatedOutputTool: widget.generatedOutputTool,
        blocks: widget.blocks,
        scrollController: widget.summaryScrollController,
        isProcessing: widget.isProcessing,
        hasNoteContent: widget.hasNoteContent,
        courseName: widget.courseName,
        onSuggestedQuestion: widget.onSuggestedQuestion,
      );
    }
    if (widget.centerTab == CenterPanelTab.timeline) {
      return ChapterTimelinePage(
        segments: widget.segments,
        blocks: widget.blocks,
        scrollController: widget.timelineScrollController,
        highlightedAnchor: widget.highlightAnchorListenable.value,
        onItemTap: widget.onTimelineItemTap,
      );
    }
    return _buildNotebookView();
  }

  Widget _buildToolbar() {
    final editing = !widget.isRecording;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          if (editing) ...[
            _CenterTabChip(
              label: '筆記',
              icon: Icons.edit_note_outlined,
              selected: widget.centerTab == CenterPanelTab.notebook,
              onTap: () => widget.onCenterTabChanged(CenterPanelTab.notebook),
            ),
            const SizedBox(width: 6),
            _CenterTabChip(
              label: '時間軸',
              icon: Icons.timeline_outlined,
              selected: widget.centerTab == CenterPanelTab.timeline,
              onTap: () => widget.onCenterTabChanged(CenterPanelTab.timeline),
            ),
            const SizedBox(width: 6),
            _CenterTabChip(
              label: '摘要',
              icon: Icons.summarize_outlined,
              selected: widget.centerTab == CenterPanelTab.summary,
              onTap: () => widget.onCenterTabChanged(CenterPanelTab.summary),
            ),
            Container(
              width: 1,
              height: 22,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              color: AppColors.border,
            ),
          ],
          IconButton(
            onPressed: widget.canUndo && !widget.isProcessing && editing
                ? widget.onUndo
                : null,
            icon: const Icon(Icons.undo, size: 20),
            tooltip: '復原',
            color: AppColors.textSecondary,
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: widget.canRedo && !widget.isProcessing && editing
                ? widget.onRedo
                : null,
            icon: const Icon(Icons.redo, size: 20),
            tooltip: '重做',
            color: AppColors.textSecondary,
            visualDensity: VisualDensity.compact,
          ),
          if (widget.isRecording) ...[
            Container(
              width: 1,
              height: 22,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              color: AppColors.border,
            ),
            const Icon(Icons.circle, color: AppColors.recording, size: 8),
            const SizedBox(width: 6),
            _RecordingStats(
              segmentCount: widget.segments.length,
              imageCount: widget.blocks
                  .where((b) => b.type == NoteBlockType.image)
                  .length,
              sttStatusListenable: widget.sttStatusListenable,
            ),
            IconButton(
              onPressed: widget.isProcessing
                  ? null
                  : () => widget.onAddContent?.call(NoteContentAction.image),
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
              tooltip: '插入圖片（插入在目前語音位置）',
              color: AppColors.textSecondary,
              visualDensity: VisualDensity.compact,
            ),
          ] else if (widget.centerTab == CenterPanelTab.notebook) ...[
            if (_notebookHasMarkdown) ...[
              IconButton(
                onPressed: widget.isProcessing
                    ? null
                    : () {
                        setState(() {
                          _markdownPreview = !_markdownPreview;
                          if (!_markdownPreview) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              _noteFocus.requestFocus();
                            });
                          }
                        });
                      },
                icon: Icon(
                  _showMarkdownPreview
                      ? Icons.edit_note_outlined
                      : Icons.article_outlined,
                  size: 20,
                ),
                tooltip: _showMarkdownPreview ? '編輯原文' : 'Markdown 預覽',
                color: _showMarkdownPreview
                    ? AppColors.accent
                    : AppColors.textSecondary,
                visualDensity: VisualDensity.compact,
              ),
            ],
            Container(
              width: 1,
              height: 22,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              color: AppColors.border,
            ),
            IconButton(
              onPressed: widget.isProcessing
                  ? null
                  : () => widget.onAddContent?.call(NoteContentAction.link),
              icon: const Icon(Icons.link, size: 20),
              tooltip: '插入連結',
              color: AppColors.textSecondary,
              visualDensity: VisualDensity.compact,
            ),
            IconButton(
              onPressed: widget.isProcessing
                  ? null
                  : () => widget.onAddContent?.call(NoteContentAction.image),
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
              tooltip: '插入圖片',
              color: AppColors.textSecondary,
              visualDensity: VisualDensity.compact,
            ),
          ],
          const Spacer(),
          if (widget.chapterMode == ChapterMode.review)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Chip(
                avatar: Icon(
                  ChapterMode.review.icon,
                  size: 14,
                  color: AppColors.accentTeal,
                ),
                label: const Text('複習模式', style: TextStyle(fontSize: 11)),
                backgroundColor: AppColors.accentTeal.withValues(alpha: 0.12),
                side: BorderSide.none,
                visualDensity: VisualDensity.compact,
              ),
            ),
          if (widget.chapterMode != ChapterMode.review)
            ElevatedButton.icon(
            onPressed: widget.isProcessing ? null : widget.onToggleRecording,
            icon: Icon(widget.isRecording ? Icons.stop : Icons.mic, size: 18),
            label: Text(widget.isRecording ? '停止' : '開始'),
            style: ElevatedButton.styleFrom(
              backgroundColor: widget.isRecording
                  ? AppColors.recording
                  : AppColors.accent,
              foregroundColor: const Color(0xFF131314),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordingView() {
    final mediaBlocks = widget.blocks
        .where(
          (b) => b.type == NoteBlockType.image || b.type == NoteBlockType.link,
        )
        .toList();

    return NotebookScrollArea(
      scrollController: widget.scrollController,
      builder: (minHeight) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _RecordingAnchoredContent(
              segments: widget.segments,
              blocks: mediaBlocks,
              blockBuilder: _buildInlineBlock,
            ),
            ValueListenableBuilder<String>(
              valueListenable: widget.liveTextListenable,
              builder: (context, liveText, _) {
                return NotebookLine(
                  content: liveText.isEmpty ? '正在聽取…' : liveText,
                  isLive: true,
                  isFirst: widget.segments.isEmpty && mediaBlocks.isEmpty,
                );
              },
            ),
            if (widget.isRecording && mediaBlocks.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '已插入 ${mediaBlocks.length} 個圖片／連結，停止錄音後會固定在目前語音位置',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted.withValues(alpha: 0.85),
                  ),
                ),
              ),
            SizedBox(height: minHeight * 0.02),
          ],
        );
      },
    );
  }

  void _showImagePreview(BuildContext context, NoteBlock block) {
    try {
      final bytes = base64Decode(block.content);
      showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          backgroundColor: AppColors.surfaceElevated,
          insetPadding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900, maxHeight: 700),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          block.name ?? '圖片',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.close,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: InteractiveViewer(
                    child: Image.memory(
                      Uint8List.fromList(bytes),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (_) {}
  }
}

/// 錄音中已固定的段落與圖片（與即時文字分離，避免 STT 更新時閃爍）
class _RecordingAnchoredContent extends StatelessWidget {
  final List<SpeechSegment> segments;
  final List<NoteBlock> blocks;
  final Widget Function(NoteBlock block, {bool pending}) blockBuilder;

  const _RecordingAnchoredContent({
    required this.segments,
    required this.blocks,
    required this.blockBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: NotebookDocument.buildInterleaved(
        segments: segments,
        blocks: blocks,
        segmentBuilder: (index, segment) => NotebookLine(
          key: ValueKey('segment_${segment.id}'),
          content: segment.content,
          isLive: false,
          status: segment.status,
          isFirst: index == 0 && blocks.isEmpty,
        ),
        blockBuilder: (block) => blockBuilder(block, pending: true),
      ),
    );
  }
}

class _CenterTabChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _CenterTabChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? AppColors.accent : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? AppColors.accent : AppColors.textSecondary,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordingStats extends StatelessWidget {
  final int segmentCount;
  final int imageCount;
  final ValueListenable<String>? sttStatusListenable;

  const _RecordingStats({
    required this.segmentCount,
    required this.imageCount,
    this.sttStatusListenable,
  });

  @override
  Widget build(BuildContext context) {
    if (sttStatusListenable == null) {
      return _statsText('listening');
    }
    return ValueListenableBuilder<String>(
      valueListenable: sttStatusListenable!,
      builder: (context, status, _) => _statsText(status),
    );
  }

  Widget _statsText(String status) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$segmentCount 段 · $imageCount 圖',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
        if (status == 'reconnecting') ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'STT 重連',
              style: TextStyle(fontSize: 10, color: AppColors.accent),
            ),
          ),
        ],
      ],
    );
  }
}
