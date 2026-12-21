import 'package:flutter/material.dart';

import '../services/note_camera_session.dart';
import '../services/note_image_picker_service.dart';
import '../theme/app_theme.dart';

Future<PickedNoteImage?> showNoteCameraCaptureDialog(BuildContext context) {
  return showDialog<PickedNoteImage>(
    context: context,
    barrierDismissible: false,
    builder: (context) => const NoteCameraCaptureDialog(),
  );
}

class NoteCameraCaptureDialog extends StatefulWidget {
  const NoteCameraCaptureDialog({super.key});

  @override
  State<NoteCameraCaptureDialog> createState() => _NoteCameraCaptureDialogState();
}

class _NoteCameraCaptureDialogState extends State<NoteCameraCaptureDialog> {
  final NoteCameraSession _session = createNoteCameraSession();
  bool _opening = true;
  bool _capturing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _session.close();
    super.dispose();
  }

  Future<void> _open({String? deviceId}) async {
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      await _session.open(deviceId: deviceId);
      if (!mounted) return;
      setState(() => _opening = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _opening = false;
        _error = _cameraErrorMessage(error);
      });
    }
  }

  Future<void> _capture() async {
    if (_capturing || _opening || _error != null) return;
    setState(() => _capturing = true);
    try {
      final photo = await _session.capture();
      await _session.close();
      if (!mounted) return;
      Navigator.pop(
        context,
        PickedNoteImage(bytes: photo.bytes, name: photo.name),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _error = _cameraErrorMessage(error);
      });
    }
  }

  Future<void> _cancel() async {
    await _session.close();
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final viewType = _session.viewType;
    return AlertDialog(
      backgroundColor: AppColors.surfaceElevated,
      title: const Text('拍攝投影片或白板'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '把 USB 攝像頭對準投影片或白板，確認畫面清楚後再拍攝。',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 12),
              if (_session.devices.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DropdownButtonFormField<String>(
                    initialValue: _session.activeDeviceId,
                    decoration: const InputDecoration(
                      labelText: '相機',
                      isDense: true,
                    ),
                    items: [
                      for (final device in _session.devices)
                        DropdownMenuItem(
                          value: device.id,
                          child: Text(device.label, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: _opening || _capturing
                        ? null
                        : (value) {
                            if (value != null && value != _session.activeDeviceId) {
                              _open(deviceId: value);
                            }
                          },
                  ),
                ),
              AspectRatio(
                aspectRatio: 16 / 9,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: _preview(viewType),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _capturing ? null : _cancel,
          child: const Text('取消'),
        ),
        FilledButton.icon(
          onPressed: _opening || _capturing || _error != null ? null : _capture,
          icon: const Icon(Icons.photo_camera_outlined, size: 18),
          label: Text(_capturing ? '拍攝中…' : '拍攝'),
        ),
      ],
    );
  }

  Widget _preview(String? viewType) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.recording),
          ),
        ),
      );
    }
    if (_opening || viewType == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return HtmlElementView(viewType: viewType);
  }
}

String _cameraErrorMessage(Object error) {
  final text = error.toString();
  if (text.contains('NotAllowedError') || text.contains('Permission')) {
    return '沒有相機權限。請在瀏覽器允許使用相機後再試一次。';
  }
  if (text.contains('NotFoundError') || text.contains('DevicesNotFound')) {
    return '找不到相機。請確認 USB 攝像頭已接上。';
  }
  if (text.contains('NotReadableError') || text.contains('TrackStartError')) {
    return '相機正被其他程式使用，請關閉後再試一次。';
  }
  return '無法開啟相機：$text';
}
