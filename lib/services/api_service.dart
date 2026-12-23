import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../models/chapter_question_result.dart';
import '../models/chat_source.dart';
import '../models/review_question.dart';
import '../models/studio_tool.dart';
import '../utils/image_mime.dart';

/// API 服務層 - 集中管理所有網路請求
class ApiService {
  /// 開發用 n8n 主機（手機連同一 Wi‑Fi 時用電腦區網 IP）
  static const String _mobileDevHost = '192.168.40.12';

  /// Web / 桌面維持 localhost；iOS / Android 改連區網 n8n
  static String get _baseUrl {
    const override = String.fromEnvironment('API_BASE_URL');
    if (override.isNotEmpty) return override;

    if (kIsWeb) return 'http://localhost:5678';

    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
      case TargetPlatform.android:
        return 'http://$_mobileDevHost:5678';
      default:
        return 'http://localhost:5678';
    }
  }

  static const _emptyWebhookHint =
      'n8n 回傳空白內容（工作流可能在 Build Prompt 或 AI Agent 節點失敗）。'
      '請到 n8n → Executions 查看錯誤訊息，'
      r'並確認 Respond 節點用 Expression：={{ { "answer": $json.output } }}';

  static String _formatApiError(String actionLabel, String detail) {
    final lower = detail.toLowerCase();
    if (lower.contains('429') ||
        lower.contains('quota') ||
        lower.contains('too many requests') ||
        detail.contains('配額')) {
      final retryMatch = RegExp(
        r'retry in ([\d.]+)s',
        caseSensitive: false,
      ).firstMatch(detail);
      final waitHint = retryMatch != null
          ? '約 ${double.parse(retryMatch.group(1)!).ceil()} 秒後再試。'
          : '請等 1–2 分鐘再試。';
      return '$actionLabel：Gemini 免費 API 配額已用完（每分鐘約 20 次）。'
          '$waitHint'
          '可在 n8n 換模型、啟用付費方案，或減少連續請求（OCR + 問答 + 摘要）。';
    }
    if (lower.contains('503') ||
        lower.contains('service unavailable') ||
        lower.contains('high demand') ||
        detail.contains('過載')) {
      return '$actionLabel：Gemini 模型目前過載（503），屬暫時性問題。'
          '請等 1–2 分鐘再試，或在 n8n 的 Gemini 節點改為 models/gemini-2.0-flash。';
    }
    return '$actionLabel：$detail';
  }

  /// 從 webhook 回應解析文字（支援 JSON、純文字、空回應）
  static String _extractTextFromResponse(
    http.Response response, {
    required List<String> keys,
    required String actionLabel,
  }) {
    final status = response.statusCode;
    final rawBody = _normalizeRawBody(utf8.decode(response.bodyBytes));

    if (status != 200) {
      if (rawBody.isNotEmpty) {
        final parsed = _tryParseJson(rawBody);
        if (parsed is Map && parsed['message'] != null) {
          throw Exception(
            _formatApiError(actionLabel, parsed['message'].toString()),
          );
        }
        throw Exception(_formatApiError(actionLabel, rawBody));
      }
      throw Exception('$actionLabel 失敗 (HTTP $status)');
    }

    if (rawBody.isEmpty) {
      throw Exception('$actionLabel：$_emptyWebhookHint');
    }

    final parsed = _tryParseJson(rawBody);
    if (parsed == null) {
      return rawBody;
    }

    if (parsed is String && parsed.trim().isNotEmpty) {
      return parsed.trim();
    }

    if (parsed is List && parsed.isNotEmpty) {
      final first = parsed.first;
      if (first is Map<String, dynamic>) {
        return _pickTextFromMap(first, keys);
      }
      return first.toString();
    }

    if (parsed is Map<String, dynamic>) {
      return _pickTextFromMap(parsed, keys);
    }

    return rawBody;
  }

  /// n8n Text 模式 + Expression 有時回傳 `={"answer":...}` 前綴
  static String _normalizeRawBody(String body) {
    var trimmed = body.trim();
    while (trimmed.startsWith('=')) {
      trimmed = trimmed.substring(1).trim();
    }
    return trimmed;
  }

  static dynamic _tryParseJson(String body) {
    final normalized = _normalizeRawBody(body);
    try {
      return jsonDecode(normalized);
    } catch (_) {
      final start = normalized.indexOf('{');
      final end = normalized.lastIndexOf('}');
      if (start >= 0 && end > start) {
        try {
          return jsonDecode(normalized.substring(start, end + 1));
        } catch (_) {
          return null;
        }
      }
      return null;
    }
  }

  static String _pickTextFromMap(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value == null) continue;
      if (value is String && value.trim().isNotEmpty) return value.trim();
      if (value is Map && value['content'] is String) {
        return (value['content'] as String).trim();
      }
      if (value.toString().trim().isNotEmpty) return value.toString().trim();
    }

    final nested = data['data'];
    if (nested is Map<String, dynamic>) {
      return _pickTextFromMap(nested, keys);
    }

    if (data.isNotEmpty) {
      return data.values
          .where((v) => v != null && v.toString().trim().isNotEmpty)
          .map((v) => v.toString())
          .join('\n');
    }

    throw Exception('n8n 回傳 JSON 但缺少預期欄位（${keys.join(' / ')}）');
  }

  Future<http.Response> _postJson(String path, Map<String, dynamic> body) {
    final url = Uri.parse('$_baseUrl/webhook/$path');
    return http
        .post(
          url,
          headers: const {"Content-Type": "application/json; charset=utf-8"},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 120));
  }

  // 課程／章節持久化已改走 Supabase（CloudDataService）。
  // n8n 僅保留 AI 工作流（ai-format、chat、summary、process-image/link、quiz）。

  /// 依課程名稱／描述，讓 AI 建議這門課可能出現的專有名詞（失敗回傳空清單，不拋錯）
  Future<List<String>> suggestCourseTerms({
    required String courseName,
    String description = '',
    String language = 'zh-TW',
  }) async {
    try {
      final response = await _postJson('suggest-terms', {
        'course_name': courseName,
        'description': description,
        'language': language,
      }).timeout(const Duration(seconds: 40));
      if (response.statusCode != 200) {
        debugPrint('suggest-terms HTTP ${response.statusCode}');
        return const [];
      }
      final parsed = _tryParseJson(utf8.decode(response.bodyBytes));
      final dynamic raw = parsed is List
          ? (parsed.isNotEmpty && parsed.first is Map
                ? (parsed.first as Map)['terms']
                : parsed)
          : (parsed is Map ? parsed['terms'] : null);
      if (raw is! List) return const [];
      final seen = <String>{};
      return raw
          .map((e) => e.toString().trim())
          .where((t) => t.length >= 2 && seen.add(t.toLowerCase()))
          .toList();
    } catch (e) {
      debugPrint('suggest-terms error: $e');
      return const [];
    }
  }

  /// 處理 AI 修正（ai-fix 工作流：知識精煉 / 自動排版）
  Future<String> applyAiCorrection({
    required String instruction,
    required String transcript,
    String actionLabel = 'AI 修正',
    bool preserveMarkdown = false,
  }) async {
    try {
      final response = await _postJson('ai-fix', {
        "instruction": instruction,
        "transcript": transcript,
        "preserve_markdown": preserveMarkdown,
      });

      if (response.statusCode == 200) {
        return _extractTextFromResponse(
          response,
          keys: const ['fixed_transcript', 'output', 'result', 'content'],
          actionLabel: actionLabel,
        );
      } else {
        throw Exception('AI correction failed: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error in AI correction: $e');
      rethrow;
    }
  }

  /// 向 AI 提問（無筆記＝預習問答；有筆記＝依章節內容＋出處）
  Future<ChapterQuestionResult> askChapterQuestion({
    required String chapterId,
    required String userQuestion,
    required String context,
    String? courseName,
    bool hasChapterContent = false,
    List<String> terminology = const [],
  }) async {
    try {
      final response = await _postJson('chat-with-chapter', {
        "chapter_id": chapterId,
        "user_question": userQuestion,
        "context": context,
        "course_name": courseName ?? '',
        "has_chapter_content": hasChapterContent,
        "terminology": terminology,
        "answer_mode": hasChapterContent ? "chapter" : "general",
        "include_sources": hasChapterContent,
      });

      if (response.statusCode == 200) {
        return _parseChapterQuestionResponse(response);
      }

      final rawBody = _normalizeRawBody(utf8.decode(response.bodyBytes));
      if (rawBody.isNotEmpty) {
        final parsed = _tryParseJson(rawBody);
        if (parsed is Map && parsed['message'] != null) {
          throw Exception(
            _formatApiError('AI 問答', parsed['message'].toString()),
          );
        }
        throw Exception(_formatApiError('AI 問答', rawBody));
      }
      throw Exception('AI 問答失敗 (HTTP ${response.statusCode})');
    } catch (e) {
      debugPrint('Error in chat request: $e');
      rethrow;
    }
  }

  static ChapterQuestionResult _parseChapterQuestionResponse(
    http.Response response,
  ) {
    final rawBody = _normalizeRawBody(utf8.decode(response.bodyBytes));
    if (rawBody.isEmpty) {
      throw Exception('AI 問答：$_emptyWebhookHint');
    }

    var parsed = _tryParseJson(rawBody);

    // n8n Respond 誤用 JSON.stringify 時，body 可能是被引號包住的 JSON 字串
    if (parsed is String && parsed.trim().isNotEmpty) {
      final inner = _tryParseJson(parsed);
      if (inner != null) parsed = inner;
    }

    if (parsed is Map<String, dynamic>) {
      final answer = _pickTextFromMap(parsed, const [
        'answer',
        'output',
        'result',
        'content',
        'text',
      ]);
      final sources = _parseSources(parsed['sources']);
      return ChapterQuestionResult(
        answer: answer.isNotEmpty ? answer : 'AI 無法回答這個問題。',
        sources: sources,
      );
    }

    if (parsed is List && parsed.isNotEmpty) {
      final first = parsed.first;
      if (first is Map<String, dynamic>) {
        return _parseChapterQuestionResponse(
          http.Response.bytes(
            utf8.encode(jsonEncode(first)),
            response.statusCode,
          ),
        );
      }
    }

    return ChapterQuestionResult(answer: rawBody);
  }

  static List<ChatSource> _parseSources(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ChatSource.fromJson)
        .where((s) => s.isValid)
        .toList();
  }

  /// 圖片 OCR / Vision 分析
  Future<String> processImageBlock({
    required String chapterId,
    required String blockId,
    required String base64Data,
    required String name,
    String? courseName,
  }) async {
    final response = await _postJson('process-image', {
      'chapter_id': chapterId,
      'block_id': blockId,
      'image_base64': base64Data,
      'mime_type': detectImageMime(base64Data, name: name),
      'name': name,
      'course_name': courseName ?? '',
    });

    if (response.statusCode == 404) {
      throw Exception('n8n 尚未建立 process-image 工作流');
    }

    if (response.statusCode == 200) {
      return _extractTextFromResponse(
        response,
        keys: const ['extracted_text', 'output', 'result', 'content', 'text'],
        actionLabel: '圖片分析',
      );
    }

    throw Exception('圖片分析失敗 (HTTP ${response.statusCode})');
  }

  /// 網址摘要
  Future<String> processLinkBlock({
    required String chapterId,
    required String blockId,
    required String url,
    String? courseName,
  }) async {
    final response = await _postJson('process-link', {
      'chapter_id': chapterId,
      'block_id': blockId,
      'url': url,
      'course_name': courseName ?? '',
    });

    if (response.statusCode == 404) {
      throw Exception('n8n 尚未建立 process-link 工作流');
    }

    return _extractTextFromResponse(
      response,
      keys: const ['extracted_text', 'output', 'result', 'content', 'summary'],
      actionLabel: '連結摘要',
    );
  }

  /// 更新 API 伺服器 URL (用於測試或部署切換)
  static String getBaseUrl() => _baseUrl;

  /// 工作室通用 webhook 呼叫
  Future<String> callStudioTool({
    required StudioToolType tool,
    required String chapterId,
    required String context,
  }) async {
    try {
      final response = await _postJson(tool.webhook, {
        "chapter_id": chapterId,
        "context": context,
        "tool": tool.name,
      });

      if (response.statusCode == 404) {
        throw Exception(
          'n8n 尚未建立「${tool.label}」工作流\n'
          '請新增 Webhook：POST /webhook/${tool.webhook}',
        );
      }

      if (response.statusCode == 200) {
        return _extractTextFromResponse(
          response,
          keys: const ['output', 'result', 'content', 'fixed_transcript'],
          actionLabel: tool.label,
        );
      }

      throw Exception('${tool.label} 失敗 (HTTP ${response.statusCode})');
    } catch (e) {
      debugPrint('Studio tool ${tool.webhook} error: $e');
      rethrow;
    }
  }

  /// 依章節筆記產生複習測驗題
  Future<List<ReviewQuestion>> generateReviewQuiz({
    required String chapterId,
    required String context,
    String? courseName,
    List<String> terminology = const [],
  }) async {
    try {
      final response = await _postJson('review-quiz', {
        'action': 'generate',
        'chapter_id': chapterId,
        'context': context,
        'course_name': courseName ?? '',
        'terminology': terminology,
      });

      if (response.statusCode == 404) {
        throw Exception(
          'n8n 尚未建立 review-quiz 工作流\n'
          '請匯入 n8n/workflows/ia-review-quiz.json 並啟用',
        );
      }

      if (response.statusCode != 200) {
        throw Exception(_parseErrorBody(response, '產生複習題'));
      }

      final parsed = _parseJsonMap(response);
      final raw = parsed['questions'];
      if (raw is! List || raw.isEmpty) {
        throw Exception('AI 未產生題目，請確認章節有足夠筆記內容');
      }

      return raw
          .whereType<Map<String, dynamic>>()
          .map(ReviewQuestion.fromJson)
          .where((q) => q.prompt.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('generateReviewQuiz error: $e');
      rethrow;
    }
  }

  /// AI 檢查單題答案
  Future<ReviewCheckResult> checkReviewAnswer({
    required String context,
    required ReviewQuestion question,
    required String userAnswer,
    String? courseName,
    List<String> terminology = const [],
  }) async {
    try {
      final response = await _postJson('review-quiz', {
        'action': 'check',
        'context': context,
        'course_name': courseName ?? '',
        'terminology': terminology,
        'user_answer': userAnswer,
        'question': {
          'id': question.id,
          'type': question.type.apiValue,
          'type_label': question.typeLabel,
          'prompt': question.prompt,
        },
      });

      if (response.statusCode == 404) {
        throw Exception('n8n 尚未建立 review-quiz 工作流');
      }

      if (response.statusCode != 200) {
        throw Exception(_parseErrorBody(response, '檢查答案'));
      }

      return ReviewCheckResult.fromJson(_parseJsonMap(response));
    } catch (e) {
      debugPrint('checkReviewAnswer error: $e');
      rethrow;
    }
  }

  Map<String, dynamic> _parseJsonMap(http.Response response) {
    final rawBody = _normalizeRawBody(utf8.decode(response.bodyBytes));
    var parsed = _tryParseJson(rawBody);
    if (parsed is String) {
      final inner = _tryParseJson(parsed);
      if (inner != null) parsed = inner;
    }
    if (parsed is Map<String, dynamic>) return parsed;
    if (parsed is List &&
        parsed.isNotEmpty &&
        parsed.first is Map<String, dynamic>) {
      return parsed.first as Map<String, dynamic>;
    }
    throw Exception('無法解析伺服器回應');
  }

  String _parseErrorBody(http.Response response, String label) {
    final rawBody = _normalizeRawBody(utf8.decode(response.bodyBytes));
    if (rawBody.isEmpty) return '$label 失敗 (HTTP ${response.statusCode})';
    final parsed = _tryParseJson(rawBody);
    if (parsed is Map && parsed['message'] != null) {
      return _formatApiError(label, parsed['message'].toString());
    }
    return _formatApiError(label, rawBody);
  }
}
