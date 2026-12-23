import '../models/note_block.dart';
import '../models/speech_segment.dart';
import 'text_dedupe.dart';
import 'markdown_heuristics.dart';

/// 本機排版：標點、分段、合併重複片段
String buildNumberedTranscript(List<SpeechSegment> segments) {
  return segments
      .asMap()
      .entries
      .where((entry) => entry.value.content.trim().isNotEmpty)
      .map((entry) => '[${entry.key + 1}] ${entry.value.content.trim()}')
      .join('\n');
}

final _imageMarkerPattern = RegExp(r'\[\[\s*IMG_(\d+)\s*\]\]');

String _imageMarker(int index) => '[[IMG_$index]]';

String stripImageMarkers(String text) => text
    .replaceAll(_imageMarkerPattern, '')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

/// 夾在段落之間的圖片／連結錨點（不含最前與最後，那兩處排版後位置不變）
List<int> interiorBlockAnchors(
  List<SpeechSegment> segments,
  List<NoteBlock> blocks,
) {
  final n = segments.length;
  return {
    for (final b in blocks)
      if (b.insertAfterSegmentCount > 0 && b.insertAfterSegmentCount < n)
        b.insertAfterSegmentCount,
  }.toList()..sort();
}

/// 依圖片位置切開段落，每一區各自排版
List<List<SpeechSegment>> splitSegmentsAtAnchors(
  List<SpeechSegment> segments,
  List<int> anchors,
) {
  final runs = <List<SpeechSegment>>[];
  var start = 0;
  for (final anchor in [...anchors, segments.length]) {
    runs.add(segments.sublist(start, anchor));
    start = anchor;
  }
  return runs;
}

/// 送去排版的原文；圖片位置以 [[IMG_n]] 標記，排版後據此放回圖片
String buildFormatSource(
  List<SpeechSegment> segments,
  List<NoteBlock> blocks, {
  bool preserveMarkdown = false,
}) {
  final anchors = interiorBlockAnchors(segments, blocks);
  final buffer = <String>[];
  var marker = 0;
  for (var i = 0; i < segments.length; i++) {
    final text = segments[i].content.trim();
    if (text.isNotEmpty) {
      buffer.add(preserveMarkdown ? text : '[${i + 1}] $text');
    }
    if (marker < anchors.length && anchors[marker] == i + 1) {
      buffer.add(_imageMarker(++marker));
    }
  }
  return buffer.join(preserveMarkdown ? '\n\n' : '\n');
}

/// 本機排版備援：每個圖片之間的區塊各自排版，再以標記串回
String formatTranscriptLocallyWithMarkers(
  List<SpeechSegment> segments,
  List<NoteBlock> blocks,
) {
  final runs = splitSegmentsAtAnchors(
    segments,
    interiorBlockAnchors(segments, blocks),
  );
  final parts = <String>[];
  for (var i = 0; i < runs.length; i++) {
    if (i > 0) parts.add(_imageMarker(i));
    final formatted = formatTranscriptLocally(runs[i]);
    if (formatted.isNotEmpty) parts.add(formatted);
  }
  return parts.join('\n\n');
}

/// 送給 ai-fix 工作流的自動排版指令
String autoFormatInstruction({
  String? courseName,
  List<String> terminology = const [],
  bool preserveMarkdown = false,
  bool hasImageMarkers = false,
}) {
  final courseHint = courseName?.trim().isNotEmpty == true
      ? '本課程為「$courseName」，請特別留意該領域的中英文專有名詞。'
      : '請依上下文推斷並修正專有名詞（含中英文術語）。';

  final termsHint = terminology.isNotEmpty
      ? '\n優先使用以下專有名詞：${terminology.join('、')}。'
      : '';

  final markerHint = hasImageMarkers
      ? '\n原文中的 [[IMG_1]]、[[IMG_2]] 等是圖片位置標記：必須原樣保留、各自獨立成一段，'
            '且維持在原本的前後文之間；不要把標記前後的內容搬到另一側。'
      : '';

  if (preserveMarkdown) {
    return '''
請整理以下筆記，修正錯字、標點與分段。$courseHint$termsHint$markerHint

要求：
1. **必須完整保留**既有 Markdown 語法（# 標題、**粗體**、*斜體*、\`行內程式碼\`、\`\`\`程式碼區塊\`、清單 - 與 1. 等），不要改成純文字
2. 只修正文字內容的錯字與標點，不要新增、刪除或改寫 Markdown 標記本身
3. 不要移除 HTML 或自訂標記（如 <size=128> 等），除非明顯是錯字
4. 繁體中文；英文術語可寫在全形括號內
5. 不要摘要、不要開場白、不要行號 [n]
6. 只輸出修正後全文
'''
        .trim();
  }

  return '''
請將以下課堂逐字稿整理成可閱讀的純文字筆記。$courseHint$termsHint$markerHint

要求：
1. 修正語音辨識錯字、同音錯字與明顯口語贅詞
2. 修正專有名詞；英文術語寫在中文後的全形括號內，例如：互斥（Mutual Exclusion）
3. 補上正確的中文標點（。，、：；？！），不要用半形冒號混用
4. 依語意分段；若有多個要點，用「1. 2. 3.」編號，且**每一點單獨一段**
5. 禁止使用 Markdown：不要 *、**、#、-、> 等符號
6. 不要新增原文沒有的內容；不要摘要、評論或開場白
7. 只輸出修正後全文；不要行號 [n]、不要標題、不要說明
'''
      .trim();
}

String formatTranscriptLocally(List<SpeechSegment> segments) {
  if (segments.isEmpty) return '';

  final merged = <String>[];
  for (final segment in segments) {
    final text = segment.content.trim();
    if (text.isEmpty) continue;
    if (merged.isNotEmpty && isLikelySttRevision(merged.last, text)) {
      merged[merged.length - 1] = pickPreferredSttHypothesis(merged.last, text);
      continue;
    }
    merged.add(text);
  }

  var body = merged.join('');
  body = body.replaceAll(RegExp(r'\s+'), '');

  const transitions = [
    '首先',
    '其次',
    '再來',
    '接下來',
    '然後',
    '因此',
    '所以',
    '最後',
    '總結',
    '另外',
    '此外',
    '第一',
    '第二',
    '第三',
  ];

  for (final word in transitions) {
    body = body.replaceAll(RegExp('(?<![。！？\\n])($word)'), '。\n\n$word');
  }

  body = body.replaceAll(RegExp(r'(了|吧|呢|嗎|喔|啊|嘛)(?=[這那其我你他大今])'), r'$1。');
  body = body.replaceAll(RegExp(r'(到|好|了)(?=(首先|其次|接下來|然後|所以|因此))'), r'$1。');

  final paragraphs = body
      .split(RegExp(r'\n\n+'))
      .map(_normalizeParagraph)
      .where((p) => p.isNotEmpty)
      .toList();

  if (paragraphs.isEmpty) return body.trim();
  return paragraphs.join('\n\n');
}

/// 清理 AI 排版殘留的 Markdown，並整理編號段落
String polishFormattedTranscript(String raw, {bool preserveMarkdown = false}) {
  var text = raw.trim();
  if (text.isEmpty) return text;

  text = text.replaceAll('\r\n', '\n');

  if (preserveMarkdown || looksLikeMarkdown(text)) {
    text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return text;
  }

  // 去掉 markdown 粗體、斜體
  text = text.replaceAllMapped(
    RegExp(r'\*\*([^*]*)\*\*'),
    (m) => m.group(1) ?? '',
  );
  text = text.replaceAllMapped(
    RegExp(r'(?<!\*)\*([^*]+)\*(?!\*)'),
    (m) => m.group(1) ?? '',
  );
  text = text.replaceAll('*', '');

  // 半形冒號、多餘空白
  text = text.replaceAll(':', '：');
  text = text.replaceAll(RegExp(r'[ \t]+'), ' ');
  text = text.replaceAll(RegExp(r' *\n *'), '\n');

  // 「如下：1.」→ 引言與第一點分段
  text = text.replaceAllMapped(
    RegExp(r'([：:])\s*(\d+[\.、])'),
    (m) => '${m.group(1)}\n\n${m.group(2)} ',
  );

  // 2. 3. 4. 前換段（緊接在前文或句號後）
  text = text.replaceAllMapped(
    RegExp(r'(?<=[。！？])\s*(\d+[\.、])'),
    (m) => '\n\n${m.group(1)} ',
  );
  text = text.replaceAllMapped(
    RegExp(r'(?<=\S)\s+(\d+[\.、]\s)'),
    (m) => '\n\n${m.group(1)}',
  );

  text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');

  final paragraphs = text
      .split(RegExp(r'\n\n+'))
      .map(_polishParagraph)
      .where((p) => p.isNotEmpty)
      .toList();

  if (paragraphs.isEmpty) return _polishParagraph(text);
  return paragraphs.join('\n\n');
}

String _polishParagraph(String raw) {
  var p = raw.trim();
  if (p.isEmpty) return '';

  p = p.replaceAll(RegExp(r'[ \t]+'), '');
  p = p.replaceAll(RegExp(r'。{2,}'), '。');
  p = p.replaceAll(RegExp(r'：+'), '：');

  // 編號段落結尾補句號
  if (RegExp(r'^\d+[\.、]').hasMatch(p) && !RegExp(r'[。！？]$').hasMatch(p)) {
    p = '$p。';
  } else if (!RegExp(r'[。！？：]$').hasMatch(p) && p.length > 20) {
    p = '$p。';
  }

  return p;
}

/// 段數相同仍不代表語音事件相同。只有該段文字在排版後仍對得上，才沿用原事件。
bool _inheritFormattedEvent(
  List<String> paragraphs,
  List<SpeechSegment> oldSegments,
  int index,
) {
  if (paragraphs.length != oldSegments.length) return false;
  if (index < 0 || index >= oldSegments.length) return false;
  return _formattedEventKey(paragraphs[index]) ==
      _formattedEventKey(oldSegments[index].content);
}

String _formattedEventKey(String text) =>
    text.trim().replaceAll(RegExp(r'[。！？.!?]+$'), '');

String _normalizeParagraph(String raw) {
  var p = raw.trim();
  if (p.isEmpty) return '';
  p = p.replaceAll(RegExp(r'。+'), '。');
  if (!RegExp(r'[。！？]$').hasMatch(p)) {
    p = '$p。';
  }
  return p;
}

/// 將排版結果寫回 segments，並依字元位置重算圖片錨點
({List<SpeechSegment> segments, List<NoteBlock> blocks})
applyFormattedTranscript({
  required List<SpeechSegment> oldSegments,
  required List<NoteBlock> blocks,
  required String formattedText,
}) {
  final now = DateTime.now();
  List<SpeechSegment> toSegments(
    List<String> paragraphs,
    List<DateTime> times,
  ) => [
    for (var i = 0; i < paragraphs.length; i++)
      SpeechSegment(
        id: '${now.microsecondsSinceEpoch}_$i',
        content: paragraphs[i],
        status: 'formatted',
        createdAt: times[i],
        sessionId: _inheritFormattedEvent(paragraphs, oldSegments, i)
            ? oldSegments[i].sessionId
            : null,
        source: _inheritFormattedEvent(paragraphs, oldSegments, i)
            ? oldSegments[i].source
            : null,
        eventId: _inheritFormattedEvent(paragraphs, oldSegments, i)
            ? oldSegments[i].eventId
            : null,
        eventRevision: _inheritFormattedEvent(paragraphs, oldSegments, i)
            ? oldSegments[i].eventRevision
            : null,
        audioStart: _inheritFormattedEvent(paragraphs, oldSegments, i)
            ? oldSegments[i].audioStart
            : null,
        audioEnd: _inheritFormattedEvent(paragraphs, oldSegments, i)
            ? oldSegments[i].audioEnd
            : null,
        userEdited: _inheritFormattedEvent(paragraphs, oldSegments, i)
            ? oldSegments[i].userEdited
            : false,
      ),
  ];

  final byMarkers = _applyByImageMarkers(
    oldSegments: oldSegments,
    blocks: blocks,
    formattedText: formattedText,
  );
  if (byMarkers != null) {
    return (
      segments: toSegments(byMarkers.paragraphs, byMarkers.times),
      blocks: byMarkers.blocks,
    );
  }

  final byContext = _applyByAnchorContext(
    oldSegments: oldSegments,
    blocks: blocks,
    formattedText: formattedText,
  );
  if (byContext != null) {
    return (
      segments: toSegments(byContext.paragraphs, byContext.times),
      blocks: byContext.blocks,
    );
  }

  final polished = polishFormattedTranscript(stripImageMarkers(formattedText));
  final paragraphTexts = _paragraphs(polished);

  if (paragraphTexts.isEmpty) {
    return (segments: oldSegments, blocks: blocks);
  }

  final newSegments = toSegments(
    paragraphTexts,
    inheritSegmentTimes(oldSegments, paragraphTexts, fallback: now),
  );

  if (oldSegments.isEmpty ||
      blocks.every((b) => b.insertAfterSegmentCount < 0)) {
    return (segments: newSegments, blocks: blocks);
  }

  final joinedOld = oldSegments.map((s) => s.content.trim()).join();
  final joinedNew = paragraphTexts.join();

  final oldEnds = <int>[];
  var cumulative = 0;
  for (final segment in oldSegments) {
    cumulative += segment.content.trim().length;
    oldEnds.add(cumulative);
  }

  final newEnds = <int>[];
  cumulative = 0;
  for (final paragraph in paragraphTexts) {
    cumulative += paragraph.length;
    newEnds.add(cumulative);
  }

  int charAtOldAnchor(int anchor) {
    if (anchor <= 0) return 0;
    if (anchor >= oldEnds.length) return joinedOld.length;
    return oldEnds[anchor - 1];
  }

  int anchorForChar(int charPos) {
    for (var i = 0; i < newEnds.length; i++) {
      if (charPos <= newEnds[i]) return i + 1;
    }
    return newSegments.length;
  }

  final ratio = joinedOld.isEmpty ? 1.0 : joinedNew.length / joinedOld.length;

  final remappedBlocks = blocks.map((block) {
    if (block.insertAfterSegmentCount <= 0) return block;
    final oldChar = charAtOldAnchor(block.insertAfterSegmentCount);
    final scaled = (oldChar * ratio).round().clamp(0, joinedNew.length);
    return block.copyWith(insertAfterSegmentCount: anchorForChar(scaled));
  }).toList();

  return (segments: newSegments, blocks: remappedBlocks);
}

List<String> _paragraphs(String text) => text
    .split(RegExp(r'\n\n+'))
    .map((p) => p.trim())
    .where((p) => p.isNotEmpty)
    .toList();

/// 依 [[IMG_n]] 標記切回各區並放回圖片；標記缺漏、重複或順序錯亂時回傳 null
({List<String> paragraphs, List<DateTime> times, List<NoteBlock> blocks})?
_applyByImageMarkers({
  required List<SpeechSegment> oldSegments,
  required List<NoteBlock> blocks,
  required String formattedText,
}) {
  final anchors = interiorBlockAnchors(oldSegments, blocks);
  if (anchors.isEmpty) return null;

  final markers = _imageMarkerPattern.allMatches(formattedText).toList();
  final order = markers.map((m) => int.parse(m.group(1)!)).toList();
  if (order.length != anchors.length) return null;
  for (var i = 0; i < order.length; i++) {
    if (order[i] != i + 1) return null;
  }

  final chunks = <String>[];
  var start = 0;
  for (final m in markers) {
    chunks.add(formattedText.substring(start, m.start));
    start = m.end;
  }
  chunks.add(formattedText.substring(start));

  if (!_markersMatchAnchorContext(oldSegments, anchors, chunks)) {
    return null;
  }

  final runs = splitSegmentsAtAnchors(oldSegments, anchors);
  final fallback = DateTime.now();
  final paragraphs = <String>[];
  final times = <DateTime>[];
  final newAnchorByOld = <int, int>{};
  for (var i = 0; i < chunks.length; i++) {
    if (i > 0) newAnchorByOld[anchors[i - 1]] = paragraphs.length;
    final chunkParagraphs = _paragraphs(polishFormattedTranscript(chunks[i]));
    paragraphs.addAll(chunkParagraphs);
    times.addAll(
      inheritSegmentTimes(runs[i], chunkParagraphs, fallback: fallback),
    );
  }
  if (paragraphs.isEmpty) return null;

  final n = oldSegments.length;
  final remapped = blocks.map((b) {
    final anchor = b.insertAfterSegmentCount;
    if (anchor <= 0) return b;
    if (anchor >= n) {
      return b.copyWith(insertAfterSegmentCount: paragraphs.length);
    }
    return b.copyWith(insertAfterSegmentCount: newAnchorByOld[anchor]);
  }).toList();

  return (paragraphs: paragraphs, times: times, blocks: remapped);
}

String _compactAnchorText(String text) => text
    .replaceAll(_imageMarkerPattern, '')
    .replaceAll(RegExp(r'\s+'), '')
    .replaceAll(RegExp(r'[。！？.!?，,、；;：:]'), '');

String _anchorSnippet(String text, {required bool fromEnd, int maxLen = 12}) {
  final compact = _compactAnchorText(text);
  if (compact.length <= maxLen) return compact;
  return fromEnd
      ? compact.substring(compact.length - maxLen)
      : compact.substring(0, maxLen);
}

bool _chunkContainsSnippet(String chunk, String snippet) {
  if (snippet.length < 4) return true;
  return _compactAnchorText(chunk).contains(snippet);
}

/// 標記還在時，仍核對前後文。只有前後文明顯對調時才否定標記。
/// 模型改寫句子時，原文片段可能對不上，這時仍保留標記位置。
bool _markersMatchAnchorContext(
  List<SpeechSegment> oldSegments,
  List<int> anchors,
  List<String> chunks,
) {
  for (var i = 0; i < anchors.length; i++) {
    final anchor = anchors[i];
    if (anchor <= 0 || anchor >= oldSegments.length) continue;
    final before = _anchorSnippet(oldSegments[anchor - 1].content, fromEnd: true);
    final after = _anchorSnippet(oldSegments[anchor].content, fromEnd: false);
    if (before.length < 4 || after.length < 4) continue;
    final beforeOnCorrectSide = _chunkContainsSnippet(chunks[i], before);
    final afterOnCorrectSide = _chunkContainsSnippet(chunks[i + 1], after);
    final beforeOnWrongSide = _chunkContainsSnippet(chunks[i + 1], before);
    final afterOnWrongSide = _chunkContainsSnippet(chunks[i], after);
    if (!beforeOnCorrectSide &&
        !afterOnCorrectSide &&
        beforeOnWrongSide &&
        afterOnWrongSide) {
      return false;
    }
  }
  return true;
}

int? _uniqueParagraphIndex(List<String> paragraphs, String snippet) {
  if (snippet.length < 4) return null;
  final hits = <int>[];
  for (var i = 0; i < paragraphs.length; i++) {
    if (_compactAnchorText(paragraphs[i]).contains(snippet)) hits.add(i);
  }
  if (hits.length != 1) return null;
  return hits.single;
}

/// 標記缺失時，用錨點前後原文在新段落中的唯一命中重定位。
({List<String> paragraphs, List<DateTime> times, List<NoteBlock> blocks})?
_applyByAnchorContext({
  required List<SpeechSegment> oldSegments,
  required List<NoteBlock> blocks,
  required String formattedText,
}) {
  final anchors = interiorBlockAnchors(oldSegments, blocks);
  if (anchors.isEmpty) return null;

  final polished = polishFormattedTranscript(stripImageMarkers(formattedText));
  final paragraphs = _paragraphs(polished);
  if (paragraphs.isEmpty) return null;

  final newAnchorByOld = <int, int>{};
  for (final anchor in anchors) {
    if (anchor <= 0 || anchor >= oldSegments.length) return null;
    final before = _anchorSnippet(oldSegments[anchor - 1].content, fromEnd: true);
    final after = _anchorSnippet(oldSegments[anchor].content, fromEnd: false);
    final beforeIndex = _uniqueParagraphIndex(paragraphs, before);
    final afterIndex = _uniqueParagraphIndex(paragraphs, after);
    int? placed;
    if (beforeIndex != null) {
      placed = beforeIndex + 1;
    } else if (afterIndex != null) {
      placed = afterIndex;
    }
    if (placed == null) return null;
    newAnchorByOld[anchor] = placed.clamp(0, paragraphs.length);
  }

  final now = DateTime.now();
  final n = oldSegments.length;
  final remapped = blocks.map((b) {
    final anchor = b.insertAfterSegmentCount;
    if (anchor <= 0) return b;
    if (anchor >= n) {
      return b.copyWith(insertAfterSegmentCount: paragraphs.length);
    }
    final next = newAnchorByOld[anchor];
    if (next == null) return b;
    return b.copyWith(insertAfterSegmentCount: next);
  }).toList();

  return (
    paragraphs: paragraphs,
    times: inheritSegmentTimes(oldSegments, paragraphs, fallback: now),
    blocks: remapped,
  );
}

/// 排版後的新段落沿用原段落的時間：依字元比例找出段落開頭對應的原段落
List<DateTime> inheritSegmentTimes(
  List<SpeechSegment> oldSegments,
  List<String> paragraphs, {
  required DateTime fallback,
}) {
  if (oldSegments.isEmpty) return List.filled(paragraphs.length, fallback);

  final oldEnds = <int>[];
  var oldTotal = 0;
  for (final s in oldSegments) {
    oldTotal += s.content.trim().length;
    oldEnds.add(oldTotal);
  }
  final newTotal = paragraphs.fold<int>(0, (sum, p) => sum + p.length);

  final times = <DateTime>[];
  var newStart = 0;
  var oldIndex = 0;
  for (final p in paragraphs) {
    final oldChar = newTotal == 0 ? 0 : newStart * oldTotal / newTotal;
    while (oldIndex < oldEnds.length - 1 && oldChar >= oldEnds[oldIndex]) {
      oldIndex++;
    }
    times.add(oldSegments[oldIndex].createdAt);
    newStart += p.length;
  }
  return times;
}
