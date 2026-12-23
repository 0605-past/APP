import 'mic_level_monitor.dart';

MicLevelMonitor createMicLevelMonitor() => _StubMicLevelMonitor();

class _StubMicLevelMonitor implements MicLevelMonitor {
  @override
  bool get isSupported => false;

  @override
  Future<bool> start() async => false;

  @override
  double get level => 0;

  @override
  Future<void> stop() async {}
}
