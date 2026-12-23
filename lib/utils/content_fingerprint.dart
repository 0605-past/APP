import 'dart:convert';

import '../models/chapter.dart';
import '../models/note_block.dart';

/// 穩定內容指紋：只看筆記內容，不含 lastUpdated。
String chapterFingerprint(Chapter chapter) {
  final payload = <String, dynamic>{
    'segments': [
      for (final segment in chapter.segments) segment.content,
    ],
    'blocks': [
      for (final block in chapter.blocks)
        {
          'id': block.id,
          'type': block.type.name,
          'name': block.name,
          'content': block.type == NoteBlockType.image
              ? (block.storageUrl ?? '')
              : block.content,
          'extracted': block.extractedText,
          'anchor': block.insertAfterSegmentCount,
          'order': block.order,
        },
    ],
    'generated': chapter.generatedOutput,
    'generated_tool': chapter.generatedOutputTool,
  };
  return fnv1a64(jsonEncode(payload));
}

/// FNV-1a 64-bit。用 BigInt，避免 Flutter Web 無法精確表示 64 位整數字面值。
String fnv1a64(String input) {
  final prime = BigInt.parse('100000001b3', radix: 16);
  final mask = BigInt.parse('ffffffffffffffff', radix: 16);
  var hash = BigInt.parse('cbf29ce484222325', radix: 16);
  for (final unit in utf8.encode(input)) {
    hash ^= BigInt.from(unit);
    hash = (hash * prime) & mask;
  }
  return hash.toRadixString(16).padLeft(16, '0');
}
