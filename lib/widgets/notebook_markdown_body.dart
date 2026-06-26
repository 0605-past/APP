import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import '../theme/app_theme.dart';

/// 筆記本 / 摘要用的 Markdown 渲染（深色主題）
class NotebookMarkdownBody extends StatelessWidget {
  final String data;
  final bool shrinkWrap;

  const NotebookMarkdownBody({
    super.key,
    required this.data,
    this.shrinkWrap = true,
  });

  static MarkdownStyleSheet notebookStyle(BuildContext context) {
    const body = TextStyle(
      color: AppColors.textPrimary,
      fontSize: 16,
      height: 1.65,
    );

    return MarkdownStyleSheet(
      p: body,
      listBullet: body.copyWith(color: AppColors.textSecondary),
      strong: body.copyWith(fontWeight: FontWeight.w700),
      em: body.copyWith(fontStyle: FontStyle.italic),
      h1: body.copyWith(fontSize: 24, fontWeight: FontWeight.w700),
      h2: body.copyWith(fontSize: 21, fontWeight: FontWeight.w700),
      h3: body.copyWith(fontSize: 18, fontWeight: FontWeight.w600),
      h4: body.copyWith(fontSize: 17, fontWeight: FontWeight.w600),
      h5: body.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
      h6: body.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
      blockquote: body.copyWith(color: AppColors.textSecondary),
      blockquoteDecoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: AppColors.accent.withValues(alpha: 0.55),
            width: 3,
          ),
        ),
      ),
      blockquotePadding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
      code: TextStyle(
        fontFamily: 'Consolas, monospace',
        fontSize: 14,
        height: 1.45,
        color: AppColors.accent,
        backgroundColor: AppColors.surfaceElevated.withValues(alpha: 0.85),
      ),
      codeblockDecoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      codeblockPadding: const EdgeInsets.all(14),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.border.withValues(alpha: 0.9)),
        ),
      ),
      a: body.copyWith(
        color: AppColors.accent,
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
        styleSheet: notebookStyle(context),
      ),
    );
  }
}
