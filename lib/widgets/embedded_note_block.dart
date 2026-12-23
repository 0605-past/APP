import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../models/note_block.dart';
import '../theme/app_theme.dart';
import '../utils/note_image_bytes.dart';

/// 嵌入筆記本中的區塊（圖片縮圖、點擊放大；OCR 描述隱藏）
class EmbeddedNoteBlock extends StatelessWidget {
  static const double compactMaxWidth = 260;
  static const double compactMaxHeight = 160;

  final NoteBlock block;
  final bool compact;
  final VoidCallback? onRemove;
  final VoidCallback? onRetry;
  final VoidCallback? onTapImage;
  final VoidCallback? onShowInTimeline;
  final bool showLocalOnlyBadge;

  const EmbeddedNoteBlock({
    super.key,
    required this.block,
    this.compact = true,
    this.onRemove,
    this.onRetry,
    this.onTapImage,
    this.onShowInTimeline,
    this.showLocalOnlyBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 4 : 16,
        vertical: compact ? 6 : 10,
      ),
      child: switch (block.type) {
        NoteBlockType.image => _buildImage(context),
        NoteBlockType.link => _buildLink(context),
        _ => const SizedBox.shrink(),
      },
    );
  }

  Widget _buildImage(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: block.status == NoteBlockStatus.ready ? onTapImage : null,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                constraints: compact
                    ? const BoxConstraints(
                        maxWidth: compactMaxWidth,
                        maxHeight: compactMaxHeight,
                      )
                    : null,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                  boxShadow: compact
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                clipBehavior: Clip.antiAlias,
                child: _buildImageBody(),
              ),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: _buildActions(context),
          ),
          if (compact && block.status == NoteBlockStatus.ready)
            Positioned(
              bottom: 6,
              left: 6,
              child: showLocalOnlyBadge
                  ? Tooltip(
                      message: '圖片僅儲存於本機，雲端同步不含圖片',
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: const Text(
                          '本機',
                          style: TextStyle(fontSize: 9, color: Colors.white70),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          if (compact && block.status == NoteBlockStatus.ready)
            Positioned(
              bottom: 6,
              right: 6,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.zoom_in, size: 12, color: Colors.white70),
                      SizedBox(width: 3),
                      Text(
                        '放大',
                        style: TextStyle(fontSize: 10, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildImageBody() {
    if (block.status == NoteBlockStatus.processing ||
        block.status == NoteBlockStatus.pending) {
      return Container(
        height: compact ? 100 : 160,
        width: compact ? compactMaxWidth : double.infinity,
        color: AppColors.surfaceElevated,
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.accent,
              ),
            ),
            SizedBox(height: 8),
            Text(
              '分析中…',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
      );
    }

    if (block.status == NoteBlockStatus.error) {
      return Container(
        height: compact ? 90 : 120,
        width: compact ? compactMaxWidth : double.infinity,
        padding: const EdgeInsets.all(10),
        color: AppColors.surfaceElevated,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.broken_image_outlined, color: AppColors.recording),
            const SizedBox(height: 4),
            Flexible(
              child: SingleChildScrollView(
                child: Text(
                  block.errorMessage ?? '分析失敗',
                  textAlign: TextAlign.center,
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.recording,
                    height: 1.35,
                  ),
                ),
              ),
            ),
            if (onRetry != null)
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('重試', style: TextStyle(fontSize: 11)),
              ),
          ],
        ),
      );
    }

    if (block.content.isEmpty &&
        (block.storageUrl == null || block.storageUrl!.isEmpty)) {
      return const SizedBox.shrink();
    }

    return RepaintBoundary(
      child: _CachedMemoryImage(
        contentKey: block.content,
        storageUrl: block.storageUrl,
        compact: compact,
        name: block.name,
      ),
    );
  }

  Widget _buildLink(BuildContext context) {
    return Container(
      constraints: compact
          ? const BoxConstraints(maxWidth: compactMaxWidth)
          : null,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.link, size: 16, color: AppColors.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              block.content,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
            ),
          ),
          if (block.status == NoteBlockStatus.processing)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            _buildInlineActions(),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onShowInTimeline != null)
            IconButton(
              onPressed: onShowInTimeline,
              icon: const Icon(Icons.timeline_outlined, size: 14),
              tooltip: '在時間軸查看',
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            ),
          if (block.status == NoteBlockStatus.error && onRetry != null)
            IconButton(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 14),
              tooltip: '重試',
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            ),
          if (onRemove != null)
            IconButton(
              onPressed: onRemove,
              icon: const Icon(Icons.close, size: 14),
              tooltip: '移除',
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            ),
        ],
      ),
    );
  }

  Widget _buildInlineActions() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (block.status == NoteBlockStatus.error && onRetry != null)
          IconButton(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 14),
            tooltip: '重試',
            visualDensity: VisualDensity.compact,
          ),
        if (onRemove != null)
          IconButton(
            onPressed: onRemove,
            icon: const Icon(Icons.close, size: 14),
            tooltip: '移除',
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}

class _CachedMemoryImage extends StatefulWidget {
  final String contentKey;
  final String? storageUrl;
  final bool compact;
  final String? name;

  const _CachedMemoryImage({
    required this.contentKey,
    this.storageUrl,
    required this.compact,
    this.name,
  });

  @override
  State<_CachedMemoryImage> createState() => _CachedMemoryImageState();
}

class _CachedMemoryImageState extends State<_CachedMemoryImage> {
  late final Future<Uint8List?> _future = resolveRawImageBytes(
    content: widget.contentKey,
    storageUrl: widget.storageUrl,
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snap) {
        final bytes = snap.data;
        if (bytes == null || bytes.isEmpty) {
          if (snap.connectionState == ConnectionState.waiting) {
            return SizedBox(
              height: widget.compact ? 72 : 80,
              child: const Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          }
          return const SizedBox.shrink();
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Image.memory(
              bytes,
              fit: widget.compact ? BoxFit.cover : BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => SizedBox(
                height: widget.compact ? 72 : 80,
                child: const Center(child: Icon(Icons.broken_image_outlined)),
              ),
            ),
            if (!widget.compact &&
                widget.name != null &&
                widget.name!.isNotEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                color: AppColors.surfaceElevated.withValues(alpha: 0.5),
                child: Text(
                  widget.name!,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
