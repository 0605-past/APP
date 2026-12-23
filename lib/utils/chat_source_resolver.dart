import '../models/chat_source.dart';
import '../models/note_anchor.dart';
import '../models/note_block.dart';
import '../models/speech_segment.dart';

enum SourceVerifyStatus { verified, relocated, unconfirmed, invalid }

class SourceVerifyResult {
  final SourceVerifyStatus status;
  final ChatSource? source;
  final NoteAnchorTarget? anchor;

  const SourceVerifyResult({
    required this.status,
    this.source,
    this.anchor,
  });

  bool get accepted =>
      status == SourceVerifyStatus.verified ||
      status == SourceVerifyStatus.relocated;
}

const _minSnippetLength = 6;

/// 只保留來源 ID 與逐字摘錄一致、或摘錄能在本次上下文唯一重定位的出處。
List<ChatSource> enrichChatSources(
  List<ChatSource> sources,
  List<SpeechSegment> segments,
  List<NoteBlock> blocks,
) {
  final kept = <ChatSource>[];
  for (final source in sources) {
    final result = verifyChatSource(source, segments, blocks);
    if (result.accepted && result.source != null) {
      kept.add(result.source!);
    }
  }
  return kept;
}

NoteAnchorTarget? resolveChatSource(
  ChatSource source,
  List<SpeechSegment> segments,
  List<NoteBlock> blocks,
) {
  final result = verifyChatSource(source, segments, blocks);
  return result.accepted ? result.anchor : null;
}

SourceVerifyResult verifyChatSource(
  ChatSource source,
  List<SpeechSegment> segments,
  List<NoteBlock> blocks,
) {
  final snippet = source.snippet?.trim() ?? '';
  if (snippet.isEmpty) {
    return const SourceVerifyResult(status: SourceVerifyStatus.unconfirmed);
  }

  final typeLower = source.type.toLowerCase();
  final wantsBlock = typeLower.contains('image') ||
      typeLower.contains('slide') ||
      typeLower.contains('block') ||
      typeLower.contains('link') ||
      ((source.blockId ?? '').isNotEmpty && (source.segmentId ?? '').isEmpty);

  if (wantsBlock) {
    return _verifyBlock(source, snippet, blocks);
  }
  return _verifySegment(source, snippet, segments);
}

SourceVerifyResult _verifySegment(
  ChatSource source,
  String snippet,
  List<SpeechSegment> segments,
) {
  if (segments.isEmpty) {
    return const SourceVerifyResult(status: SourceVerifyStatus.invalid);
  }

  final claimedId = source.segmentId?.trim();
  SpeechSegment? claimed;
  var claimedIndex = -1;
  if (claimedId != null && claimedId.isNotEmpty) {
    claimedIndex = segments.indexWhere((s) => s.id == claimedId);
    if (claimedIndex >= 0) claimed = segments[claimedIndex];
  }

  if (claimed != null && _snippetFits(snippet, claimed.content)) {
    return SourceVerifyResult(
      status: SourceVerifyStatus.verified,
      anchor: NoteAnchorTarget.segment(claimedIndex),
      source: source.copyWith(
        segmentId: claimed.id,
        segmentIndex: claimedIndex,
        verified: true,
        relocated: false,
        label: source.label.isNotEmpty ? source.label : '第${claimedIndex + 1}段',
      ),
    );
  }

  final hits = <int>[
    for (var i = 0; i < segments.length; i++)
      if (_snippetFits(snippet, segments[i].content)) i,
  ];
  if (hits.length == 1) {
    final index = hits.single;
    final matched = segments[index];
    if (!_snippetFits(snippet, matched.content)) {
      return const SourceVerifyResult(status: SourceVerifyStatus.unconfirmed);
    }
    final relocated = claimedId == null ||
        claimedId.isEmpty ||
        claimedId != matched.id ||
        claimed == null;
    return SourceVerifyResult(
      status: relocated
          ? SourceVerifyStatus.relocated
          : SourceVerifyStatus.verified,
      anchor: NoteAnchorTarget.segment(index),
      source: source.copyWith(
        segmentId: matched.id,
        segmentIndex: index,
        verified: true,
        relocated: relocated,
        label: source.label.isNotEmpty ? source.label : '第${index + 1}段',
      ),
    );
  }

  if (claimedId != null && claimedId.isNotEmpty && claimed == null) {
    return const SourceVerifyResult(status: SourceVerifyStatus.invalid);
  }
  return const SourceVerifyResult(status: SourceVerifyStatus.unconfirmed);
}

SourceVerifyResult _verifyBlock(
  ChatSource source,
  String snippet,
  List<NoteBlock> blocks,
) {
  final visual = blocks
      .where(
        (b) =>
            b.type == NoteBlockType.image ||
            b.type == NoteBlockType.link ||
            b.type == NoteBlockType.text,
      )
      .toList();
  if (visual.isEmpty) {
    return const SourceVerifyResult(status: SourceVerifyStatus.invalid);
  }

  final claimedId = source.blockId?.trim();
  NoteBlock? claimed;
  if (claimedId != null && claimedId.isNotEmpty) {
    for (final block in visual) {
      if (block.id == claimedId) {
        claimed = block;
        break;
      }
    }
  }

  if (claimed != null && _snippetFits(snippet, _blockText(claimed))) {
    return SourceVerifyResult(
      status: SourceVerifyStatus.verified,
      anchor: NoteAnchorTarget.block(claimed.id),
      source: source.copyWith(
        blockId: claimed.id,
        verified: true,
        relocated: false,
      ),
    );
  }

  final hits = [
    for (final block in visual)
      if (_snippetFits(snippet, _blockText(block))) block,
  ];
  if (hits.length == 1) {
    final matched = hits.single;
    if (!_snippetFits(snippet, _blockText(matched))) {
      return const SourceVerifyResult(status: SourceVerifyStatus.unconfirmed);
    }
    final relocated =
        claimedId == null || claimedId.isEmpty || claimedId != matched.id;
    return SourceVerifyResult(
      status: relocated
          ? SourceVerifyStatus.relocated
          : SourceVerifyStatus.verified,
      anchor: NoteAnchorTarget.block(matched.id),
      source: source.copyWith(
        blockId: matched.id,
        verified: true,
        relocated: relocated,
      ),
    );
  }

  if (claimedId != null && claimedId.isNotEmpty && claimed == null) {
    return const SourceVerifyResult(status: SourceVerifyStatus.invalid);
  }
  return const SourceVerifyResult(status: SourceVerifyStatus.unconfirmed);
}

String _blockText(NoteBlock block) {
  final extracted = block.extractedText?.trim() ?? '';
  if (extracted.isNotEmpty) return extracted;
  return block.content.trim();
}

bool _snippetFits(String snippet, String sourceText) {
  if (snippet.isEmpty || sourceText.isEmpty) return false;
  if (!sourceText.contains(snippet)) return false;
  if (snippet.length >= _minSnippetLength) return true;
  return snippet == sourceText;
}
