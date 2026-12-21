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

/// 送給 ai-fix 工作流的自動排版指令
String autoFormatInstruction({
  String? courseName,
  List<String> terminology = const [],
  bool preserveMarkdown = false,
}) {
  final courseHint = courseName?.trim().isNotEmpty == true
      ? '本課程為「$courseName」，請特別留意該領域的中英文專有名詞。'
      : '請依上下文推斷並修正專有名詞（含中英文術語）。';

  final termsHint = terminology.isNotEmpty
      ? '\n優先使用以下專有名詞：${terminology.join('、')}。'
      : '';

  if (preserveMarkdown) {
    return '''
請整理以下筆記，修正錯字、標點與分段。$courseHint$termsHint

要求：
1. **必須完整保留**既有 Markdown 語法（# 標題、**粗體**、*斜體*、\`行內程式碼\`、\`\`\`程式碼區塊\`、清單 - 與 1. 等），不要改成純文字
2. 只修正文字內容的錯字與標點，不要新增、刪除或改寫 Markdown 標記本身
3. 不要移除 HTML 或自訂標記（如 <size=128> 等），除非明顯是錯字
4. 繁體中文；英文術語可寫在全形括號內
5. 不要摘要、不要開場白、不要行號 [n]
6. 只輸出修正後全文
'''.trim();
  }

  return '''
請將以下課堂逐字稿整理成可閱讀的純文字筆記。$courseHint$termsHint

要求：
1. 修正語音辨識錯字、同音錯字與明顯口語贅詞
2. 修正專有名詞；英文術語寫在中文後的全形括號內，例如：互斥（Mutual Exclusion）
3. 補上正確的中文標點（。，、：；？！），不要用半形冒號混用
4. 依語意分段；若有多個要點，用「1. 2. 3.」編號，且**每一點單獨一段**
5. 禁止使用 Markdown：不要 *、**、#、-、> 等符號
6. 不要新增原文沒有的內容；不要摘要、評論或開場白
7. 只輸出修正後全文；不要行號 [n]、不要標題、不要說明
'''.trim();
}

String formatTranscriptLocally(List<SpeechSegment> segments) {
  if (segments.isEmpty) return '';

  final merged = <String>[];
  for (final segment in segments) {
    final text = segment.content.trim();
    if (text.isEmpty) continue;
    if (merged.isNotEmpty && isLikelySttRevision(merged.last, text)) {
      merged[merged.length - 1] =
          pickPreferredSttHypothesis(merged.last, text);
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
    body = body.replaceAll(
      RegExp('(?<![。！？\\n])($word)'),
      '。\n\n$word',
    );
  }

  body = body.replaceAll(
    RegExp(r'(了|吧|呢|嗎|喔|啊|嘛)(?=[這那其我你他大今])'),
    r'$1。',
  );
  body = body.replaceAll(
    RegExp(r'(到|好|了)(?=(首先|其次|接下來|然後|所以|因此))'),
    r'$1。',
  );

  final paragraphs = body
      .split(RegExp(r'\n\n+'))
      .map(_normalizeParagraph)
      .where((p) => p.isNotEmpty)
      .toList();

  if (paragraphs.isEmpty) return body.trim();
  return paragraphs.join('\n\n');
}

/// 清理 AI 排版殘留的 Markdown，並整理編號段落
String polishFormattedTranscript(
  String raw, {
  bool preserveMarkdown = false,
}) {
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
  if (RegExp(r'^\d+[\.、]').hasMatch(p) &&
      !RegExp(r'[。！？]$').hasMatch(p)) {
    p = '$p。';
  } else if (!RegExp(r'[。！？：]$').hasMatch(p) && p.length > 20) {
    p = '$p。';
  }

  return p;
}

String _normalizeParagraph(String raw) {
  var p = raw.trim();
  if (p.isEmpty) return '';
  p = p.replaceAll(RegExp(r'。+'), '。');
  if (!RegExp(r'[。！？]$').hasMatch(p)) {
    p = '$p。';
  }
  return p;
}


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

/// 將排版結果寫回 segments，並依字元位置重算圖片錨點
({
  List<SpeechSegment> segments,
  List<NoteBlock> blocks,
}) applyFormattedTranscript({
  required List<SpeechSegment> oldSegments,
  required List<NoteBlock> blocks,
  required String formattedText,
}) {
  final polished = polishFormattedTranscript(formattedText);
  final paragraphTexts = polished
      .split(RegExp(r'\n\n+'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();

  if (paragraphTexts.isEmpty) {
    return (segments: oldSegments, blocks: blocks);
  }

  final now = DateTime.now();
  final newSegments = paragraphTexts
      .asMap()
      .entries
      .map(
        (entry) => SpeechSegment(
          id: '${now.microsecondsSinceEpoch}_${entry.key}',
          content: entry.value,
          status: 'formatted',
          createdAt: now,
          sessionId: _inheritFormattedEvent(paragraphTexts, oldSegments, entry.key)
              ? oldSegments[entry.key].sessionId
              : null,
          source: _inheritFormattedEvent(paragraphTexts, oldSegments, entry.key)
              ? oldSegments[entry.key].source
              : null,
          eventId: _inheritFormattedEvent(paragraphTexts, oldSegments, entry.key)
              ? oldSegments[entry.key].eventId
              : null,
          eventRevision: _inheritFormattedEvent(paragraphTexts, oldSegments, entry.key)
              ? oldSegments[entry.key].eventRevision
              : null,
          audioStart: _inheritFormattedEvent(paragraphTexts, oldSegments, entry.key)
              ? oldSegments[entry.key].audioStart
              : null,
          audioEnd: _inheritFormattedEvent(paragraphTexts, oldSegments, entry.key)
              ? oldSegments[entry.key].audioEnd
              : null,
          userEdited: _inheritFormattedEvent(paragraphTexts, oldSegments, entry.key)
              ? oldSegments[entry.key].userEdited
              : false,
        ),
      )
      .toList();

  if (oldSegments.isEmpty || blocks.every((b) => b.insertAfterSegmentCount < 0)) {
    return (segments: newSegments, blocks: blocks);
  }

  final joinedOld =
      oldSegments.map((s) => s.content.trim()).join();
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

  final ratio = joinedOld.isEmpty
      ? 1.0
      : joinedNew.length / joinedOld.length;

  final remappedBlocks = blocks.map((block) {
    if (block.insertAfterSegmentCount < 0) return block;
    final oldChar = charAtOldAnchor(block.insertAfterSegmentCount);
    final scaled = (oldChar * ratio).round().clamp(0, joinedNew.length);
    return block.copyWith(insertAfterSegmentCount: anchorForChar(scaled));
  }).toList();

  return (segments: newSegments, blocks: remappedBlocks);
}
