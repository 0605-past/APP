import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'pcm_streamer.dart';

@JS('IAPcm.start')
external JSPromise<JSString> _jsStart(String baseUrl, String sessionId);

@JS('IAPcm.stop')
external JSPromise<JSString> _jsStop();

PcmStreamer createPcmStreamer() => _WebPcmStreamer();

class _WebPcmStreamer implements PcmStreamer {
  @override
  bool get isSupported => globalContext.has('IAPcm');

  @override
  Future<PcmStartResult> start(String baseUrl, String sessionId) async {
    if (!isSupported) {
      return const PcmStartResult(
        ok: false,
        error: '找不到 ia_pcm_streamer.js，請重新整理頁面',
      );
    }
    try {
      final raw = (await _jsStart(baseUrl, sessionId).toDart).toDart;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return PcmStartResult(
        ok: json['ok'] == true,
        error: json['error'] as String?,
        firstSampleEpochMs: (json['firstSampleEpochMs'] as num?)?.toDouble(),
      );
    } catch (e) {
      return PcmStartResult(ok: false, error: '$e');
    }
  }

  @override
  Future<void> stop() async {
    if (!isSupported) return;
    try {
      await _jsStop().toDart;
    } catch (_) {}
  }
}
