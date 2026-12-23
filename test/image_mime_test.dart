import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/utils/image_mime.dart';

void main() {
  test('PNG 檔頭辨識為 image/png', () {
    final png = base64Encode([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0,
    ]);
    expect(detectImageMime(png, name: 'slide.jpg'), 'image/png');
  });

  test('JPEG 檔頭辨識為 image/jpeg', () {
    final jpeg = base64Encode([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0, 0, 0, 0, 0]);
    expect(detectImageMime(jpeg, name: 'slide.png'), 'image/jpeg');
  });

  test('檔頭不明時才看副檔名', () {
    final unknown = base64Encode(List<int>.filled(12, 1));
    expect(detectImageMime(unknown, name: 'board.webp'), 'image/webp');
  });
}
