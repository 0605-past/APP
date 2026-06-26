import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../models/chapter.dart';
import '../models/course.dart';
import '../models/speech_segment.dart';
import '../models/note_block.dart';
import '../models/chapter_question_result.dart';
import '../models/chat_source.dart';
import '../models/review_question.dart';
import '../models/studio_tool.dart';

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

  static String _pickTextFromMap(
    Map<String, dynamic> data,
    List<String> keys,
  ) {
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

  /// 從 API / Google Sheets 回應解析 segments
  static List<SpeechSegment> _parseSegments(dynamic raw) {
    if (raw == null) return [];

    dynamic decoded = raw;
    if (raw is String && raw.trim().isNotEmpty) {
      decoded = jsonDecode(raw);
    }

    if (decoded is List) {
      return decoded
          .map((e) => SpeechSegment.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    if (decoded is Map<String, dynamic> && decoded['segments'] is List) {
      return (decoded['segments'] as List)
          .map((e) => SpeechSegment.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    return [];
  }

  static List<NoteBlock> _parseBlocks(dynamic raw) {
    if (raw == null) return [];

    dynamic decoded = raw;
    if (raw is String && raw.trim().isNotEmpty) {
      decoded = jsonDecode(raw);
    }

    if (decoded is List) {
      return decoded
          .map((e) => NoteBlock.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    return [];
  }

  /// 取得章節內容（n8n → Google Sheets）
  /// n8n Webhook 查詢參數為 ?id=章節ID
  Future<Chapter> getChapterContent(String chapterId) async {
    try {
      final url = Uri.parse(
        '$_baseUrl/webhook/get-chapter-content?id=$chapterId',
      );
      final response = await http.get(url);

      if (response.statusCode == 404) {
        return Chapter(
          id: chapterId,
          courseName: 'Unknown',
          segments: [],
          lastUpdated: DateTime.now(),
        );
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data is Map<String, dynamic>) {
          return Chapter.fromJson({
            'id': data['chapter_id'] ?? data['id'] ?? chapterId,
            'course_name': data['course_name'] ?? 'Unknown',
            'segments': _parseSegments(
              data['segments'] ?? data['segments_json'],
            ),
            'blocks': _parseBlocks(data['blocks'] ?? data['blocks_json']),
            'last_updated':
                data['last_updated'] ?? DateTime.now().toIso8601String(),
          });
        }
      }

      throw Exception('Failed to load chapter: ${response.statusCode}');
    } catch (e) {
      debugPrint('Error loading chapter: $e');
      rethrow;
    }
  }

  /// 儲存章節內容（n8n 本機靜態儲存）
  Future<bool> saveChapterContent(
    Chapter chapter, {
    String? chapterName,
    ChapterMode? chapterMode,
  }) async {
    try {
      final url = Uri.parse('$_baseUrl/webhook/save-chapter-content');
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json; charset=utf-8"},
        body: jsonEncode({
          'chapter_id': chapter.id,
          'course_name': chapter.courseName,
          'chapter_name': chapterName ?? '',
          'chapter_mode': chapterMode?.name ?? '',
          'segments': chapter.segments.map((e) => e.toJson()).toList(),
          'blocks': chapter.blocks
              .map((e) => e.toJson(includeBinary: false))
              .toList(),
          'last_updated': chapter.lastUpdated.toIso8601String(),
          'block_count': chapter.blocks.length,
        }),
      );

      if (response.statusCode == 200) {
        return true;
      } else {
        throw Exception('Failed to save chapter: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error saving chapter: $e');
      rethrow;
    }
  }

  /// 儲存課程目錄（含章節列表）至 n8n
  Future<bool> saveCourses(List<Course> courses) async {
    try {
      final url = Uri.parse('$_baseUrl/webhook/save-courses');
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json; charset=utf-8"},
        body: jsonEncode({
          'courses': courses.map((c) => c.toJson()).toList(),
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Error saving courses: $e');
      return false;
    }
  }

  /// 從 n8n 還原課程目錄
  Future<List<Course>> getCourses() async {
    try {
      final url = Uri.parse('$_baseUrl/webhook/get-courses');
      final response = await http.get(url);
      if (response.statusCode != 200) return [];

      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map<String, dynamic>) return [];

      final list = data['courses'] as List<dynamic>? ?? [];
      return list
          .map((e) => Course.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('Error loading courses: $e');
      return [];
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
      final answer = _pickTextFromMap(
        parsed,
        const ['answer', 'output', 'result', 'content', 'text'],
      );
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

  /// 處理向量嵌入 (向語音片段添加向量索引)
  Future<bool> processVectorEmbedding({
    required String fileId,
    required String content,
  }) async {
    try {
      final url = Uri.parse('$_baseUrl/webhook/ai-fix');
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "file_id": fileId,
          "content": content,
          "metadata": {"timestamp": DateTime.now().toIso8601String()},
        }),
      );

      if (response.statusCode == 200) {
        return true;
      } else {
        throw Exception('Vector embedding failed: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error processing vector embedding: $e');
      rethrow;
    }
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

    if (response.statusCode == 200) {
      return _extractTextFromResponse(
        response,
        keys: const ['extracted_text', 'output', 'result', 'content', 'summary'],
        actionLabel: '連結摘要',
      );
    }

    throw Exception('連結摘要失敗 (HTTP ${response.statusCode})');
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
