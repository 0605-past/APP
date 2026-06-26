import 'package:flutter/material.dart';
import '../models/studio_tool.dart';
import '../theme/app_theme.dart';

class StudioToolCard extends StatelessWidget {
  final StudioToolType tool;
  final bool isSelected;
  final bool isDisabled;
  final VoidCallback onTap;
  final bool expanded;

  const StudioToolCard({
    super.key,
    required this.tool,
    required this.isSelected,
    required this.isDisabled,
    required this.onTap,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isDisabled ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.symmetric(
            horizontal: expanded ? 14 : 10,
            vertical: expanded ? 14 : 12,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? tool.color.withOpacity(0.18)
                : AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? tool.color.withOpacity(0.6)
                  : AppColors.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: expanded ? _buildExpandedContent() : _buildCompactContent(),
        ),
      ),
    );
  }

  Widget _buildCompactContent() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          tool.icon,
          color: _iconColor,
          size: 22,
        ),
        const SizedBox(height: 6),
        Text(
          tool.label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: _labelColor,
          ),
        ),
      ],
    );
  }

  Widget _buildExpandedContent() {
    return Row(
      children: [
        Icon(tool.icon, color: _iconColor, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tool.label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _labelColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                tool.description,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted.withOpacity(0.95),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        Icon(
          Icons.play_arrow_rounded,
          color: isDisabled ? AppColors.textMuted : tool.color,
        ),
      ],
    );
  }

  Color get _iconColor => isDisabled
      ? AppColors.textMuted
      : isSelected
      ? tool.color
      : AppColors.textSecondary;

  Color get _labelColor => isDisabled
      ? AppColors.textMuted
      : isSelected
      ? AppColors.textPrimary
      : AppColors.textSecondary;
}
