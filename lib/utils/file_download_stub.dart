/// 非 Web 平台：複製到剪貼簿作為 fallback
import 'package:flutter/services.dart';

Future<bool> downloadTextFile(String filename, String content) async {
  await Clipboard.setData(ClipboardData(text: content));
  return false;
}
