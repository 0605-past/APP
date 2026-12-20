import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/models/speech_segment.dart';
import 'package:intellect_archive_app/utils/speech_commit_decision.dart';

SpeechSegment seg(
  String text, {
  String? eventId,
  int? revision,
  bool userEdited = false,
}) {
  return SpeechSegment(
    id: text,
    content: text,
    createdAt: DateTime(2026),
    sessionId: eventId == null ? null : 'S1',
    source: eventId == null ? null : 'whisper',
    eventId: eventId,
    eventRevision: revision,
    userEdited: userEdited,
  );
}

void main() {
  test('舊 JSON 沒有事件欄位仍可讀取', () {
    final segment = SpeechSegment.fromJson({
      'id': '1',
      'content': '舊段落',
      'createdAt': '2026-12-20T00:00:00.000',
    });
    expect(segment.eventId, isNull);
    expect(segment.userEdited, isFalse);
  });

  test('相同事件重送會忽略', () {
    final decision = decideSpeechCommit(
      segments: [seg('同一句', eventId: 'S1:0')],
      incoming: const IncomingSpeechEvent(
        text: '同一句',
        sessionId: 'S1',
        source: 'whisper',
        eventId: 'S1:0',
      ),
    );
    expect(decision.action, SpeechCommitAction.ignore);
  });

  test('不同事件即使文字相同也新增', () {
    final decision = decideSpeechCommit(
      segments: [seg('同一句', eventId: 'S1:0')],
      incoming: const IncomingSpeechEvent(
        text: '同一句',
        sessionId: 'S1',
        source: 'whisper',
        eventId: 'S1:1',
      ),
    );
    expect(decision.action, SpeechCommitAction.append);
  });

  test('沒有事件識別時不因文字相似而丟棄', () {
    final decision = decideSpeechCommit(
      segments: [seg('先看第一個例子')],
      incoming: const IncomingSpeechEvent(text: '先看第二個例子'),
    );
    expect(decision.action, SpeechCommitAction.preserveConflict);
  });

  test('過期版本不覆蓋新版本', () {
    final decision = decideSpeechCommit(
      segments: [seg('新版', eventId: 'S1:0', revision: 2)],
      incoming: const IncomingSpeechEvent(
        text: '舊版',
        sessionId: 'S1',
        source: 'whisper',
        eventId: 'S1:0',
        revision: 1,
      ),
    );
    expect(decision.action, SpeechCommitAction.ignore);
  });

  test('預覽不寫入', () {
    final decision = decideSpeechCommit(
      segments: const [],
      incoming: const IncomingSpeechEvent(text: '預覽', isFinal: false),
    );
    expect(decision.action, SpeechCommitAction.ignore);
  });
}
