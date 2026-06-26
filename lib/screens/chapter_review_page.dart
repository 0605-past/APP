import 'package:flutter/material.dart';

import '../models/chapter.dart';
import '../models/course.dart';
import '../models/review_question.dart';
import '../services/api_service.dart';
import '../services/chapter_content_store.dart';
import '../theme/app_theme.dart';
import 'editor_screen.dart';

/// 依章節筆記產生題目並 AI 批改
class ChapterReviewPage extends StatefulWidget {
  final Course course;
  final CourseChapter chapter;

  const ChapterReviewPage({
    super.key,
    required this.course,
    required this.chapter,
  });

  @override
  State<ChapterReviewPage> createState() => _ChapterReviewPageState();
}

class _ChapterReviewPageState extends State<ChapterReviewPage> {
  final _api = ApiService();
  final _answerControllers = <String, TextEditingController>{};
  final _checkResults = <String, ReviewCheckResult?>{};
  final _checking = <String, bool>{};

  List<ReviewQuestion> _questions = [];
  bool _loading = false;
  String? _error;
  Chapter? _chapter;

  @override
  void initState() {
    super.initState();
    _loadAndGenerate();
  }

  @override
  void dispose() {
    for (final c in _answerControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadAndGenerate() async {
    setState(() {
      _loading = true;
      _error = null;
      _questions = [];
      _checkResults.clear();
    });

    await ChapterContentStore.instance.ensureLoaded();
    _chapter = ChapterContentStore.instance.get(widget.chapter.id);

    if (_chapter == null || !_chapter!.hasNoteContent) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = null;
        });
      }
      return;
    }

    try {
      final questions = await _api.generateReviewQuiz(
        chapterId: widget.chapter.id,
        context: _chapter!.buildAiContext(),
        courseName: widget.course.name,
        terminology: widget.course.terminology,
      );

      for (final c in _answerControllers.values) {
        c.dispose();
      }
      _answerControllers.clear();

      for (final q in questions) {
        _answerControllers[q.id] = TextEditingController();
        _checkResults[q.id] = null;
        _checking[q.id] = false;
      }

      if (mounted) {
        setState(() {
          _questions = questions;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _checkAnswer(ReviewQuestion question) async {
    final answer = _answerControllers[question.id]?.text.trim() ?? '';
    if (answer.isEmpty) {
      _showSnack('請先填寫答案');
      return;
    }
    if (_chapter == null) return;

    setState(() => _checking[question.id] = true);

    try {
      final result = await _api.checkReviewAnswer(
        context: _chapter!.buildAiContext(),
        question: question,
        userAnswer: answer,
        courseName: widget.course.name,
        terminology: widget.course.terminology,
      );
      if (mounted) {
        setState(() {
          _checkResults[question.id] = result;
          _checking[question.id] = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _checking[question.id] = false);
        _showSnack(e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('複習測驗', style: TextStyle(fontSize: 18)),
            Text(
              '${widget.course.name} · ${widget.chapter.name}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.normal,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          if (_chapter?.hasNoteContent == true)
            IconButton(
              onPressed: _loading ? null : _loadAndGenerate,
              icon: const Icon(Icons.refresh),
              tooltip: '重新出題',
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2),
            SizedBox(height: 16),
            Text('AI 正在依你的筆記出題…', style: TextStyle(color: AppColors.textSecondary)),
          ],
        ),
      );
    }

    if (_chapter == null || !_chapter!.hasNoteContent) {
      return _emptyNotesState();
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 40, color: AppColors.recording),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _loadAndGenerate,
                child: const Text('重試'),
              ),
            ],
          ),
        ),
      );
    }

    if (_questions.isEmpty) {
      return const Center(child: Text('沒有產生題目'));
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      itemCount: _questions.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == 0) return _buildIntroCard();
        final q = _questions[index - 1];
        return _QuestionCard(
          index: index,
          question: q,
          controller: _answerControllers[q.id]!,
          checking: _checking[q.id] ?? false,
          result: _checkResults[q.id],
          onCheck: () => _checkAnswer(q),
        );
      },
    );
  }

  Widget _emptyNotesState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.note_alt_outlined,
              size: 48,
              color: AppColors.textMuted.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            const Text(
              '尚無筆記內容',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              '請先錄音、輸入筆記或插入投影片，再來複習測驗。',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, height: 1.5),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SpeechEditorScreen(
                      courseChapter: widget.chapter,
                      courseName: widget.course.name,
                      selectedCourseId: widget.course.id,
                      course: widget.course,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.edit_note_outlined),
              label: const Text('前往筆記'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIntroCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accentTeal.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.accentTeal.withValues(alpha: 0.25)),
      ),
      child: const Text(
        '題目依你的章節筆記自動出題（專有名詞、觀念、計算等）。'
        '填寫答案後點「AI 檢查」，會告訴你是否真正理解，並指出可能不熟之處。',
        style: TextStyle(fontSize: 13, height: 1.55, color: AppColors.textSecondary),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  final int index;
  final ReviewQuestion question;
  final TextEditingController controller;
  final bool checking;
  final ReviewCheckResult? result;
  final VoidCallback onCheck;

  const _QuestionCard({
    required this.index,
    required this.question,
    required this.controller,
    required this.checking,
    required this.result,
    required this.onCheck,
  });

  Color _scoreColor(int score) {
    if (score >= 80) return AppColors.accentTeal;
    if (score >= 50) return const Color(0xFFFFB347);
    return AppColors.recording;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '第 $index 題',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Chip(
                label: Text(question.typeLabel, style: const TextStyle(fontSize: 11)),
                visualDensity: VisualDensity.compact,
                backgroundColor: AppColors.surfaceCenter,
                side: BorderSide.none,
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            question.prompt,
            style: const TextStyle(
              fontSize: 15,
              height: 1.55,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
          if (question.hint != null && question.hint!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '提示：${question.hint}',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textMuted.withValues(alpha: 0.95),
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            maxLines: question.type == ReviewQuestionType.calculation ? 4 : 3,
            enabled: !checking,
            decoration: InputDecoration(
              hintText: '在此填寫你的答案…',
              filled: true,
              fillColor: AppColors.surfaceCenter,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: checking ? null : onCheck,
              icon: checking
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.fact_check_outlined, size: 18),
              label: Text(checking ? '檢查中…' : 'AI 檢查'),
            ),
          ),
          if (result != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _scoreColor(result!.score).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _scoreColor(result!.score).withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '${result!.score} 分',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _scoreColor(result!.score),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        result!.understood
                            ? Icons.check_circle_outline
                            : Icons.info_outline,
                        size: 18,
                        color: _scoreColor(result!.score),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        result!.understood ? '理解良好' : '尚需加強',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _scoreColor(result!.score),
                        ),
                      ),
                    ],
                  ),
                  if (result!.feedback.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      result!.feedback,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                  if (result!.gaps.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      '可能不夠熟：',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ...result!.gaps.map(
                      (g) => Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('• ', style: TextStyle(color: AppColors.recording)),
                            Expanded(
                              child: Text(
                                g,
                                style: const TextStyle(fontSize: 12, height: 1.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (result!.explanation.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      '詳細說明',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      result!.explanation,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.55,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
