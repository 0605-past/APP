import 'dart:async';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'lecture_audio_recorder.dart';

LectureAudioRecorder createLectureAudioRecorder() => _WebAudioRecorder();

class _WebAudioRecorder implements LectureAudioRecorder {
  static const _preferredTypes = [
    'audio/webm;codecs=opus',
    'audio/webm',
    'audio/ogg;codecs=opus',
    'audio/mp4',
  ];

  html.MediaStream? _stream;
  html.MediaRecorder? _recorder;
  final List<html.Blob> _chunks = [];
  DateTime? _startedAt;
  String _mimeType = 'audio/webm';

  @override
  bool get isSupported => html.window.navigator.mediaDevices != null;

  @override
  bool get isRecording => _recorder != null;

  Future<bool>? _starting;

  @override
  String? lastError;

  @override
  Future<bool> start() {
    if (isRecording) return Future.value(true);
    return _starting ??= _start().whenComplete(() => _starting = null);
  }

  Future<bool> _start() async {
    lastError = null;
    final devices = html.window.navigator.mediaDevices;
    if (devices == null) {
      lastError = '此瀏覽器不支援麥克風錄音';
      return false;
    }

    try {
      // 用瀏覽器預設處理（含 AGC）：同一支麥克風若有串流關掉 AGC，
      // Chrome 語音辨識的音量也會跟著變小，造成辨識斷斷續續。
      final stream = await devices.getUserMedia({'audio': true});
      _stream = stream;

      String? chosen;
      for (final type in _preferredTypes) {
        if (html.MediaRecorder.isTypeSupported(type)) {
          chosen = type;
          break;
        }
      }
      final recorder = chosen == null
          ? html.MediaRecorder(stream)
          : html.MediaRecorder(stream, {'mimeType': chosen});
      _mimeType = (chosen ?? recorder.mimeType ?? 'audio/webm')
          .split(';')
          .first;

      _chunks.clear();
      recorder.addEventListener('dataavailable', (event) {
        final data = (event as html.BlobEvent).data;
        if (data != null && data.size > 0) _chunks.add(data);
      });
      recorder.start(1000);
      _recorder = recorder;
      _startedAt = DateTime.now();
      return true;
    } catch (e) {
      debugPrint('課堂錄音啟動失敗: $e');
      lastError = '無法開啟麥克風：$e';
      _releaseStream();
      return false;
    }
  }

  @override
  Future<LectureAudioClip?> stop() async {
    // 麥克風授權視窗還沒按完就停止時，等啟動流程結束再收尾
    final pending = _starting;
    if (pending != null) await pending;
    final recorder = _recorder;
    final startedAt = _startedAt;
    if (recorder == null) {
      lastError ??= '錄音尚未啟動';
      return null;
    }

    final stopped = Completer<void>();
    recorder.addEventListener('stop', (_) {
      if (!stopped.isCompleted) stopped.complete();
    });
    try {
      if (recorder.state != 'inactive') recorder.stop();
      await stopped.future.timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('課堂錄音停止失敗: $e');
    }

    _recorder = null;
    _startedAt = null;
    _releaseStream();

    if (_chunks.isEmpty) {
      lastError ??= '瀏覽器沒有送出任何音訊資料';
      return null;
    }
    final blob = html.Blob(List<html.Blob>.of(_chunks), _mimeType);
    _chunks.clear();

    final reader = html.FileReader()..readAsArrayBuffer(blob);
    await reader.onLoadEnd.first;
    // dart:html 讀 ArrayBuffer 時會直接回傳 Uint8List，不是 ByteBuffer
    final result = reader.result;
    final Uint8List bytes;
    if (result is Uint8List) {
      bytes = result;
    } else if (result is ByteBuffer) {
      bytes = Uint8List.view(result);
    } else {
      lastError = '讀取錄音檔失敗（未預期的資料型別 ${result.runtimeType}）';
      return null;
    }
    if (bytes.isEmpty) {
      lastError = '錄到的音檔是空的';
      return null;
    }

    return LectureAudioClip(
      bytes: bytes,
      mimeType: _mimeType,
      extension: _extensionFor(_mimeType),
      durationMs: startedAt == null
          ? 0
          : DateTime.now().difference(startedAt).inMilliseconds,
    );
  }

  String _extensionFor(String mime) {
    if (mime.contains('ogg')) return 'ogg';
    if (mime.contains('mp4')) return 'm4a';
    return 'webm';
  }

  void _releaseStream() {
    final stream = _stream;
    if (stream != null) {
      for (final track in stream.getTracks()) {
        track.stop();
      }
    }
    _stream = null;
  }

  @override
  void dispose() {
    final recorder = _recorder;
    if (recorder != null && recorder.state != 'inactive') {
      recorder.stop();
    }
    _recorder = null;
    _chunks.clear();
    _releaseStream();
  }
}
