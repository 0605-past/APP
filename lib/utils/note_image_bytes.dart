import 'dart:convert';
import 'dart:typed_data';

import '../models/note_block.dart';
import '../services/cloud_data_service.dart';

/// 解析筆記圖片：優先本機 base64，其次 Storage
Future<Uint8List?> resolveNoteImageBytes(NoteBlock block) async {
  if (block.type != NoteBlockType.image) return null;
  if (block.content.trim().isNotEmpty) {
    try {
      return Uint8List.fromList(base64Decode(block.content));
    } catch (_) {/* fall through */}
  }
  final path = block.storageUrl;
  if (path == null || path.isEmpty) return null;
  return CloudDataService.instance.downloadImageBytes(path);
}

Future<Uint8List?> resolveRawImageBytes({
  required String content,
  String? storageUrl,
}) async {
  if (content.trim().isNotEmpty) {
    try {
      return Uint8List.fromList(base64Decode(content));
    } catch (_) {/* fall through */}
  }
  if (storageUrl == null || storageUrl.isEmpty) return null;
  return CloudDataService.instance.downloadImageBytes(storageUrl);
}
