import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/chat_message.dart';
import '../models/chat_source.dart';
import '../models/studio_tool.dart';
import '../theme/app_theme.dart';
import 'chat_bubble.dart';
import 'collapsible_side_panel.dart';
import 'studio_tool_card.dart';
import 'suggested_question_chips.dart';
import '../utils/suggested_questions.dart';

enum _PanelTab { studio, chat }

/// 右側 AI 工作室面板（課堂摘要 + 智慧問答）
class StudioPanel extends StatefulWidget {
  final List<ChatMessage> chatHistory;
  final bool isProcessing;
  final bool hasContent;
  final bool isExpanded;
  final VoidCallback onToggleExpanded;
  final StudioToolType? activeTool;
  final String? studioResult;
  final String? studioError;
  final TextEditingController controller;
  final ScrollController chatScrollController;
  final ScrollController resultScrollController;
  final ValueChanged<StudioToolType> onToolSelected;
  final VoidCallback onAskQuestion;
  final VoidCallback? onOpenSummaryPage;
  final VoidCallback? onOpenNotebookPage;
  final ValueChanged<ChatSource>? onSourceTap;
  final bool hasCenterSummary;
  final String? courseName;
  final String? summaryMarkdown;
  final ValueChanged<String>? onSuggestedQuestion;

  const StudioPanel({
    super.key,
    required this.chatHistory,
    required this.isProcessing,
    required this.hasContent,
    required this.isExpanded,
    required this.onToggleExpanded,
    this.activeTool,
    this.studioResult,
    this.studioError,
    required this.controller,
    required this.chatScrollController,
    required this.resultScrollController,
    required this.onToolSelected,
    required this.onAskQuestion,
    this.onOpenSummaryPage,
    this.onOpenNotebookPage,
    this.onSourceTap,
    this.hasCenterSummary = false,
    this.courseName,
    this.summaryMarkdown,
    this.onSuggestedQuestion,
  });

  static const double expandedWidth = 400;

  @override
  State<StudioPanel> createState() => _StudioPanelState();
}

class _StudioPanelState extends State<StudioPanel> {
  _PanelTab _tab = _PanelTab.studio;

  @override
  void didUpdateWidget(StudioPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.chatHistory.length > oldWidget.chatHistory.length) {
      _tab = _PanelTab.chat;
    }
  }

  void _handleAskQuestion() {
    setState(() => _tab = _PanelTab.chat);
    widget.onAskQuestion();
  }

  void _expandToTab(_PanelTab tab) {
    setState(() => _tab = tab);
    if (!widget.isExpanded) {
      widget.onToggleExpanded();
    }
  }

  @override
  Widget build(BuildContext context) {
    return CollapsibleSidePanel(
      expanded: widget.isExpanded,
      expandedWidth: StudioPanel.expandedWidth,
      backgroundColor: AppColors.surfaceRight,
      onToggle: widget.onToggleExpanded,
      expandedChild: _buildExpandedContent(),
      collapsedChild: _buildCollapsedRail(),
    );
  }

  Widget _buildCollapsedRail() {
    return Column(
      children: [
        CollapsedRailButton(
          icon: Icons.auto_awesome,
          tooltip: '展開工作室',
          onTap: widget.onToggleExpanded,
        ),
        CollapsedRailButton(
          icon: Icons.grid_view_rounded,
          tooltip: '工具產出',
          selected: _tab == _PanelTab.studio,
          onTap: () => _expandToTab(_PanelTab.studio),
        ),
        CollapsedRailButton(
          icon: Icons.forum_outlined,
          tooltip: 'AI 對話',
          selected: _tab == _PanelTab.chat,
          badge: widget.chatHistory.length,
          onTap: () => _expandToTab(_PanelTab.chat),
        ),
        const Spacer(),
      ],
    );
  }

  Widget _buildExpandedContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(),
        if (_tab == _PanelTab.studio) ...[
          _buildToolGrid(),
          const Divider(height: 1),
        ],
        _buildTabBar(),
        const Divider(height: 1),
        Expanded(
          child: _tab == _PanelTab.chat ? _buildChatArea() : _buildStudioArea(),
        ),
        const Divider(height: 1),
        _buildInputArea(),
      ],
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.auto_awesome,
              size: 18,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              '工作室',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          PanelCollapseButton(
            onPressed: widget.onToggleExpanded,
            collapseToLeft: false,
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          _TabChip(
            label: '工具產出',
            icon: Icons.grid_view_rounded,
            selected: _tab == _PanelTab.studio,
            onTap: () => setState(() => _tab = _PanelTab.studio),
          ),
          const SizedBox(width: 8),
          _TabChip(
            label: 'AI 對話',
            icon: Icons.forum_outlined,
            selected: _tab == _PanelTab.chat,
            badge: widget.chatHistory.isNotEmpty
                ? widget.chatHistory.length
                : null,
            onTap: () => setState(() => _tab = _PanelTab.chat),
          ),
        ],
      ),
    );
  }

  Widget _buildToolGrid() {
    final tools = StudioToolType.studioTools;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: tools.length <= 2
          ? Column(
              children: [
                for (var i = 0; i < tools.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  StudioToolCard(
                    tool: tools[i],
                    isSelected: widget.activeTool == tools[i],
                    isDisabled: widget.isProcessing || !widget.hasContent,
                    onTap: () {
                      setState(() => _tab = _PanelTab.studio);
                      widget.onToolSelected(tools[i]);
                    },
                    expanded: true,
                  ),
                ],
              ],
            )
          : GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 1.2,
              ),
              itemCount: tools.length,
              itemBuilder: (context, index) {
                final tool = tools[index];
                return StudioToolCard(
                  tool: tool,
                  isSelected: widget.activeTool == tool,
                  isDisabled:
                      widget.isProcessing ||
                      (!widget.hasContent && !tool.needsInput),
                  onTap: () {
                    setState(() => _tab = _PanelTab.studio);
                    widget.onToolSelected(tool);
                  },
                );
              },
            ),
    );
  }

  Widget _buildChatArea() {
    if (widget.isProcessing &&
        widget.chatHistory.isNotEmpty &&
        widget.chatHistory.last.isUserMessage) {
      return Column(
        children: [
          Expanded(child: _buildChatList()),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.accent,
                  ),
                ),
                SizedBox(width: 10),
                Text(
                  'AI 思考中…',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (widget.chatHistory.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.chat_bubble_outline,
                size: 40,
                color: AppColors.textMuted.withOpacity(0.5),
              ),
              const SizedBox(height: 14),
              const Text(
                '向 AI 提問',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.hasContent
                    ? 'AI 會結合逐字稿與投影片 OCR 回答，並標示引用出處。'
                    : '尚無筆記時可先預習提問；錄音或插入投影片後，'
                          'AI 會改為依你的課堂內容回答。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textMuted.withOpacity(0.9),
                  fontSize: 13,
                  height: 1.6,
                ),
              ),
              if (widget.onSuggestedQuestion != null) ...[
                const SizedBox(height: 18),
                SuggestedQuestionChips(
                  questions: buildSuggestedQuestions(
                    hasContent: widget.hasContent,
                    courseName: widget.courseName,
                    summaryMarkdown: widget.summaryMarkdown,
                  ),
                  onSelected: widget.onSuggestedQuestion!,
                  enabled: !widget.isProcessing,
                ),
              ],
            ],
          ),
        ),
      );
    }

    return _buildChatList();
  }

  Widget _buildChatList() {
    return SelectionArea(
      child: ListView.builder(
        controller: widget.chatScrollController,
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: widget.chatHistory.length,
        itemBuilder: (context, index) {
          final message = widget.chatHistory[index];
          return ChatBubble(
            content: message.content,
            isUser: message.isUserMessage,
            sources: message.sources,
            onSourceTap: widget.onSourceTap,
            chapterQa: message.chapterQa,
          );
        },
      ),
    );
  }

  Widget _buildStudioArea() {
    if (widget.isProcessing &&
        widget.activeTool != null &&
        !widget.activeTool!.needsInput) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2),
            SizedBox(height: 16),
            Text(
              'AI 正在處理…',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (widget.studioError != null) {
      return SingleChildScrollView(
        controller: widget.resultScrollController,
        padding: const EdgeInsets.all(16),
        child: _PreviewCard(
          title: widget.activeTool?.label ?? '工作室',
          icon: Icons.error_outline,
          iconColor: AppColors.recording,
          child: Text(
            widget.studioError!,
            style: const TextStyle(
              color: AppColors.textSecondary,
              height: 1.6,
              fontSize: 14,
            ),
          ),
        ),
      );
    }

    if (widget.studioResult != null && widget.studioResult!.isNotEmpty) {
      if (widget.activeTool?.appliesToNotebook == true) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.check_circle_outline,
                  size: 40,
                  color: AppColors.success.withValues(alpha: 0.9),
                ),
                const SizedBox(height: 14),
                Text(
                  '「${widget.activeTool?.label ?? '排版'}」已完成',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '逐字稿已由 AI 修正錯字、專有名詞與標點，\n中間筆記已更新（投影片位置已保留）。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: widget.onOpenNotebookPage,
                  icon: const Icon(Icons.menu_book_outlined, size: 18),
                  label: const Text('查看筆記'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: const Color(0xFF131314),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      if (widget.hasCenterSummary) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.check_circle_outline,
                  size: 40,
                  color: AppColors.success.withValues(alpha: 0.9),
                ),
                const SizedBox(height: 14),
                Text(
                  '「${widget.activeTool?.label ?? '產出'}」已產生',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '完整內容已放在中間「摘要」分頁，\n含課堂圖片與 AI 說明。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: widget.onOpenSummaryPage,
                  icon: const Icon(Icons.open_in_full, size: 18),
                  label: const Text('在中間查看'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: const Color(0xFF131314),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      return SingleChildScrollView(
        controller: widget.resultScrollController,
        padding: const EdgeInsets.all(16),
        child: _PreviewCard(
          title: widget.activeTool?.label ?? '產出結果',
          icon: widget.activeTool?.icon ?? Icons.description_outlined,
          iconColor: widget.activeTool?.color ?? AppColors.accent,
          child: SelectableText(
            widget.studioResult!,
            style: const TextStyle(
              color: AppColors.textPrimary,
              height: 1.65,
              fontSize: 14,
            ),
          ),
        ),
      );
    }

    if (widget.activeTool?.needsInput == true) {
      return const SizedBox.shrink();
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.touch_app_outlined,
              size: 36,
              color: AppColors.textMuted.withOpacity(0.5),
            ),
            const SizedBox(height: 12),
            Text(
              widget.hasContent ? '點上方工具卡片開始產出' : '請先錄製或載入章節內容',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  KeyEventResult _handleInputKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final isEnter =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    if (!isEnter || HardwareKeyboard.instance.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    // 輸入法選字中的 Enter 用來確認文字，不能送出
    if (widget.controller.value.composing.isValid) {
      return KeyEventResult.ignored;
    }
    if (!widget.isProcessing && widget.controller.text.trim().isNotEmpty) {
      _handleAskQuestion();
    }
    return KeyEventResult.handled;
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      color: AppColors.surfaceRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _tab == _PanelTab.chat ? '智慧問答' : '課堂工具',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Stack(
            children: [
              Focus(
                canRequestFocus: false,
                skipTraversal: true,
                onKeyEvent: _handleInputKey,
                child: TextField(
                  controller: widget.controller,
                  maxLines: 4,
                  minLines: 3,
                  enabled: !widget.isProcessing,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    height: 1.45,
                  ),
                  decoration: InputDecoration(
                    hintText: _tab == _PanelTab.chat
                        ? (widget.hasContent
                              ? '輸入問題（可問課堂筆記內容）…'
                              : '輸入問題（預習／自由問答）…')
                        : '切換到「AI 對話」提問，或點上方「課堂摘要」',
                    contentPadding: const EdgeInsets.fromLTRB(14, 12, 14, 48),
                  ),
                  onSubmitted: (_) {
                    if (!widget.isProcessing) _handleAskQuestion();
                  },
                ),
              ),
              Positioned(
                bottom: 6,
                right: 6,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton.filled(
                      onPressed: widget.isProcessing
                          ? null
                          : _handleAskQuestion,
                      icon: widget.isProcessing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send, size: 18),
                      tooltip: '送出提問（Enter；Shift+Enter 換行）',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: const Color(0xFF131314),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final int? badge;
  final VoidCallback onTap;

  const _TabChip({
    required this.label,
    required this.icon,
    required this.selected,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.accent.withOpacity(0.15)
                  : AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? AppColors.accent : AppColors.border,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? AppColors.accent : AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$badge',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF131314),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final Widget child;

  const _PreviewCard({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
