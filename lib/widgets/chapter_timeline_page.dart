import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/note_anchor.dart';
import '../models/note_block.dart';
import '../models/speech_segment.dart';
import '../theme/app_theme.dart';
import 'notebook_document.dart';

/// 課堂時間軸：依語音段序穿插投影片 / 連結
class ChapterTimelinePage extends StatefulWidget {
  final List<SpeechSegment> segments;
  final List<NoteBlock> blocks;
  final ScrollController scrollController;
  final ValueChanged<NoteAnchorTarget>? onItemTap;
  final NoteAnchorTarget? highlightedAnchor;

  const ChapterTimelinePage({
    super.key,
    required this.segments,
    required this.blocks,
    required this.scrollController,
    this.onItemTap,
    this.highlightedAnchor,
  });

  @override
  State<ChapterTimelinePage> createState() => _ChapterTimelinePageState();
}

class _ChapterTimelinePageState extends State<ChapterTimelinePage> {
  NoteAnchorTarget? _lastScrolledAnchor;

  List<NoteBlock> get _mediaBlocks => widget.blocks
      .where(
        (b) => b.type == NoteBlockType.image || b.type == NoteBlockType.link,
      )
      .toList();

  @override
  void didUpdateWidget(ChapterTimelinePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.highlightedAnchor != oldWidget.highlightedAnchor) {
      _scheduleScrollToHighlight();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scheduleScrollToHighlight());
  }

  void _scheduleScrollToHighlight() {
    final anchor = widget.highlightedAnchor;
    if (anchor == null || anchor == _lastScrolledAnchor) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final items = _buildTimelineItems();
      final index = items.indexWhere(
        (item) => item.anchor != null && item.anchor == anchor,
      );
      if (index < 0 || !widget.scrollController.hasClients) return;
      _lastScrolledAnchor = anchor;
      widget.scrollController.animateTo(
        (index * 96.0).clamp(
          0.0,
          widget.scrollController.position.maxScrollExtent,
        ),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.segments.isEmpty && _mediaBlocks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.timeline_outlined,
                size: 48,
                color: AppColors.textMuted.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 16),
              const Text(
                '尚無時間軸內容',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '錄音或插入投影片後，這裡會依上課順序顯示語音與圖片',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: AppColors.textMuted.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final items = _buildTimelineItems();

    return ListView.builder(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 20, 32),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final isLast = index == items.length - 1;
        return _TimelineRow(
          item: item,
          showConnector: !isLast,
          highlighted: _isHighlighted(item),
          onTap: item.anchor == null
              ? null
              : () => widget.onItemTap?.call(item.anchor!),
        );
      },
    );
  }

  bool _isHighlighted(_TimelineItem item) {
    final anchor = widget.highlightedAnchor;
    if (anchor == null || item.anchor == null) return false;
    return anchor == item.anchor;
  }

  List<_TimelineItem> _buildTimelineItems() {
    final mediaBlocks = _mediaBlocks;
    final items = <_TimelineItem>[];

    void addBlocks(int anchor) {
      for (final block in NotebookDocument.blocksAfterSegment(
        mediaBlocks,
        widget.segments.length,
        anchor,
      )) {
        items.add(_TimelineItem.block(block));
      }
    }

    addBlocks(0);
    for (var i = 0; i < widget.segments.length; i++) {
      items.add(_TimelineItem.segment(i, widget.segments[i]));
      addBlocks(i + 1);
    }

    return items;
  }
}

class _TimelineItem {
  final NoteAnchorTarget? anchor;
  final SpeechSegment? segment;
  final int? segmentIndex;
  final NoteBlock? block;

  _TimelineItem._({
    this.anchor,
    this.segment,
    this.segmentIndex,
    this.block,
  });

  factory _TimelineItem.segment(int index, SpeechSegment segment) {
    return _TimelineItem._(
      anchor: NoteAnchorTarget.segment(index),
      segment: segment,
      segmentIndex: index,
    );
  }

  factory _TimelineItem.block(NoteBlock block) {
    return _TimelineItem._(
      anchor: NoteAnchorTarget.block(block.id),
      block: block,
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final _TimelineItem item;
  final bool showConnector;
  final bool highlighted;
  final VoidCallback? onTap;

  const _TimelineRow({
    required this.item,
    required this.showConnector,
    required this.highlighted,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                _TimelineDot(highlighted: highlighted, item: item),
                if (showConnector)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: highlighted
                          ? AppColors.accent.withValues(alpha: 0.55)
                          : AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: showConnector ? 14 : 0),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(12),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: highlighted
                          ? AppColors.accent.withValues(alpha: 0.12)
                          : AppColors.surfaceElevated.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: highlighted
                            ? AppColors.accent.withValues(alpha: 0.65)
                            : AppColors.border,
                      ),
                    ),
                    child: item.segment != null
                        ? _SegmentBody(
                            index: item.segmentIndex!,
                            segment: item.segment!,
                          )
                        : _BlockBody(block: item.block!),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineDot extends StatelessWidget {
  final bool highlighted;
  final _TimelineItem item;

  const _TimelineDot({required this.highlighted, required this.item});

  @override
  Widget build(BuildContext context) {
    final isSegment = item.segment != null;
    return Container(
      width: highlighted ? 14 : 12,
      height: highlighted ? 14 : 12,
      margin: const EdgeInsets.only(top: 14),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: highlighted
            ? AppColors.accent
            : isSegment
            ? AppColors.accentTeal.withValues(alpha: 0.85)
            : AppColors.accent.withValues(alpha: 0.75),
        border: Border.all(
          color: highlighted ? AppColors.accent : AppColors.border,
          width: highlighted ? 2 : 1,
        ),
      ),
      child: isSegment
          ? null
          : Icon(
              item.block?.type == NoteBlockType.link
                  ? Icons.link
                  : Icons.image_outlined,
              size: 7,
              color: Colors.white,
            ),
    );
  }
}

class _SegmentBody extends StatelessWidget {
  final int index;
  final SpeechSegment segment;

  const _SegmentBody({required this.index, required this.segment});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.mic_none, size: 14, color: AppColors.accentTeal),
            const SizedBox(width: 6),
            Text(
              '第 ${index + 1} 段',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.accentTeal,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SelectableText(
          segment.content,
          style: const TextStyle(
            fontSize: 14,
            height: 1.55,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _BlockBody extends StatelessWidget {
  final NoteBlock block;

  const _BlockBody({required this.block});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              block.type == NoteBlockType.link
                  ? Icons.link
                  : Icons.image_outlined,
              size: 14,
              color: AppColors.accent,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                block.name ?? (block.type == NoteBlockType.link ? '連結' : '投影片'),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accent,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        if (block.type == NoteBlockType.image &&
            block.content.isNotEmpty &&
            block.status == NoteBlockStatus.ready) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: _TimelineThumb(block: block),
          ),
        ] else if (block.type == NoteBlockType.link) ...[
          const SizedBox(height: 8),
          Text(
            block.content,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        if (block.extractedText?.trim().isNotEmpty ?? false) ...[
          const SizedBox(height: 8),
          Text(
            block.extractedText!.trim(),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              height: 1.45,
              color: AppColors.textMuted.withValues(alpha: 0.95),
            ),
          ),
        ],
      ],
    );
  }
}

class _TimelineThumb extends StatelessWidget {
  final NoteBlock block;

  const _TimelineThumb({required this.block});

  @override
  Widget build(BuildContext context) {
    try {
      final bytes = base64Decode(block.content);
      return Image.memory(
        Uint8List.fromList(bytes),
        height: 120,
        width: double.infinity,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    } catch (_) {
      return _placeholder();
    }
  }

  Widget _placeholder() {
    return Container(
      height: 80,
      color: AppColors.surfaceElevated,
      alignment: Alignment.center,
      child: const Icon(Icons.broken_image_outlined, color: AppColors.textMuted),
    );
  }
}
