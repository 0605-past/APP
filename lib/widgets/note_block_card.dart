import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../models/note_block.dart';
import '../theme/app_theme.dart';
import '../utils/note_image_bytes.dart';

class NoteBlockCard extends StatelessWidget {
  final NoteBlock block;
  final VoidCallback? onRemove;
  final VoidCallback? onRetry;
  final VoidCallback? onTapImage;

  const NoteBlockCard({
    super.key,
    required this.block,
    this.onRemove,
    this.onRetry,
    this.onTapImage,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(),
          if (block.type == NoteBlockType.image) _buildImagePreview(),
          if (block.extractedText != null && block.extractedText!.isNotEmpty)
            _buildExtractedText(),
          if (block.status == NoteBlockStatus.error && block.errorMessage != null)
            _buildError(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final (icon, _) = switch (block.type) {
      NoteBlockType.image => (Icons.image_outlined, '圖片'),
      NoteBlockType.link => (Icons.link, '連結'),
      NoteBlockType.text => (Icons.notes_outlined, '文字'),
      NoteBlockType.audio => (Icons.audiotrack_outlined, '音訊'),
      NoteBlockType.video => (Icons.videocam_outlined, '影片'),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              block.displayLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          _buildStatusChip(),
          if (block.status == NoteBlockStatus.error && onRetry != null)
            IconButton(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              tooltip: '重試',
              color: AppColors.textSecondary,
            ),
          if (onRemove != null)
            IconButton(
              onPressed: onRemove,
              icon: const Icon(Icons.close, size: 18),
              tooltip: '移除',
              color: AppColors.textSecondary,
            ),
        ],
      ),
    );
  }

  Widget _buildStatusChip() {
    if (block.status == NoteBlockStatus.processing) {
      return const Padding(
        padding: EdgeInsets.only(right: 4),
        child: SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accent),
        ),
      );
    }

    final (text, color) = switch (block.status) {
      NoteBlockStatus.pending => ('待處理', AppColors.textMuted),
      NoteBlockStatus.processing => ('分析中…', AppColors.accent),
      NoteBlockStatus.ready => ('已就緒', AppColors.success),
      NoteBlockStatus.error => ('失敗', AppColors.recording),
    };

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Text(text, style: TextStyle(fontSize: 11, color: color)),
    );
  }

  Widget _buildImagePreview() {
    if (block.content.isEmpty &&
        (block.storageUrl == null || block.storageUrl!.isEmpty)) {
      return const SizedBox.shrink();
    }

    return FutureBuilder<Uint8List?>(
      future: resolveNoteImageBytes(block),
      builder: (context, snap) {
        final bytes = snap.data;
        if (bytes == null || bytes.isEmpty) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          return const SizedBox.shrink();
        }
        return GestureDetector(
          onTap: onTapImage,
          child: ClipRRect(
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(9)),
            child: Image.memory(
              bytes,
              height: 120,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
        );
      },
    );
  }

  Widget _buildExtractedText() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: SelectableText(
        block.extractedText!,
        style: const TextStyle(
          fontSize: 12,
          height: 1.55,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Text(
        block.errorMessage!,
        style: const TextStyle(fontSize: 11, color: AppColors.recording),
      ),
    );
  }
}
