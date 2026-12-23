import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/models/chapter.dart';
import 'package:intellect_archive_app/models/note_block.dart';
import 'package:intellect_archive_app/models/speech_segment.dart';
import 'package:intellect_archive_app/services/account_session.dart';
import 'package:intellect_archive_app/services/api_service.dart';
import 'package:intellect_archive_app/services/chapter_content_store.dart';
import 'package:intellect_archive_app/services/chapter_sync_state_store.dart';
import 'package:intellect_archive_app/services/speech_recording_service.dart';
import 'package:intellect_archive_app/services/whisper_asr_client.dart';
import 'package:intellect_archive_app/viewmodels/editor_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out =
    r'C:\Users\cwps1\AppData\Local\Cursor\AgentStores\cursor_agent_stores\bc-78bcf173-c4b6-4766-b44c-23454565f61e\files\docs\batch3-eval\event-aware-layers-raw-output.md';

class Step {
  Step(
    this.text, {
    this.sessionId,
    this.source,
    this.eventId,
    this.revision,
    this.isFinal = true,
  });
  final String text;
  final String? sessionId;
  final String? source;
  final String? eventId;
  final int? revision;
  final bool isFinal;
}

class CaseRun {
  CaseRun(
    this.id,
    this.group,
    this.layer,
    this.steps,
    this.expected, {
    this.editLast,
    this.lateText,
    this.lateSession,
    this.lateEvent,
  });
  final String id;
  final String group;
  final String layer;
  final List<Step> steps;
  final List<String> expected;
  final String? editLast;
  final String? lateText;
  final String? lateSession;
  final String? lateEvent;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('record remaining L2 and commit-path results', () async {
    SharedPreferences.setMockInitialValues({});
    AccountSession.instance.bind('event-aware-test');
    await ChapterContentStore.instance.bindUser('event-aware-test');
    await ChapterSyncStateStore.instance.bindUser('event-aware-test');
    final buf = StringBuffer()
      ..writeln('# 事件感知分層原始輸出')
      ..writeln()
      ..writeln('執行時間：${DateTime.now().toIso8601String()}')
      ..writeln('本檔記錄修改後的補跑結果。先前只跑子集的輸出另存，不覆蓋。')
      ..writeln();

    await _runL2(buf);
    await _runAnchors(buf);
    _runL3(buf);
    _runL4(buf);

    File(_out).writeAsStringSync(buf.toString());
  });
}

Future<void> _runL2(StringBuffer buf) async {
  final cases = <CaseRun>[
    CaseRun('E13', 'E', 'L2', [
      Step('第一段', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
    ], [
      '第一段',
    ]),
    CaseRun('E16', 'E', 'L2', [
      Step('重啟前句子', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
      Step('重啟後的新句', sessionId: 'S3', source: 'whisper', eventId: 'S3:0'),
    ], [
      '重啟前句子',
      '重啟後的新句',
    ]),
    CaseRun('E17', 'E', 'L2', [
      Step('Whisper 句', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
      Step('改用 Chrome 後的句子', sessionId: 'C1', source: 'chrome'),
    ], [
      'Whisper 句',
      '改用 Chrome 後的句子',
    ]),
    CaseRun('E19', 'E', 'L2', [
      Step('預覽文字', sessionId: 'S1', source: 'whisper', isFinal: false),
      Step('同一預覽再更新一次', sessionId: 'S1', source: 'whisper', isFinal: false),
    ], []),
    CaseRun('E20', 'E', 'L2', [
      Step('第一句', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
      Step('第二句', sessionId: 'S1', source: 'whisper', eventId: 'S1:1'),
    ], [
      '第一句',
      '第二句',
    ]),
    CaseRun('E25', 'E', 'L2', [
      Step(
        '這是一段比較長的課堂說明文字用來確認長句可以寫入',
        sessionId: 'S1',
        source: 'whisper',
        eventId: 'S1:0',
      ),
    ], [
      '這是一段比較長的課堂說明文字用來確認長句可以寫入',
    ]),
    CaseRun('V01', 'V', 'L2', [
      Step('流動資產包括現金', sessionId: 'A1', source: 'whisper', eventId: 'A1:0'),
    ], [
      '流動資產包括現金',
    ]),
    CaseRun('V14', 'V', 'L2', [
      Step('   ', sessionId: 'A1', source: 'whisper', eventId: 'A1:0'),
    ], []),
  ];

  buf
    ..writeln('## L2 補跑')
    ..writeln()
    ..writeln('呼叫正式 `addSpeechSegment`。E20 只驗證依序寫入，沒有經過教師聲紋佇列。')
    ..writeln()
    ..writeln('| 編號 | 組 | 預期 | 實際 | 通過 |')
    ..writeln('|---|---|---|---|---|');

  var pass = 0;
  for (final c in cases) {
    final vm = EditorViewModel(apiService: ApiService());
    vm.startDraft();
    for (final step in c.steps) {
      vm.addSpeechSegment(
        step.text,
        step.text,
        sessionId: step.sessionId,
        source: step.source,
        eventId: step.eventId,
        eventRevision: step.revision,
        isFinal: step.isFinal,
      );
    }
    final actual = vm.segments.map((s) => s.content).toList();
    final ok = _same(actual, c.expected);
    if (ok) pass++;
    buf.writeln(
      '| ${c.id} | ${c.group} | ${c.expected.join(' / ')} | ${actual.join(' / ')} | ${ok ? '通過' : '失敗'} |',
    );
    vm.dispose();
  }
  buf
    ..writeln()
    ..writeln('L2 補跑通過：$pass/${cases.length}')
    ..writeln();
}

Future<void> _runAnchors(StringBuffer buf) async {
  buf
    ..writeln('## 錨點')
    ..writeln()
    ..writeln('先把含投影片區塊的章節存進本機快取，再載入正式 `EditorViewModel`，然後呼叫 `addSpeechSegment` 更新第 1 段。')
    ..writeln();

  final e22 = await _anchorCase(
    chapterId: 'anchor-e22',
    first: '第一段',
    second: '第二段',
    session: 'S1',
    updated: '第一段已更新',
  );
  final v13 = await _anchorCase(
    chapterId: 'anchor-v13',
    first: '第一段',
    second: '第二段',
    session: 'A1',
    updated: '第一段已更新',
  );
  buf
    ..writeln('| 編號 | 段落 | 錨點 | 通過 |')
    ..writeln('|---|---|---|---|')
    ..writeln('| E22 | ${e22.texts} | ${e22.anchor} | ${e22.ok ? '通過' : '失敗'} |')
    ..writeln('| V13 | ${v13.texts} | ${v13.anchor} | ${v13.ok ? '通過' : '失敗'} |')
    ..writeln();
}

Future<({String texts, String anchor, bool ok})> _anchorCase({
  required String chapterId,
  required String first,
  required String second,
  required String session,
  required String updated,
}) async {
  final store = ChapterContentStore.instance;
  await store.ensureLoaded();
  store.save(
    Chapter(
      id: chapterId,
      courseName: 'anchor',
      lastUpdated: DateTime(2026, 12, 20),
      segments: [
        SpeechSegment(
          id: '1',
          content: first,
          createdAt: DateTime(2026, 12, 20),
          sessionId: session,
          source: 'whisper',
          eventId: '$session:0',
        ),
        SpeechSegment(
          id: '2',
          content: second,
          createdAt: DateTime(2026, 12, 20),
          sessionId: session,
          source: 'whisper',
          eventId: '$session:1',
        ),
      ],
      blocks: [
        NoteBlock(
          id: 'slide',
          type: NoteBlockType.link,
          content: 'slide://anchor',
          createdAt: DateTime(2026, 12, 20),
          insertAfterSegmentCount: 1,
        ),
      ],
    ),
  );

  final vm = EditorViewModel(apiService: ApiService());
  await vm.loadChapter(chapterId, 'anchor');
  vm.addSpeechSegment(
    updated,
    updated,
    sessionId: session,
    source: 'whisper',
    eventId: '$session:0',
  );
  final texts = vm.segments.map((s) => s.content).join(' / ');
  final anchor = vm.blocks.isEmpty
      ? '無區塊'
      : vm.blocks.first.insertAfterSegmentCount.toString();
  final ok =
      vm.segments.length == 2 &&
      vm.segments.first.content == updated &&
      vm.segments.last.content == second &&
      vm.blocks.length == 1 &&
      vm.blocks.first.insertAfterSegmentCount == 1;
  vm.dispose();
  return (texts: texts, anchor: anchor, ok: ok);
}

void _runL3(StringBuffer buf) {
  buf
    ..writeln('## L3 Whisper 定稿提交')
    ..writeln()
    ..writeln('呼叫正式 `commitWhisperSegmentForTest`，該入口轉呼叫 `_commitWhisperSegment`。')
    ..writeln();

  final rows = <String>[];
  rows.add(_l3Case('L3-01', 'S1', [
    const AsrSegment(index: 0, start: 0.0, end: 1.2, text: '死結有四個條件'),
  ], [
    '死結有四個條件',
  ]));
  rows.add(_l3Case('L3-02', 'S1', [
    const AsrSegment(index: 0, start: 0.0, end: 1.2, text: '死結有四個條件'),
    const AsrSegment(index: 0, start: 0.0, end: 1.2, text: '死結有四個條件'),
  ], [
    '死結有四個條件',
  ]));
  rows.add(_l3Case('L3-03', 'S1', [
    const AsrSegment(index: 0, start: 0.0, end: 1.2, text: '死結有四個條件'),
    const AsrSegment(index: 1, start: 1.5, end: 2.4, text: '死結有四個條件'),
  ], [
    '死結有四個條件',
    '死結有四個條件',
  ]));
  rows.add(_l3Case('L3-04', 'S1', [
    const AsrSegment(index: 0, start: 0.0, end: 1.0, text: '作業系統的死結有'),
    const AsrSegment(index: 1, start: 1.2, end: 2.2, text: '作業系統的死結有四個'),
  ], [
    '作業系統的死結有',
    '作業系統的死結有四個',
  ]));
  rows.add(_l3Restart());

  buf
    ..writeln('| 編號 | 預期 | 實際 | 通過 |')
    ..writeln('|---|---|---|---|');
  for (final row in rows) {
    buf.writeln(row);
  }
  buf.writeln();
}

String _l3Case(
  String id,
  String sessionId,
  List<AsrSegment> segments,
  List<String> expected,
) {
  final vm = EditorViewModel(apiService: ApiService());
  vm.startDraft();
  final service = SpeechRecordingService(
    onTextUpdated: (_) {},
    onStatusChanged: (_) {},
    onSegmentCommitted: (
      content,
      fullContext, {
      replaceLast = false,
      dropBefore = 0,
      audioStart,
      audioEnd,
      sessionId,
      source,
      eventId,
      eventRevision,
      isFinal = true,
    }) {
      vm.addSpeechSegment(
        content,
        fullContext,
        sessionId: sessionId,
        source: source,
        eventId: eventId,
        eventRevision: eventRevision,
        isFinal: isFinal,
        audioStart: audioStart,
        audioEnd: audioEnd,
      );
    },
  );
  for (final segment in segments) {
    service.commitWhisperSegmentForTest(segment, sessionId: sessionId);
  }
  final actual = vm.segments.map((s) => s.content).toList();
  final ok = _same(actual, expected);
  service.dispose();
  vm.dispose();
  return '| $id | ${expected.join(' / ')} | ${actual.join(' / ')} | ${ok ? '通過' : '失敗'} |';
}

String _l3Restart() {
  final vm = EditorViewModel(apiService: ApiService());
  vm.startDraft();
  SpeechRecordingService make(String sessionId) {
    return SpeechRecordingService(
      onTextUpdated: (_) {},
      onStatusChanged: (_) {},
      onSegmentCommitted: (
        content,
        fullContext, {
        replaceLast = false,
        dropBefore = 0,
        audioStart,
        audioEnd,
        sessionId,
        source,
        eventId,
        eventRevision,
        isFinal = true,
      }) {
        vm.addSpeechSegment(
          content,
          fullContext,
          sessionId: sessionId,
          source: source,
          eventId: eventId,
          eventRevision: eventRevision,
          isFinal: isFinal,
          audioStart: audioStart,
          audioEnd: audioEnd,
        );
      },
    );
  }

  final first = make('S1');
  first.commitWhisperSegmentForTest(
    const AsrSegment(index: 0, start: 0, end: 1, text: '重啟前句子'),
    sessionId: 'S1',
  );
  first.dispose();
  final second = make('S3');
  second.commitWhisperSegmentForTest(
    const AsrSegment(index: 0, start: 0, end: 1, text: '重啟後的新句'),
    sessionId: 'S3',
  );
  final actual = vm.segments.map((s) => s.content).toList();
  final expected = ['重啟前句子', '重啟後的新句'];
  final ok = _same(actual, expected);
  second.dispose();
  vm.dispose();
  return '| L3-05 | ${expected.join(' / ')} | ${actual.join(' / ')} | ${ok ? '通過' : '失敗'} |';
}

void _runL4(StringBuffer buf) {
  buf
    ..writeln('## L4 Chrome 提交')
    ..writeln()
    ..writeln('呼叫正式 `commitChromeSegmentForTest`，該入口轉呼叫 `_commitCurrentSegment`。')
    ..writeln('E27、E28 依凍結規格的預期段落比對。')
    ..writeln();

  final e27 = _l4Case('E27', [
    '死結的四個',
    '必要條件是互斥',
    '死結的四個必要條件是互斥',
  ], [
    '死結的四個必要條件是互斥',
  ]);
  final e28 = _l4Case('E28', [
    '行程已經拿到資源但不',
    '釋放',
  ], [
    '行程已經拿到資源但不釋放',
  ]);
  final same = _l4Case('L4-same', ['死結有四個條件', '死結有四個條件'], ['死結有四個條件']);
  final extend = _l4Case('L4-extend', ['作業系統的死結有', '作業系統的死結有四個'], [
    '作業系統的死結有四個',
  ]);
  final different = _l4Case('L4-diff', ['我們先看第一個例子', '我們先看第二個例子'], [
    '我們先看第一個例子',
    '我們先看第二個例子',
  ]);

  buf
    ..writeln('| 編號 | 預期 | 實際 | 通過 |')
    ..writeln('|---|---|---|---|')
    ..writeln(e27)
    ..writeln(e28)
    ..writeln(same)
    ..writeln(extend)
    ..writeln(different)
    ..writeln();
}

String _l4Case(String id, List<String> inputs, List<String> expected) {
  final vm = EditorViewModel(apiService: ApiService());
  vm.startDraft();
  final service = SpeechRecordingService(
    onTextUpdated: (_) {},
    onStatusChanged: (_) {},
    onSegmentCommitted: (
      content,
      fullContext, {
      replaceLast = false,
      dropBefore = 0,
      audioStart,
      audioEnd,
      sessionId,
      source,
      eventId,
      eventRevision,
      isFinal = true,
    }) {
      vm.addSpeechSegment(
        content,
        fullContext,
        sessionId: sessionId,
        source: source,
        eventId: eventId,
        eventRevision: eventRevision,
        isFinal: isFinal,
      );
    },
  );
  for (final input in inputs) {
    service.commitChromeSegmentForTest(input);
  }
  final actual = vm.segments.map((s) => s.content).toList();
  final ok = _same(actual, expected);
  service.dispose();
  vm.dispose();
  return '| $id | ${expected.join(' / ')} | ${actual.join(' / ')} | ${ok ? '通過' : '失敗'} |';
}

bool _same(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
