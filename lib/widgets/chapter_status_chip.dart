import 'package:flutter/material.dart';
import '../services/chapter_stats_service.dart';
import '../theme/app_theme.dart';

class ChapterStatusChip extends StatelessWidget {
  final ChapterDisplayStatus status;

  const ChapterStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final color = Color(status.colorValue);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class ChapterStatsRow extends StatelessWidget {
  final ChapterStats stats;

  const ChapterStatsRow({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    return Text(
      '${stats.segmentCount} 段 · ${stats.imageCount} 圖',
      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
    );
  }
}

String formatRelativeTime(DateTime? time) {
  if (time == null) return '尚未編輯';
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return '剛剛';
  if (diff.inHours < 1) return '${diff.inMinutes} 分鐘前';
  if (diff.inDays < 1) return '${diff.inHours} 小時前';
  if (diff.inDays < 7) return '${diff.inDays} 天前';
  return '${time.month}/${time.day}';
}
