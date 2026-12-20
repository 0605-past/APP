import 'pcm_streamer.dart';

PcmStreamer createPcmStreamer() => _UnsupportedPcmStreamer();

class _UnsupportedPcmStreamer implements PcmStreamer {
  @override
  bool get isSupported => false;

  @override
  Future<PcmStartResult> start(String baseUrl, String sessionId) async =>
      const PcmStartResult(ok: false, error: '此平台不支援老師聲紋過濾');

  @override
  Future<void> stop() async {}
}
