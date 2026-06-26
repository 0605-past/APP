import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import '../theme/app_theme.dart';

/// 筆記本 / 摘要 / 對話用的 Markdown 渲染（深色主題）
class NotebookMarkdownBody extends StatelessWidget {
  final String data;
  final bool shrinkWrap;
  final MarkdownStyleSheet? styleSheet;

  const NotebookMarkdownBody({
    super.key,
    required this.data,
    this.shrinkWrap = true,
    this.styleSheet,
  });

  static MarkdownStyleSheet notebookStyle(BuildContext context) {
    return _baseStyle(
      bodyFontSize: 16,
      bodyHeight: 1.65,
    );
  }

  /// AI 對話氣泡用（字級較小）
  static MarkdownStyleSheet chatStyle(BuildContext context) {
    return _baseStyle(
      bodyFontSize: 13,
      bodyHeight: 1.5,
    );
  }

  static MarkdownStyleSheet _baseStyle({
    required double bodyFontSize,
    required double bodyHeight,
  }) {
    final body = TextStyle(
      color: AppColors.textPrimary,
      fontSize: bodyFontSize,
      height: bodyHeight,
    );

    return MarkdownStyleSheet(
      p: body,
      listBullet: body.copyWith(color: AppColors.textSecondary),
      listIndent: 20,
      strong: body.copyWith(fontWeight: FontWeight.w700),
      em: body.copyWith(fontStyle: FontStyle.italic),
      h1: body.copyWith(fontSize: bodyFontSize + 8, fontWeight: FontWeight.w700),
      h2: body.copyWith(fontSize: bodyFontSize + 5, fontWeight: FontWeight.w700),
      h3: body.copyWith(fontSize: bodyFontSize + 3, fontWeight: FontWeight.w600),
      h4: body.copyWith(fontSize: bodyFontSize + 2, fontWeight: FontWeight.w600),
      h5: body.copyWith(fontSize: bodyFontSize + 1, fontWeight: FontWeight.w600),
      h6: body.copyWith(fontSize: bodyFontSize, fontWeight: FontWeight.w600),
      blockquote: body.copyWith(color: AppColors.textSecondary),
      blockquoteDecoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: AppColors.accentTeal.withValues(alpha: 0.55),
            width: 3,
          ),
        ),
      ),
      blockquotePadding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
      code: TextStyle(
        fontFamily: 'Consolas, monospace',
        fontSize: bodyFontSize - 1,
        height: 1.45,
        color: AppColors.accentTeal,
        backgroundColor: AppColors.surfaceElevated.withValues(alpha: 0.85),
      ),
      codeblockDecoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      codeblockPadding: const EdgeInsets.all(10),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.border.withValues(alpha: 0.9)),
        ),
      ),
      a: body.copyWith(
        color: AppColors.accentTeal,
        decoration: TextDecoration.underline,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SelectionArea(
      child: MarkdownBody(
        data: data,
        shrinkWrap: shrinkWrap,
        selectable: false,
        styleSheet: styleSheet ?? notebookStyle(context),
      ),
    );
  }
}
