import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// 伺服器定稿的一句話（時間為音訊時間軸上的秒數）
class AsrSegment {
  final int index;
  final double start;
  final double end;
  final String text;

  const AsrSegment({
    required this.index,
    required this.start,
    required this.end,
    required this.text,
  });
}

class AsrPollResult {
  final List<AsrSegment> segments;

  /// 尚未結束的那一句的即時預覽；沒有則為 null
  final String? partial;
  final String? error;

  const AsrPollResult({required this.segments, this.partial, this.error});
}

/// 本機 Whisper 即時辨識（tool/speech_lab/asr_stream.py）的 HTTP 客戶端
class WhisperAsrClient {
  final String baseUrl;
  final String sessionId;

  WhisperAsrClient({required this.baseUrl, required this.sessionId});

  /// 啟動場次的辨識；失敗回傳原因，成功回傳 null
  Future<String?> start({
    required String course,
    required List<String> terms,
  }) async {
    try {
      final r = await http
          .post(
            Uri.parse('$baseUrl/sessions/$sessionId/asr/start'),
            headers: const {'Content-Type': 'application/json; charset=utf-8'},
            body: jsonEncode({'course': course, 'terms': terms}),
          )
          .timeout(const Duration(seconds: 8));
      if (r.statusCode == 200) return null;
      if (r.statusCode == 503) return 'Whisper 還在載入或載入失敗';
      return 'Whisper 啟動失敗（HTTP ${r.statusCode}）';
    } catch (e) {
      return 'Whisper 連線失敗：$e';
    }
  }

  Future<AsrPollResult?> poll(int after) => _get('GET', 'poll', after);

  /// 錄音結束：伺服器把還沒定稿的音訊全部辨識完再回傳
  Future<AsrPollResult?> flush(int after) =>
      _get('POST', 'flush', after, timeout: const Duration(seconds: 60));

  Future<AsrPollResult?> _get(
    String method,
    String action,
    int after, {
    Duration timeout = const Duration(seconds: 6),
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/sessions/$sessionId/asr/$action?after=$after',
      );
      final r = await (method == 'GET' ? http.get(uri) : http.post(uri))
          .timeout(timeout);
      if (r.statusCode != 200) return null;
      final json = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final segs = (json['segments'] as List<dynamic>? ?? const [])
          .map(
            (e) => AsrSegment(
              index: (e['i'] as num).toInt(),
              start: (e['start'] as num).toDouble(),
              end: (e['end'] as num).toDouble(),
              text: (e['text'] as String).trim(),
            ),
          )
          .toList();
      final partial = (json['partial'] as Map<String, dynamic>?)?['text'];
      return AsrPollResult(
        segments: segs,
        partial: partial is String && partial.trim().isNotEmpty
            ? partial.trim()
            : null,
        error: json['error'] as String?,
      );
    } catch (e) {
      debugPrint('Whisper $action 失敗: $e');
      return null;
    }
  }
}
