import '../models/speech_segment.dart';

/// 寫入決策。分類文字相似與否，不在這裡直接決定刪除。
enum SpeechCommitAction { append, update, ignore, preserveConflict }

class IncomingSpeechEvent {
  final String text;
  final bool isFinal;
  final String? sessionId;
  final String? source;
  final String? eventId;
  final int? revision;

  const IncomingSpeechEvent({
    required this.text,
    this.isFinal = true,
    this.sessionId,
    this.source,
    this.eventId,
    this.revision,
  });

  bool get hasConfirmedEvent =>
      sessionId != null &&
      sessionId!.isNotEmpty &&
      source != null &&
      source!.isNotEmpty &&
      eventId != null &&
      eventId!.isNotEmpty;
}

class SpeechCommitDecision {
  final SpeechCommitAction action;
  final int? targetIndex;

  const SpeechCommitDecision(this.action, {this.targetIndex});
}

/// 依事件身分決定新增、更新、忽略或保留衝突。
///
/// 沒有場次、來源與事件識別碼時，不因文字相同或相似而捨棄。
/// 相鄰段號與時間不在此函式中單獨觸發刪除。
SpeechCommitDecision decideSpeechCommit({
  required List<SpeechSegment> segments,
  required IncomingSpeechEvent incoming,
}) {
  final text = incoming.text.trim();
  if (text.isEmpty || !incoming.isFinal) {
    return const SpeechCommitDecision(SpeechCommitAction.ignore);
  }

  if (!incoming.hasConfirmedEvent) {
    return SpeechCommitDecision(
      segments.isEmpty
          ? SpeechCommitAction.append
          : SpeechCommitAction.preserveConflict,
    );
  }

  final index = segments.indexWhere(
    (segment) =>
        segment.sessionId == incoming.sessionId &&
        segment.source == incoming.source &&
        segment.eventId == incoming.eventId,
  );
  if (index < 0) {
    return const SpeechCommitDecision(SpeechCommitAction.append);
  }

  final current = segments[index];
  if (current.userEdited) {
    return SpeechCommitDecision(
      SpeechCommitAction.preserveConflict,
      targetIndex: index,
    );
  }
  if (incoming.revision != null &&
      current.eventRevision != null &&
      incoming.revision! < current.eventRevision!) {
    return SpeechCommitDecision(SpeechCommitAction.ignore, targetIndex: index);
  }
  if (current.content.trim() == text) {
    return SpeechCommitDecision(SpeechCommitAction.ignore, targetIndex: index);
  }
  return SpeechCommitDecision(SpeechCommitAction.update, targetIndex: index);
}
