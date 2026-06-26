import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// NotebookLM 風格可收闔側欄外殼
class CollapsibleSidePanel extends StatelessWidget {
  static const double collapsedWidth = 48;
  static const Duration animationDuration = Duration(milliseconds: 220);

  final bool expanded;
  final double expandedWidth;
  final Color backgroundColor;
  final bool collapseButtonOnRight;
  final VoidCallback onToggle;
  final Widget expandedChild;
  final Widget collapsedChild;

  const CollapsibleSidePanel({
    super.key,
    required this.expanded,
    required this.expandedWidth,
    required this.backgroundColor,
    required this.onToggle,
    required this.expandedChild,
    required this.collapsedChild,
    this.collapseButtonOnRight = true,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: animationDuration,
      curve: Curves.easeOutCubic,
      width: expanded ? expandedWidth : collapsedWidth,
      height: double.infinity,
      color: backgroundColor,
      clipBehavior: Clip.hardEdge,
      child: expanded ? expandedChild : collapsedChild,
    );
  }
}

/// 收闔後的窄條圖示按鈕
class CollapsedRailButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool selected;
  final int? badge;

  const CollapsedRailButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.selected = false,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: CollapsibleSidePanel.collapsedWidth,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: selected ? AppColors.accent : AppColors.textSecondary,
                ),
                if (badge != null && badge! > 0)
                  Positioned(
                    top: 6,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badge! > 9 ? '9+' : '$badge',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF131314),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 展開狀態標題列的收闔按鈕（NotebookLM 矩形＋分隔線圖示）
class PanelCollapseButton extends StatelessWidget {
  final VoidCallback onPressed;
  final bool collapseToLeft;

  const PanelCollapseButton({
    super.key,
    required this.onPressed,
    this.collapseToLeft = true,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: collapseToLeft ? '收闔左側面板' : '收闔右側面板',
      icon: Icon(
        collapseToLeft ? Icons.chevron_left : Icons.chevron_right,
        size: 22,
        color: AppColors.textSecondary,
      ),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      visualDensity: VisualDensity.compact,
    );
  }
}
