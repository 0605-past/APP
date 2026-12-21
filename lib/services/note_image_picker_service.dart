import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

class PickedNoteImage {
  final Uint8List bytes;
  final String name;

  PickedNoteImage({required this.bytes, required this.name});
}

/// 依平台選擇圖片：Web/桌面用 file_picker，行動裝置用 image_picker
class NoteImagePickerService {
  static Future<PickedNoteImage?> pickFromGallery() async {
    if (kIsWeb ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux) {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return null;

      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) return null;

      return PickedNoteImage(
        bytes: bytes,
        name: file.name.isNotEmpty ? file.name : 'image',
      );
    }

    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 2400,
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    return PickedNoteImage(bytes: bytes, name: picked.name);
  }

  static Future<PickedNoteImage?> pickFromCamera() async {
    if (kIsWeb) {
      throw UnsupportedError('網頁版請用拍攝視窗開啟鏡頭');
    }

    final picked = await ImagePicker().pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
      maxWidth: 2400,
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    return PickedNoteImage(bytes: bytes, name: picked.name);
  }
}
