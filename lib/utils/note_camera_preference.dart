class NoteCameraDevice {
  final String id;
  final String label;

  const NoteCameraDevice({required this.id, required this.label});
}

/// 有 USB 或外接鏡頭時優先使用，方便拍投影片或白板。
String? preferredNoteCameraId(List<NoteCameraDevice> devices) {
  if (devices.isEmpty) return null;
  for (final device in devices) {
    final label = device.label.toLowerCase();
    if (label.contains('usb') ||
        label.contains('webcam') ||
        label.contains('uvc')) {
      return device.id;
    }
  }
  return devices.first.id;
}
