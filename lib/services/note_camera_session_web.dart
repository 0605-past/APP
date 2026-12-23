// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:html' as html;
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'note_camera_session.dart';

NoteCameraSession createNoteCameraSessionImpl() => _WebNoteCameraSession();

class _WebNoteCameraSession implements NoteCameraSession {
  html.VideoElement? _video;
  html.MediaStream? _stream;
  String? _viewType;
  String? _activeDeviceId;
  List<NoteCameraDevice> _devices = const [];
  bool _registered = false;

  @override
  bool get isSupported => html.window.navigator.mediaDevices != null;

  @override
  String? get viewType => _viewType;

  @override
  String? get activeDeviceId => _activeDeviceId;

  @override
  List<NoteCameraDevice> get devices => _devices;

  @override
  Future<void> open({String? deviceId}) async {
    final mediaDevices = html.window.navigator.mediaDevices;
    if (mediaDevices == null) {
      throw StateError('這個瀏覽器無法使用相機');
    }

    await close();
    _ensureVideo();

    // 先開預設鏡頭取得權限，之後才能讀到裝置名稱並改選 USB 攝像頭。
    var stream = await _openStream(mediaDevices, deviceId);
    _stream = stream;
    _video!.srcObject = stream;
    await _video!.play();
    await _waitForFrame();

    _devices = await _listDevices();
    final preferredId = deviceId ?? preferredNoteCameraId(_devices);
    final currentId = _deviceIdForStream(stream);
    final preferredIsExternal = deviceId == null &&
        _devices.any((device) => device.id == preferredId && _looksExternal(device.label));
    if (preferredId != null &&
        preferredId.isNotEmpty &&
        preferredId != currentId &&
        (deviceId != null || preferredIsExternal)) {
      await close();
      _ensureVideo();
      stream = await _openStream(mediaDevices, preferredId);
      _stream = stream;
      _video!.srcObject = stream;
      await _video!.play();
      await _waitForFrame();
      _devices = await _listDevices();
    }
    _activeDeviceId = _deviceIdForStream(stream) ?? preferredId;
  }

  bool _looksExternal(String label) {
    final text = label.toLowerCase();
    return text.contains('usb') || text.contains('webcam') || text.contains('uvc');
  }

  String? _deviceIdForStream(html.MediaStream stream) {
    if (stream.getVideoTracks().isEmpty) return null;
    final label = stream.getVideoTracks().first.label?.trim() ?? '';
    if (label.isEmpty) return null;
    for (final device in _devices) {
      if (device.label == label) return device.id;
    }
    return null;
  }

  @override
  Future<CapturedNotePhoto> capture() async {
    final video = _video;
    if (video == null || video.videoWidth == 0 || video.videoHeight == 0) {
      throw StateError('相機畫面還沒準備好');
    }

    final canvas = html.CanvasElement(
      width: video.videoWidth,
      height: video.videoHeight,
    );
    canvas.context2D.drawImage(video, 0, 0);
    final blob = await canvas.toBlob('image/jpeg', 0.92);
    final bytes = await _readBlob(blob);
    if (bytes.isEmpty) {
      throw StateError('拍攝結果是空的');
    }

    final now = DateTime.now();
    final stamp =
        '${now.year}${_two(now.month)}${_two(now.day)}_${_two(now.hour)}${_two(now.minute)}${_two(now.second)}';
    return CapturedNotePhoto(bytes: bytes, name: '拍攝_$stamp.jpg');
  }

  @override
  Future<void> close() async {
    final stream = _stream;
    _stream = null;
    if (stream != null) {
      for (final track in stream.getTracks()) {
        track.stop();
      }
    }
    _video?.srcObject = null;
  }

  void _ensureVideo() {
    if (_video != null) return;
    final video = html.VideoElement()
      ..autoplay = true
      ..muted = true
      ..controls = false
      ..setAttribute('playsinline', 'true')
      ..style.border = 'none'
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'contain'
      ..style.backgroundColor = '#131314';
    _video = video;
    _viewType = 'note-camera-${identityHashCode(this)}';
    if (!_registered) {
      ui_web.platformViewRegistry.registerViewFactory(
        _viewType!,
        (int viewId) => video,
      );
      _registered = true;
    }
  }

  Future<html.MediaStream> _openStream(
    html.MediaDevices mediaDevices,
    String? deviceId,
  ) async {
    final video = <String, Object>{
      'width': {'ideal': 1920},
      'height': {'ideal': 1080},
    };
    if (deviceId != null && deviceId.isNotEmpty) {
      video['deviceId'] = {'exact': deviceId};
    }
    try {
      return await mediaDevices.getUserMedia({'audio': false, 'video': video});
    } catch (_) {
      if (deviceId == null) rethrow;
      return mediaDevices.getUserMedia({
        'audio': false,
        'video': {
          'width': {'ideal': 1920},
          'height': {'ideal': 1080},
        },
      });
    }
  }

  Future<List<NoteCameraDevice>> _listDevices() async {
    final mediaDevices = html.window.navigator.mediaDevices;
    if (mediaDevices == null) return const [];
    final infos = await mediaDevices.enumerateDevices();
    final cameras = <NoteCameraDevice>[];
    var index = 1;
    for (final info in infos) {
      if (info.kind != 'videoinput') continue;
      final id = info.deviceId ?? '';
      if (id.isEmpty) continue;
      final label = (info.label ?? '').trim();
      cameras.add(
        NoteCameraDevice(
          id: id,
          label: label.isEmpty ? '相機 $index' : label,
        ),
      );
      index += 1;
    }
    return cameras;
  }

  Future<void> _waitForFrame() async {
    final video = _video;
    if (video == null) return;
    for (var i = 0; i < 40; i++) {
      if (video.videoWidth > 0 && video.videoHeight > 0) return;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  Future<Uint8List> _readBlob(html.Blob blob) async {
    final reader = html.FileReader();
    reader.readAsArrayBuffer(blob);
    await reader.onLoad.first;
    final result = reader.result;
    if (result is Uint8List) return result;
    if (result is ByteBuffer) return result.asUint8List();
    throw StateError('無法讀取拍攝結果');
  }

  String _two(int value) => value.toString().padLeft(2, '0');
}
