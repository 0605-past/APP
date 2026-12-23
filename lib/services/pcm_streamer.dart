import 'pcm_streamer_stub.dart'
    if (dart.library.js_interop) 'pcm_streamer_web.dart'
    as platform;

class PcmStartResult {
  final bool ok;
  final String? error;

  /// 第一個音訊取樣點的時間（Unix 毫秒），用來把逐字稿時間對到音訊時間軸
  final double? firstSampleEpochMs;

  const PcmStartResult({
    required this.ok,
    this.error,
    this.firstSampleEpochMs,
  });
}

/// 把麥克風音訊以 16 kHz PCM 串流到老師聲紋伺服器（僅 Web）
abstract class PcmStreamer {
  factory PcmStreamer() => platform.createPcmStreamer();

  bool get isSupported;

  Future<PcmStartResult> start(String baseUrl, String sessionId);

  /// 停止並等待最後一批音訊上傳完成
  Future<void> stop();
}
