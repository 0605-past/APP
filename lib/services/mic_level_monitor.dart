import 'mic_level_monitor_stub.dart'
    if (dart.library.js_interop) 'mic_level_monitor_web.dart'
    as platform;

/// 即時麥克風音量（僅 Web 有作用）。用來分辨「沒人講話」和「Chrome 辨識卡住」。
abstract class MicLevelMonitor {
  factory MicLevelMonitor() => platform.createMicLevelMonitor();

  bool get isSupported;

  Future<bool> start();

  /// 目前音量 RMS（0~1）；未啟動時為 0
  double get level;

  Future<void> stop();
}
