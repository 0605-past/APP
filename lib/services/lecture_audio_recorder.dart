import 'dart:typed_data';

import 'lecture_audio_recorder_stub.dart'
    if (dart.library.html) 'lecture_audio_recorder_web.dart'
    as platform;

/// 一次課堂錄音的結果
class LectureAudioClip {
  final Uint8List bytes;
  final String mimeType;
  final String extension;
  final int durationMs;

  const LectureAudioClip({
    required this.bytes,
    required this.mimeType,
    required this.extension,
    required this.durationMs,
  });
}

/// 與即時語音辨識並行的原始音訊錄製（供聲紋／說話者分離離線實驗使用）
///
/// 刻意關閉瀏覽器的降噪、回音消除與自動增益，保留原始音訊；
/// Web Speech API 本身拿不到音訊，所以需要另開一條麥克風串流。
abstract class LectureAudioRecorder {
  factory LectureAudioRecorder() => platform.createLectureAudioRecorder();

  /// 目前平台是否支援錄音存檔
  bool get isSupported;

  bool get isRecording;

  /// 最近一次失敗的原因（給使用者看）
  String? get lastError;

  /// 開始錄音，失敗（無權限、無麥克風）回傳 false
  Future<bool> start();

  /// 停止並取得音檔；沒有錄到內容回傳 null
  Future<LectureAudioClip?> stop();

  void dispose();
}
