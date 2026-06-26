import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../models/note_block.dart';
import '../models/studio_tool.dart';
import '../theme/app_theme.dart';
import 'notebook_markdown_body.dart';
import '../utils/markdown_heuristics.dart';
import '../utils/summary_parser.dart';
import '../utils/suggested_questions.dart';
import 'review_checklist_card.dart';
import 'suggested_question_chips.dart';

/// 中間面板的完整摘要頁（AI 產出 + 圖片與 OCR 說明）
class ChapterSummaryPage extends StatelessWidget {
  final String? generatedOutput;
  final String? generatedOutputTool;
  final List<NoteBlock> blocks;
  final ScrollController scrollController;
  final bool isProcessing;
  final bool hasNoteContent;
  final String? courseName;
  final ValueChanged<String>? onSuggestedQuestion;

  const ChapterSummaryPage({
    super.key,
    required this.generatedOutput,
    required this.generatedOutputTool,
    required this.blocks,
    required this.scrollController,
    this.isProcessing = false,
    this.hasNoteContent = false,
    this.courseName,
    this.onSuggestedQuestion,
  });

  String get _title {
    if (generatedOutputTool == null) return '章節摘要';
    for (final tool in StudioToolType.values) {
      if (tool.name == generatedOutputTool) return tool.label;
    }
    return '章節摘要';
  }

  List<NoteBlock> get _visualBlocks {
    return [...blocks]
      ..sort((a, b) => a.order.compareTo(b.order))
      ..retainWhere(
        (b) =>
            b.type == NoteBlockType.image ||
            b.type == NoteBlockType.link,
      );
  }

  @override
  Widget build(BuildContext context) {
    final hasOutput = generatedOutput?.trim().isNotEmpty ?? false;
    final visualBlocks = _visualBlocks;

    if (isProcessing && !hasOutput) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2),
            SizedBox(height: 16),
            Text(
              'AI 正在產生摘要…',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
            ),
          ],
        ),
      );
    }

    if (!hasOutput && visualBlocks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.summarize_outlined,
                size: 44,
                color: AppColors.textMuted.withValues(alpha: 0.45),
              ),
              const SizedBox(height: 16),
              const Text(
                '尚無摘要',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '在右側工作室點「課堂摘要」等工具，\n完整產出會顯示在此頁面。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  color: AppColors.textMuted.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SelectionArea(
      child: ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        children: [
          Text(
            _title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 20),
          if (hasOutput) ...[
            looksLikeMarkdown(generatedOutput!)
                ? NotebookMarkdownBody(data: generatedOutput!)
                : SelectableText(
                    generatedOutput!,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.75,
                      color: AppColors.textPrimary,
                    ),
                  ),
            const SizedBox(height: 32),
          ],
          if (visualBlocks.isNotEmpty) ...[
            const Divider(height: 1),
            const SizedBox(height: 24),
            const Text(
              '課堂圖片與說明',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '以下為 AI 從圖片／連結分析得到的內容，已納入問答與摘要參考。',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.textMuted.withValues(alpha: 0.95),
              ),
            ),
            const SizedBox(height: 16),
            for (final block in visualBlocks)
              _BlockWithDescription(block: block),
          ],
          ReviewChecklistCard(items: parseReviewChecklist(generatedOutput)),
          if (onSuggestedQuestion != null) ...[
            const SizedBox(height: 8),
            SuggestedQuestionChips(
              questions: buildSuggestedQuestions(
                hasContent: hasNoteContent,
                courseName: courseName,
                summaryMarkdown: generatedOutput,
              ),
              onSelected: onSuggestedQuestion!,
              enabled: !isProcessing,
            ),
          ],
        ],
      ),
    );
  }
}

class _BlockWithDescription extends StatelessWidget {
  final NoteBlock block;

  const _BlockWithDescription({required this.block});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (block.type == NoteBlockType.image) _buildImage(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      block.type == NoteBlockType.image
                          ? Icons.image_outlined
                          : Icons.link,
                      size: 16,
                      color: AppColors.accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        block.name ?? block.displayLabel,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (block.extractedText != null &&
                    block.extractedText!.trim().isNotEmpty)
                  SelectableText(
                    block.extractedText!,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.65,
                      color: AppColors.textSecondary,
                    ),
                  )
                else if (block.status == NoteBlockStatus.processing)
                  const Text(
                    '分析中…',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                  )
                else if (block.type == NoteBlockType.link)
                  SelectableText(
                    block.content,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                  )
                else
                  const Text(
                    '（尚無圖片說明）',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImage() {
    if (block.content.isEmpty) return const SizedBox.shrink();
    try {
      final bytes = base64Decode(block.content);
      return ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(13)),
        child: Image.memory(
          Uint8List.fromList(bytes),
          fit: BoxFit.contain,
        ),
      );
    } catch (_) {
      return const SizedBox.shrink();
    }
  }
}
