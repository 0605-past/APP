import 'package:flutter/material.dart';
import '../models/course.dart';
import '../theme/app_theme.dart';

/// 新增課程精靈（2 步：基本資料 → 專有名詞）
class CourseCreateWizard {
  static Future<CourseDraft?> show(BuildContext context) {
    return showModalBottomSheet<CourseDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => const _CourseCreateWizardSheet(),
    );
  }
}

class CourseDraft {
  final String name;
  final String description;
  final String semester;
  final CourseLanguage language;
  final List<String> terminology;

  const CourseDraft({
    required this.name,
    this.description = '',
    this.semester = '',
    this.language = CourseLanguage.zhTW,
    this.terminology = const [],
  });
}

class _CourseCreateWizardSheet extends StatefulWidget {
  const _CourseCreateWizardSheet();

  @override
  State<_CourseCreateWizardSheet> createState() =>
      _CourseCreateWizardSheetState();
}

class _CourseCreateWizardSheetState extends State<_CourseCreateWizardSheet> {
  final _pageController = PageController();
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _semesterController = TextEditingController();
  final _termsController = TextEditingController();
  CourseLanguage _language = CourseLanguage.zhTW;
  int _step = 0;

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _descController.dispose();
    _semesterController.dispose();
    _termsController.dispose();
    super.dispose();
  }

  void _next() {
    if (_step == 0 && _nameController.text.trim().isEmpty) return;
    if (_step == 0) {
      setState(() => _step = 1);
      _pageController.nextPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
      return;
    }
    _submit();
  }

  void _submit() {
    final terms = _termsController.text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    Navigator.pop(
      context,
      CourseDraft(
        name: _nameController.text.trim(),
        description: _descController.text.trim(),
        semester: _semesterController.text.trim(),
        language: _language,
        terminology: terms,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _step == 0 ? '新增課程' : '領域設定',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _step == 0 ? '建立本學期修課項目' : '專有名詞會帶入即時錄音修正、AI 排版與問答',
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _StepDot(active: _step >= 0, label: '1'),
              Expanded(child: Container(height: 2, color: AppColors.border)),
              _StepDot(active: _step >= 1, label: '2'),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: _step == 0 ? 280 : 320,
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _buildStepOne(),
                _buildStepTwo(),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (_step > 0)
                TextButton(
                  onPressed: () {
                    setState(() => _step = 0);
                    _pageController.previousPage(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOut,
                    );
                  },
                  child: const Text('上一步'),
                ),
              const Spacer(),
              FilledButton(
                onPressed: _next,
                child: Text(_step == 0 ? '下一步' : '建立課程'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepOne() {
    return ListView(
      children: [
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: '課程名稱 *',
            hintText: '例：作業系統',
          ),
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _semesterController,
          decoration: const InputDecoration(
            labelText: '學期',
            hintText: '例：114-1',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _descController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: '課程描述',
            hintText: '例：探討 Process、Memory Management',
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<CourseLanguage>(
          value: _language,
          decoration: const InputDecoration(labelText: '授課語言'),
          items: CourseLanguage.values
              .map(
                (lang) => DropdownMenuItem(
                  value: lang,
                  child: Text(lang.label),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) setState(() => _language = value);
          },
        ),
      ],
    );
  }

  Widget _buildStepTwo() {
    return ListView(
      children: [
        TextField(
          controller: _termsController,
          maxLines: 8,
          decoration: const InputDecoration(
            labelText: '專有名詞（每行一個）',
            hintText:
                'Operating System\nProcess\nThread\n作業系統\n記憶體管理',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          '這些詞彙會在「即時錄音」與「自動排版」時優先修正，提升 STT 錯字還原率。',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.5),
        ),
      ],
    );
  }
}

class _StepDot extends StatelessWidget {
  final bool active;
  final String label;

  const _StepDot({required this.active, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: active ? AppColors.accent : AppColors.border,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: active ? const Color(0xFF131314) : AppColors.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}
