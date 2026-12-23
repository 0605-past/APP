import 'package:flutter/material.dart';

import '../models/chat_source.dart';
import '../theme/app_theme.dart';
import '../utils/open_link.dart';
import 'notebook_markdown_body.dart';

/// 聊天氣泡 Widget
class ChatBubble extends StatelessWidget {
  final String content;
  final bool isUser;
  final List<ChatSource> sources;
  final ValueChanged<ChatSource>? onSourceTap;
  final bool chapterQa;

  const ChatBubble({
    super.key,
    required this.content,
    required this.isUser,
    this.sources = const [],
    this.onSourceTap,
    this.chapterQa = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: isUser
          ? AppColors.accent.withValues(alpha: 0.06)
          : AppColors.accentTeal.withValues(alpha: 0.06),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Chip(
            avatar: Icon(
              isUser ? Icons.person_outline : Icons.smart_toy_outlined,
              size: 14,
              color: isUser ? AppColors.accent : AppColors.accentTeal,
            ),
            label: Text(
              isUser ? '提問' : 'AI 答',
              style: TextStyle(
                fontSize: 11,
                color: isUser ? AppColors.accent : AppColors.accentTeal,
              ),
            ),
            backgroundColor: AppColors.surfaceElevated,
            visualDensity: VisualDensity.compact,
            side: BorderSide.none,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildMessageBody(context),
                  if (!isUser && sources.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      '引用出處（來源定位通過，不代表回答內容已被引用支持）',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted.withValues(alpha: 0.95),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: sources.map(_sourceChip).toList(),
                    ),
                  ] else if (!isUser &&
                      chapterQa &&
                      !content.trimLeft().startsWith('❌')) ...[
                    const SizedBox(height: 10),
                    Text(
                      '此回答未找到可驗證的課堂來源',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted.withValues(alpha: 0.95),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBody(BuildContext context) {
    final isError = !isUser && content.trimLeft().startsWith('❌');

    if (!isUser && !isError) {
      return NotebookMarkdownBody(
        data: content,
        styleSheet: NotebookMarkdownBody.chatStyle(context),
      );
    }

    return SelectableText(
      content,
      style: TextStyle(
        fontSize: 13,
        height: 1.5,
        fontWeight: isUser ? FontWeight.w500 : FontWeight.normal,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget _sourceChip(ChatSource source) {
    final icon = switch (source.type) {
      'segment' || 'transcript' => Icons.mic_none,
      'image' || 'slide' => Icons.image_outlined,
      _ => Icons.bookmark_outline,
    };
    final tappable = onSourceTap != null && source.verified;

    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: tappable
              ? AppColors.accentTeal.withValues(alpha: 0.45)
              : AppColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.accentTeal),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              source.label,
              style: TextStyle(
                fontSize: 11,
                color: tappable
                    ? AppColors.accentTeal
                    : AppColors.textSecondary,
                decoration: tappable ? TextDecoration.underline : null,
                decorationColor: AppColors.accentTeal.withValues(alpha: 0.5),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (tappable) ...[
            const SizedBox(width: 2),
            Icon(
              Icons.open_in_new,
              size: 11,
              color: AppColors.accentTeal.withValues(alpha: 0.8),
            ),
          ],
        ],
      ),
    );

    final sourceChip = Tooltip(
      message: tappable
          ? '點擊跳至筆記：${source.snippet ?? source.label}'
          : (source.snippet ?? source.label),
      child: tappable
          ? Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onSourceTap!(source),
                borderRadius: BorderRadius.circular(8),
                child: chip,
              ),
            )
          : chip,
    );

    final url = _linkOf(source);
    if (url == null) return sourceChip;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: sourceChip),
        IconButton(
          onPressed: () => openWebLink(url),
          icon: const Icon(Icons.public, size: 14),
          tooltip: '在新分頁開啟網頁',
          color: AppColors.accent,
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.all(4),
          constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
        ),
      ],
    );
  }

  String? _linkOf(ChatSource source) {
    for (final candidate in [source.label, source.snippet ?? '']) {
      final match = RegExp(r'https?://\S+').firstMatch(candidate);
      if (match != null) return match.group(0);
    }
    return null;
  }
}
