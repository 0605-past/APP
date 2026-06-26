import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 筆記本紙張容器：圓角 + 陰影立體感
class NotebookPaper extends StatelessWidget {
  final Widget child;
  final double? minHeight;

  const NotebookPaper({
    super.key,
    required this.child,
    this.minHeight,
  });

  static const double radius = 18;

  /// 筆記本內 TextField 用：透明、無邊框（避免主題 filled 造成白框）
  static InputDecoration notebookInputDecoration({
    String? hintText,
    TextStyle? hintStyle,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: hintStyle,
      filled: false,
      fillColor: Colors.transparent,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      focusedErrorBorder: InputBorder.none,
      contentPadding: EdgeInsets.zero,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints:
          minHeight != null ? BoxConstraints(minHeight: minHeight!) : null,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF2C2C30),
            AppColors.surfaceElevated.withValues(alpha: 0.92),
          ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.42),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.035),
            blurRadius: 0,
            offset: const Offset(0, 1),
            spreadRadius: 0,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// 可上下捲動的筆記本區域（至少填滿可用高度）
class NotebookScrollArea extends StatelessWidget {
  final ScrollController scrollController;
  final Widget Function(double minContentHeight) builder;

  const NotebookScrollArea({
    super.key,
    required this.scrollController,
    required this.builder,
  });

  static const double _outerPadding = 14;
  static const double _paperPadding = 22;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        _outerPadding,
        10,
        _outerPadding,
        _outerPadding,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final paperHeight = constraints.maxHeight;
          final minContentHeight = paperHeight - _paperPadding * 2;

          return NotebookPaper(
            minHeight: paperHeight,
            child: ScrollbarTheme(
              data: ScrollbarThemeData(
                thumbColor: WidgetStateProperty.all(
                  AppColors.textMuted.withValues(alpha: 0.55),
                ),
                trackColor: WidgetStateProperty.all(Colors.transparent),
                trackBorderColor: WidgetStateProperty.all(Colors.transparent),
                radius: const Radius.circular(8),
                thickness: WidgetStateProperty.all(6),
              ),
              child: Scrollbar(
                controller: scrollController,
                thumbVisibility: true,
                trackVisibility: false,
                radius: const Radius.circular(8),
                thickness: 6,
                child: SingleChildScrollView(
                  controller: scrollController,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.all(_paperPadding),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: minContentHeight),
                    child: builder(minContentHeight),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
