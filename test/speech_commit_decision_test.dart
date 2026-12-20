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

  test('新 JSON 不再寫出 asrText', () {
    final json = SpeechSegment(
      id: '1',
      content: '手動改正',
      createdAt: DateTime(2026),
      asrText: '原始辨識',
      eventId: 'S1:0',
    ).toJson();
    expect(json.containsKey('asrText'), isFalse);
    expect(json['eventId'], 'S1:0');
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

  test('無版本同一事件不同文字保留衝突', () {
    final decision = decideSpeechCommit(
      segments: [seg('作業系統的死結有', eventId: 'S1:0')],
      incoming: const IncomingSpeechEvent(
        text: '作業系統的死結有四個',
        sessionId: 'S1',
        source: 'whisper',
        eventId: 'S1:0',
      ),
    );
    expect(decision.action, SpeechCommitAction.preserveConflict);
  });

  test('較新版本可以更新', () {
    final decision = decideSpeechCommit(
      segments: [seg('舊句', eventId: 'S1:0', revision: 1)],
      incoming: const IncomingSpeechEvent(
        text: '新句',
        sessionId: 'S1',
        source: 'whisper',
        eventId: 'S1:0',
        revision: 2,
      ),
    );
    expect(decision.action, SpeechCommitAction.update);
  });

  test('較新版本即使文字相同也更新版本狀態', () {
    final decision = decideSpeechCommit(
      segments: [seg('同一句', eventId: 'S1:0', revision: 1)],
      incoming: const IncomingSpeechEvent(
        text: '同一句',
        sessionId: 'S1',
        source: 'whisper',
        eventId: 'S1:0',
        revision: 3,
      ),
    );
    expect(decision.action, SpeechCommitAction.update);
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
