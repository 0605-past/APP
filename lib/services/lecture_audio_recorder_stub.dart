import 'lecture_audio_recorder.dart';

LectureAudioRecorder createLectureAudioRecorder() => _UnsupportedRecorder();

class _UnsupportedRecorder implements LectureAudioRecorder {
  @override
  bool get isSupported => false;

  @override
  bool get isRecording => false;

  @override
  String? get lastError => '此平台不支援錄音存檔';

  @override
  Future<bool> start() async => false;

  @override
  Future<LectureAudioClip?> stop() async => null;

  @override
  void dispose() {}
}
