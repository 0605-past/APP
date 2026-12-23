import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'mic_level_monitor.dart';

@JS('IAMic.start')
external JSPromise<JSBoolean> _jsStart();

@JS('IAMic.level')
external JSNumber _jsLevel();

@JS('IAMic.stop')
external JSPromise<JSAny?> _jsStop();

MicLevelMonitor createMicLevelMonitor() => _WebMicLevelMonitor();

class _WebMicLevelMonitor implements MicLevelMonitor {
  bool _running = false;

  @override
  bool get isSupported => globalContext.has('IAMic');

  @override
  Future<bool> start() async {
    if (!isSupported) return false;
    try {
      _running = (await _jsStart().toDart).toDart;
      return _running;
    } catch (_) {
      return false;
    }
  }

  @override
  double get level {
    if (!_running) return 0;
    try {
      return _jsLevel().toDartDouble;
    } catch (_) {
      return 0;
    }
  }

  @override
  Future<void> stop() async {
    if (!isSupported) return;
    _running = false;
    try {
      await _jsStop().toDart;
    } catch (_) {}
  }
}
