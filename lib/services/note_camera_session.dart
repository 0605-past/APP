import 'dart:typed_data';

import '../utils/note_camera_preference.dart';
import 'note_camera_session_stub.dart'
    if (dart.library.html) 'note_camera_session_web.dart';

export '../utils/note_camera_preference.dart';

class CapturedNotePhoto {
  final Uint8List bytes;
  final String name;

  const CapturedNotePhoto({required this.bytes, required this.name});
}

abstract class NoteCameraSession {
  bool get isSupported;
  String? get viewType;
  String? get activeDeviceId;
  List<NoteCameraDevice> get devices;

  Future<void> open({String? deviceId});
  Future<CapturedNotePhoto> capture();
  Future<void> close();
}

NoteCameraSession createNoteCameraSession() => createNoteCameraSessionImpl();
