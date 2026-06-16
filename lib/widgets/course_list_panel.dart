import 'package:flutter/material.dart';
import '../models/course.dart';
import '../theme/app_theme.dart';
import 'collapsible_side_panel.dart';

/// 左側課程列表面板 - 顯示已建立的課程和章節
class CourseListPanel extends StatefulWidget {
  final List<Course> courses;
  final Course? selectedCourse;
  final CourseChapter? selectedChapter;
  final bool isExpanded;
  final VoidCallback onToggleExpanded;
  final VoidCallback onAddCourse;
  final Function(Course) onAddChapter;
  final Function(Course) onSelectCourse;
  final Function(Course, int) onSelectChapter;

  const CourseListPanel({
    super.key,
    required this.courses,
    this.selectedCourse,
    this.selectedChapter,
    required this.isExpanded,
    required this.onToggleExpanded,
    required this.onAddCourse,
    required this.onAddChapter,
    required this.onSelectCourse,
    required this.onSelectChapter,
  });

  static const double expandedWidth = 250;

  @override
  State<CourseListPanel> createState() => _CourseListPanelState();
}

class _CourseListPanelState extends State<CourseListPanel> {
  final Map<String, bool> _expandedCourses = {};

  @override
  void initState() {
    super.initState();
    _expandSelectedCourse();
  }

  @override
  void didUpdateWidget(CourseListPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedCourse?.id != oldWidget.selectedCourse?.id) {
      _expandSelectedCourse();
    }
  }

  void _expandSelectedCourse() {
    if (widget.selectedCourse != null) {
      _expandedCourses[widget.selectedCourse!.id] = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return CollapsibleSidePanel(
      expanded: widget.isExpanded,
      expandedWidth: CourseListPanel.expandedWidth,
      backgroundColor: AppColors.surfaceLeft,
      onToggle: widget.onToggleExpanded,
      expandedChild: _buildExpandedContent(),
      collapsedChild: _buildCollapsedRail(),
    );
  }

  Widget _buildCollapsedRail() {
    return Column(
      children: [
        CollapsedRailButton(
          icon: Icons.school_outlined,
          tooltip: '展開課程面板',
          onTap: widget.onToggleExpanded,
        ),
        CollapsedRailButton(
          icon: Icons.add,
          tooltip: '新增課程',
          onTap: widget.onAddCourse,
        ),
        const Divider(height: 1, indent: 10, endIndent: 10),
        if (widget.selectedChapter != null &&
            widget.selectedChapter!.name.isNotEmpty)
          Tooltip(
            message: widget.selectedChapter!.name,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                widget.selectedChapter!.name.characters.first,
                style: const TextStyle(
                  color: AppColors.accentTeal,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        const Spacer(),
      ],
    );
  }

  Widget _buildExpandedContent() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
          child: Row(
            children: [
              const Icon(Icons.school_outlined, color: AppColors.accent),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '課程管理',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add, size: 20, color: AppColors.accent),
                onPressed: widget.onAddCourse,
                tooltip: '新增課程',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              PanelCollapseButton(onPressed: widget.onToggleExpanded),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: widget.courses.isEmpty
              ? const Center(
                  child: Text(
                    '尚無課程\n點擊 + 新增',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
                )
              : ListView.builder(
                  itemCount: widget.courses.length,
                  itemBuilder: (context, index) {
                    final course = widget.courses[index];
                    final isExpanded = _expandedCourses[course.id] ?? false;
                    final isSelected = widget.selectedCourse?.id == course.id;

                    return Column(
                      children: [
                        Container(
                          color: isSelected
                              ? AppColors.accent.withOpacity(0.12)
                              : Colors.transparent,
                          child: ListTile(
                            leading: Icon(
                              isExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              size: 20,
                              color: AppColors.textSecondary,
                            ),
                            title: Text(
                              course.name,
                              style: TextStyle(
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                fontSize: 14,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              '${course.chapters.length} 個章節',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                              ),
                            ),
                            onTap: () {
                              if (isExpanded) {
                                setState(
                                  () => _expandedCourses[course.id] = false,
                                );
                              } else {
                                setState(
                                  () => _expandedCourses[course.id] = true,
                                );
                                widget.onSelectCourse(course);
                              }
                            },
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                            ),
                          ),
                        ),
                        if (isExpanded)
                          Container(
                            color: AppColors.surfaceElevated.withOpacity(0.5),
                            child: Column(
                              children: [
                                if (course.chapters.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      '尚無章節',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  )
                                else
                                  Column(
                                    children: List.generate(
                                      course.chapters.length,
                                      (chapterIndex) {
                                        final chapter =
                                            course.chapters[chapterIndex];
                                        final isChapterSelected =
                                            widget.selectedChapter?.id ==
                                            chapter.id;
                                        return ListTile(
                                          tileColor: isChapterSelected
                                              ? AppColors.accentTeal
                                                    .withOpacity(0.12)
                                              : null,
                                          leading: Icon(
                                            Icons.note_outlined,
                                            size: 16,
                                            color: isChapterSelected
                                                ? AppColors.accentTeal
                                                : AppColors.textSecondary,
                                          ),
                                          title: Text(
                                            chapter.name,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: isChapterSelected
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          onTap: () {
                                            widget.onSelectChapter(
                                              course,
                                              chapterIndex,
                                            );
                                          },
                                          contentPadding:
                                              const EdgeInsets.only(
                                                left: 40,
                                                right: 12,
                                              ),
                                        );
                                      },
                                    ),
                                  ),
                                ListTile(
                                  leading: const Icon(
                                    Icons.add,
                                    size: 16,
                                    color: AppColors.accent,
                                  ),
                                  title: const Text(
                                    '新增章節',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.accent,
                                    ),
                                  ),
                                  onTap: () => widget.onAddChapter(course),
                                  contentPadding: const EdgeInsets.only(
                                    left: 40,
                                    right: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}
