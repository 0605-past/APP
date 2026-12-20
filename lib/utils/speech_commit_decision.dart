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

  /// 只有來源提供可靠且明確的片語更新證據時才為 true。
  /// App 自行產生的流水號與文字相似度都不能把這個值設成 true。
  final bool reliableUpdate;

  const IncomingSpeechEvent({
    required this.text,
    this.isFinal = true,
    this.sessionId,
    this.source,
    this.eventId,
    this.revision,
    this.reliableUpdate = false,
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
/// 同一事件不代表新文字必然是有效修正。
/// 沒有可靠版本或可靠更新證據時，不同文字保留衝突。
SpeechCommitDecision decideSpeechCommit({
  required List<SpeechSegment> segments,
  required IncomingSpeechEvent incoming,
}) {
  final text = incoming.text.trim();
  if (text.isEmpty || !incoming.isFinal) {
    return const SpeechCommitDecision(SpeechCommitAction.ignore);
  }

  if (!incoming.hasConfirmedEvent) {
    if (segments.any((segment) => segment.content.trim() == text)) {
      return const SpeechCommitDecision(SpeechCommitAction.ignore);
    }
    return SpeechCommitDecision(
      segments.isEmpty
          ? SpeechCommitAction.append
          : SpeechCommitAction.preserveConflict,
    );
  }

  final matches = <int>[];
  for (var i = 0; i < segments.length; i++) {
    final segment = segments[i];
    if (segment.sessionId == incoming.sessionId &&
        segment.source == incoming.source &&
        segment.eventId == incoming.eventId) {
      matches.add(i);
    }
  }
  if (matches.isEmpty) {
    return const SpeechCommitDecision(SpeechCommitAction.append);
  }

  final alreadyPresent = matches.any(
    (index) => segments[index].content.trim() == text,
  );
  if (alreadyPresent &&
      (matches.length > 1 ||
          segments[matches.first].userEdited ||
          incoming.revision == null ||
          segments[matches.first].eventRevision == null ||
          incoming.revision == segments[matches.first].eventRevision)) {
    return SpeechCommitDecision(
      SpeechCommitAction.ignore,
      targetIndex: matches.first,
    );
  }

  if (matches.length > 1 || segments[matches.first].userEdited) {
    return SpeechCommitDecision(
      SpeechCommitAction.preserveConflict,
      targetIndex: matches.first,
    );
  }

  final index = matches.first;
  final current = segments[index];
  final currentRevision = current.eventRevision;
  final incomingRevision = incoming.revision;

  if (currentRevision != null && incomingRevision != null) {
    if (incomingRevision < currentRevision) {
      return SpeechCommitDecision(SpeechCommitAction.ignore, targetIndex: index);
    }
    if (incomingRevision == currentRevision) {
      if (current.content.trim() == text) {
        return SpeechCommitDecision(
          SpeechCommitAction.ignore,
          targetIndex: index,
        );
      }
      return SpeechCommitDecision(
        SpeechCommitAction.preserveConflict,
        targetIndex: index,
      );
    }
    return SpeechCommitDecision(SpeechCommitAction.update, targetIndex: index);
  }

  if (currentRevision != null && incomingRevision == null) {
    if (current.content.trim() == text) {
      return SpeechCommitDecision(SpeechCommitAction.ignore, targetIndex: index);
    }
    return SpeechCommitDecision(
      SpeechCommitAction.preserveConflict,
      targetIndex: index,
    );
  }

  if (current.content.trim() == text) {
    if (incomingRevision != null && currentRevision == null) {
      return SpeechCommitDecision(SpeechCommitAction.update, targetIndex: index);
    }
    return SpeechCommitDecision(SpeechCommitAction.ignore, targetIndex: index);
  }

  if (incoming.reliableUpdate) {
    return SpeechCommitDecision(SpeechCommitAction.update, targetIndex: index);
  }

  return SpeechCommitDecision(
    SpeechCommitAction.preserveConflict,
    targetIndex: index,
  );
}
