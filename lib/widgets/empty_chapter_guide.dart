import 'package:flutter/material.dart';
import '../models/course.dart';
import '../theme/app_theme.dart';

/// 新章節空狀態：三步驟引導（可關閉）
class EmptyChapterGuide extends StatelessWidget {
  final ChapterMode mode;
  final VoidCallback onDismiss;
  final VoidCallback? onStartRecording;

  const EmptyChapterGuide({
    super.key,
    required this.mode,
    required this.onDismiss,
    this.onStartRecording,
  });

  @override
  Widget build(BuildContext context) {
    final steps = switch (mode) {
      ChapterMode.liveLecture => const [
          ('1', Icons.mic_none_rounded, '開始錄音', '邊聽邊記，語音會自動分段'),
          ('2', Icons.add_photo_alternate_outlined, '插入投影片', '錄音中按圖示或 Ctrl+Shift+I'),
          ('3', Icons.summarize_outlined, '課後點摘要', '右側工作室產生重點與問答'),
        ],
      ChapterMode.postClass => const [
          ('1', Icons.edit_note_outlined, '貼上逐字稿', '可直接在筆記區輸入或貼上文字'),
          ('2', Icons.add_photo_alternate_outlined, '補充投影片', '插入圖片或參考連結'),
          ('3', Icons.auto_awesome_outlined, 'AI 整理', '自動排版或產生課堂摘要'),
        ],
      ChapterMode.review => const [
          ('1', Icons.timeline_outlined, '瀏覽時間軸', '依上課順序複習語音與圖片'),
          ('2', Icons.summarize_outlined, '閱讀摘要', '看中間摘要分頁的重點整理'),
          ('3', Icons.chat_bubble_outline, '向 AI 提問', '點建議問題或自行輸入'),
        ],
    };

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(mode.icon, size: 18, color: AppColors.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${mode.label} · 快速開始',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: onDismiss,
                icon: const Icon(Icons.close, size: 18),
                tooltip: '關閉提示',
                visualDensity: VisualDensity.compact,
                color: AppColors.textMuted,
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...steps.map(
            (step) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      step.$1,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(step.$2, size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.$3,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          step.$4,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.35,
                            color: AppColors.textMuted.withValues(alpha: 0.95),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (mode == ChapterMode.liveLecture && onStartRecording != null) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onStartRecording,
                icon: const Icon(Icons.mic, size: 16),
                label: const Text('開始錄音'),
                style: TextButton.styleFrom(foregroundColor: AppColors.accent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
