import 'note_camera_session.dart';

NoteCameraSession createNoteCameraSessionImpl() => _UnsupportedCameraSession();

class _UnsupportedCameraSession implements NoteCameraSession {
  @override
  bool get isSupported => false;

  @override
  String? get viewType => null;

  @override
  String? get activeDeviceId => null;

  @override
  List<NoteCameraDevice> get devices => const [];

  @override
  Future<void> open({String? deviceId}) async {
    throw UnsupportedError('這個平台請使用系統相機');
  }

  @override
  Future<CapturedNotePhoto> capture() async {
    throw UnsupportedError('這個平台請使用系統相機');
  }

  @override
  Future<void> close() async {}
}
