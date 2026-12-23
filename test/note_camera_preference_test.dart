import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/utils/note_camera_preference.dart';

void main() {
  test('有 USB 鏡頭時優先選它', () {
    final id = preferredNoteCameraId(const [
      NoteCameraDevice(id: 'front', label: 'Integrated Camera'),
      NoteCameraDevice(id: 'usb', label: 'USB Camera'),
    ]);
    expect(id, 'usb');
  });

  test('沒有外接鏡頭時用第一台', () {
    final id = preferredNoteCameraId(const [
      NoteCameraDevice(id: 'front', label: 'Integrated Camera'),
    ]);
    expect(id, 'front');
  });

  test('沒有相機時回傳空值', () {
    expect(preferredNoteCameraId(const []), isNull);
  });
}
