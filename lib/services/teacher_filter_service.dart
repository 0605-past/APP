import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'account_session.dart';
import 'pcm_streamer.dart';

/// 逐句判斷結果
enum TeacherLabel { teacher, uncertain, other }

class TeacherClassifyResult {
  final TeacherLabel label;
  final double? score;
  final String? reason;

  const TeacherClassifyResult(this.label, {this.score, this.reason});
}

/// 被過濾掉（判定不是老師）的句子，可在「已過濾」清單裡加回筆記
class FilteredSegment {
  String text;
  final double? score;
  final DateTime at;
  bool restored;

  FilteredSegment({
    required this.text,
    this.score,
    required this.at,
    this.restored = false,
  });
}

class TeacherLockResult {
  final bool ok;
  final String message;

  const TeacherLockResult(this.ok, this.message);
}

/// 老師聲紋鎖定：音訊串流到本機 Python 伺服器，之後逐句詢問「是不是老師」
class TeacherFilterService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'SPEECH_API_URL',
    defaultValue: 'http://localhost:8765',
  );

  final String baseUrl;
  final PcmStreamer _streamer = PcmStreamer();

  String? _sessionId;
  double? _firstSampleEpochMs;
  bool _locked = false;

  TeacherFilterService({this.baseUrl = defaultBaseUrl});

  bool get isSupported => _streamer.isSupported;
  bool get isActive => _sessionId != null;
  String? get sessionId => _sessionId;

  /// 已經有場次就沿用；沒有才建立（Whisper 辨識與老師聲紋過濾共用同一個音訊串流）
  Future<String?> ensureStarted() async {
    if (isActive) return null;
    return start();
  }

  /// 音訊時間軸上的秒數 → 牆上時間
  DateTime wallAt(double sec) => DateTime.fromMillisecondsSinceEpoch(
    ((_firstSampleEpochMs ?? 0) + sec * 1000).round(),
  );
  bool get isLocked => _locked;

  Future<bool> isServerReachable() async {
    try {
      final r = await http
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(milliseconds: 1500));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// 開始一個場次並開始串流音訊；失敗回傳錯誤訊息，成功回傳 null
  Future<String?> start() async {
    await stop();
    if (!await isServerReachable()) {
      return '連不到老師聲紋伺服器（$baseUrl）。請先執行 scripts\\run-speech-server.ps1';
    }
    try {
      final r = await http
          .post(
            Uri.parse('$baseUrl/sessions'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'user_id': AccountSession.instance.userId ?? '',
            }),
          )
          .timeout(const Duration(seconds: 5));
      if (r.statusCode != 200) return '建立場次失敗（HTTP ${r.statusCode}）';
      final sid = (jsonDecode(r.body) as Map<String, dynamic>)['session_id'];
      final started = await _streamer.start(baseUrl, sid as String);
      if (!started.ok || started.firstSampleEpochMs == null) {
        return '無法開啟麥克風串流：${started.error ?? '未知原因'}';
      }
      _sessionId = sid;
      _firstSampleEpochMs = started.firstSampleEpochMs;
      _locked = false;
      return null;
    } catch (e) {
      return '啟動老師聲紋過濾失敗：$e';
    }
  }

  /// 把牆上時間換成音訊時間軸上的秒數
  double secondsAt(DateTime t) =>
      (t.millisecondsSinceEpoch - (_firstSampleEpochMs ?? 0)) / 1000.0;

  /// 使用者按「這是老師」：用最近 [windowSec] 秒音訊建立聲紋
  Future<TeacherLockResult> lock({double windowSec = 30}) async {
    final sid = _sessionId;
    if (sid == null) return const TeacherLockResult(false, '尚未開始過濾');
    final end = secondsAt(DateTime.now());
    try {
      final r = await http
          .post(
            Uri.parse('$baseUrl/sessions/$sid/lock'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'start': end - windowSec, 'end': end}),
          )
          .timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) {
        return TeacherLockResult(false, '鎖定失敗（HTTP ${r.statusCode}）');
      }
      final json = jsonDecode(r.body) as Map<String, dynamic>;
      if (json['ok'] != true) {
        return TeacherLockResult(false, '${json['reason'] ?? '鎖定失敗'}');
      }
      _locked = true;
      final sec = (json['speech_sec'] as num).round();
      return TeacherLockResult(true, '已鎖定老師聲音（樣本 $sec 秒），之後只收老師');
    } catch (e) {
      return TeacherLockResult(false, '鎖定失敗：$e');
    }
  }

  /// 判斷一段時間（牆上時間）的說話聲是不是老師
  Future<TeacherClassifyResult> classify(DateTime start, DateTime end) async {
    final sid = _sessionId;
    if (sid == null || !_locked) {
      return const TeacherClassifyResult(TeacherLabel.teacher);
    }
    final r = await http
        .post(
          Uri.parse('$baseUrl/sessions/$sid/classify'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'start': secondsAt(start),
            'end': secondsAt(end),
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) {
      throw http.ClientException('HTTP ${r.statusCode}');
    }
    final json = jsonDecode(r.body) as Map<String, dynamic>;
    final label = switch (json['label']) {
      'teacher' => TeacherLabel.teacher,
      'other' => TeacherLabel.other,
      _ => TeacherLabel.uncertain,
    };
    return TeacherClassifyResult(
      label,
      score: (json['score'] as num?)?.toDouble(),
      reason: json['reason'] as String?,
    );
  }

  /// 停止串流並結束場次（伺服器會把整場音訊存成 wav）
  Future<void> stop() async {
    final sid = _sessionId;
    _sessionId = null;
    _locked = false;
    await _streamer.stop();
    if (sid == null) return;
    try {
      await http
          .post(Uri.parse('$baseUrl/sessions/$sid/finish'))
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      debugPrint('結束老師聲紋場次失敗: $e');
    }
  }
}
