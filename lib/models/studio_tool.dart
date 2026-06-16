import 'package:flutter/material.dart';

/// AI 工作室工具類型
enum StudioToolType {
  summary(
    label: '課堂摘要',
    icon: Icons.summarize_outlined,
    color: Color(0xFF7C9AFF),
    webhook: 'generate-summary',
    description: '產生本章節重點摘要',
  ),
  formatTranscript(
    label: '自動排版',
    icon: Icons.format_align_left_rounded,
    color: Color(0xFF6BCBAA),
    webhook: 'ai-fix',
    description: 'AI 修正錯字、專有名詞、標點與分段',
    appliesToNotebook: true,
  ),
  quiz(
    label: '測驗生成',
    icon: Icons.quiz_outlined,
    color: Color(0xFFFFB347),
    webhook: 'generate-quiz',
    description: '依內容出選擇題與答案',
  ),
  flashcards(
    label: '學習卡',
    icon: Icons.style_outlined,
    color: Color(0xFF77DD77),
    webhook: 'generate-flashcards',
    description: '正反面閃卡複習',
  ),
  mindMap(
    label: '心智圖',
    icon: Icons.account_tree_outlined,
    color: Color(0xFFB19CD9),
    webhook: 'generate-mindmap',
    description: '概念關聯視覺化',
  ),
  keyPoints(
    label: '重點整理',
    icon: Icons.table_chart_outlined,
    color: Color(0xFF77DDEE),
    webhook: 'generate-keypoints',
    description: '概念、定義整理表',
  ),
  slides(
    label: '簡報大綱',
    icon: Icons.slideshow_outlined,
    color: Color(0xFFFF6961),
    webhook: 'generate-slides',
    description: '投影片標題與要點',
  ),
  refine(
    label: '知識精煉',
    icon: Icons.auto_fix_high_outlined,
    color: Color(0xFFC4A7FF),
    webhook: 'ai-fix',
    description: '依指令重寫文稿（使用下方輸入框）',
    needsInput: true,
  );

  const StudioToolType({
    required this.label,
    required this.icon,
    required this.color,
    required this.webhook,
    required this.description,
    this.needsInput = false,
    this.appliesToNotebook = false,
  });

  final String label;
  final IconData icon;
  final Color color;
  final String webhook;
  final String description;
  final bool needsInput;
  /// 產出直接寫入中間筆記（非摘要分頁）
  final bool appliesToNotebook;

  /// 工作室 UI 對外開放（專題定位：不做 NotebookLM 工具拼盤）
  static const List<StudioToolType> studioTools = [
    StudioToolType.summary,
    StudioToolType.formatTranscript,
  ];
}
