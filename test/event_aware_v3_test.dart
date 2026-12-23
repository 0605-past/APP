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
import 'package:intellect_archive_app/utils/speech_commit_decision.dart';
import 'package:intellect_archive_app/utils/transcript_formatter.dart';
import 'package:intellect_archive_app/viewmodels/editor_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out =
    r'C:\Users\cwps1\AppData\Local\Cursor\AgentStores\cursor_agent_stores\bc-78bcf173-c4b6-4766-b44c-23454565f61e\files\docs\batch3-eval\event-aware-v3-raw-output.md';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('record v3 event-aware results', () async {
    SharedPreferences.setMockInitialValues({});
    AccountSession.instance.bind('event-aware-test');
    await ChapterContentStore.instance.bindUser('event-aware-test');
    await ChapterSyncStateStore.instance.bindUser('event-aware-test');
    final buf = StringBuffer()
      ..writeln('# v3 事件感知原始輸出')
      ..writeln()
      ..writeln('執行時間：${DateTime.now().toIso8601String()}')
      ..writeln();

    _runDecisionAndWrite(buf);
    await _runCompat(buf);
    _runChrome(buf);

    File(_out).writeAsStringSync(buf.toString());
  });
}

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

void _runDecisionAndWrite(StringBuffer buf) {
  final cases = <(String, List<Step>, String, List<String>)>[
    ('F01', [Step('死結有四個條件', sessionId: 'S1', source: 'whisper', eventId: 'S1:0')], 'append', ['死結有四個條件']),
    ('F02', [
      Step('死結有四個條件', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
      Step('死結有四個條件', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
    ], 'ignore', ['死結有四個條件']),
    ('F03', [
      Step('死結有四個條件', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
      Step('死結有四個條件', sessionId: 'S1', source: 'whisper', eventId: 'S1:1'),
    ], 'append', ['死結有四個條件', '死結有四個條件']),
    ('F04', [
      Step('作業系統的死結有', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
      Step('作業系統的死結有四個', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
    ], 'preserveConflict', ['作業系統的死結有', '作業系統的死結有四個']),
    ('F05', [
      Step('作業系統的死結有', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
      Step('作業系統的死結有四個', sessionId: 'S1', source: 'whisper', eventId: 'S1:1'),
    ], 'append', ['作業系統的死結有', '作業系統的死結有四個']),
    ('F06', [
      Step('死結有四個條件', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', revision: 2),
      Step('死結有五個條件', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', revision: 2),
    ], 'preserveConflict', ['死結有四個條件', '死結有五個條件']),
    ('F07', [
      Step('死結可以預防', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
      Step('死結不可以預防', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
    ], 'preserveConflict', ['死結可以預防', '死結不可以預防']),
    ('F08', [
      Step('舊句', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', revision: 1),
      Step('新句', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', revision: 2),
    ], 'update', ['新句']),
    ('F09', [
      Step('新版文字', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', revision: 2),
      Step('舊版文字', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', revision: 1),
    ], 'ignore', ['新版文字']),
    ('F10', [
      Step('同一句', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', revision: 1),
      Step('同一句', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', revision: 3),
    ], 'update', ['同一句']),
    ('F12', [
      Step('已知版本句子', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', revision: 2),
      Step('無版本的不同句子', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
    ], 'preserveConflict', ['已知版本句子', '無版本的不同句子']),
    ('F22', [
      Step('先看例子', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
      Step('   ', sessionId: 'S1', source: 'whisper', eventId: 'S1:1'),
    ], 'ignore', ['先看例子']),
    ('F23', [Step('預覽文字', sessionId: 'S1', source: 'whisper', isFinal: false)], 'ignore', []),
    ('F24', [
      Step('第一段', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
      Step('第一段', sessionId: 'S2', source: 'whisper', eventId: 'S2:0'),
    ], 'append', ['第一段', '第一段']),
    ('F25', [
      Step('Chrome 句', sessionId: 'C1', source: 'chrome', eventId: 'C1:1:1'),
      Step('不同文字', sessionId: 'C1', source: 'chrome', eventId: 'C1:1:1'),
    ], 'preserveConflict', ['Chrome 句', '不同文字']),
    ('F27', [
      Step('請記住互斥', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
      Step('請記住互斥', sessionId: 'S1', source: 'whisper', eventId: 'S1:1'),
    ], 'append', ['請記住互斥', '請記住互斥']),
    ('F28', [
      Step('死結有四個條件', sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
      Step('死結有五個條件', sessionId: 'S1', source: 'whisper', eventId: 'S1:1'),
    ], 'append', ['死結有四個條件', '死結有五個條件']),
    ('G01', [Step('流動資產包括現金', sessionId: 'A1', source: 'whisper', eventId: 'A1:0')], 'append', ['流動資產包括現金']),
    ('G02', [
      Step('流動資產包括現金', sessionId: 'A1', source: 'whisper', eventId: 'A1:0'),
      Step('流動資產包括現金', sessionId: 'A1', source: 'whisper', eventId: 'A1:0'),
    ], 'ignore', ['流動資產包括現金']),
    ('G03', [
      Step('流動資產包括現金', sessionId: 'A1', source: 'whisper', eventId: 'A1:0'),
      Step('流動資產包括現金', sessionId: 'A1', source: 'whisper', eventId: 'A1:1'),
    ], 'append', ['流動資產包括現金', '流動資產包括現金']),
    ('G04', [
      Step('折舊是把成本', sessionId: 'A1', source: 'whisper', eventId: 'A1:0'),
      Step('折舊是把成本分攤到各期', sessionId: 'A1', source: 'whisper', eventId: 'A1:0'),
    ], 'preserveConflict', ['折舊是把成本', '折舊是把成本分攤到各期']),
    ('G05', [
      Step('存貨週轉率是三次', sessionId: 'A1', source: 'whisper', eventId: 'A1:0', revision: 1),
      Step('存貨週轉率是五次', sessionId: 'A1', source: 'whisper', eventId: 'A1:0', revision: 1),
    ], 'preserveConflict', ['存貨週轉率是三次', '存貨週轉率是五次']),
    ('G06', [
      Step('舊句', sessionId: 'A1', source: 'whisper', eventId: 'A1:0', revision: 1),
      Step('新句', sessionId: 'A1', source: 'whisper', eventId: 'A1:0', revision: 2),
    ], 'update', ['新句']),
    ('G07', [
      Step('新版', sessionId: 'A1', source: 'whisper', eventId: 'A1:0', revision: 2),
      Step('舊版', sessionId: 'A1', source: 'whisper', eventId: 'A1:0', revision: 1),
    ], 'ignore', ['新版']),
    ('G08', [
      Step('同一句', sessionId: 'A1', source: 'whisper', eventId: 'A1:0', revision: 1),
      Step('同一句', sessionId: 'A1', source: 'whisper', eventId: 'A1:0', revision: 4),
    ], 'update', ['同一句']),
    ('G09', [
      Step('已知版本', sessionId: 'A1', source: 'whisper', eventId: 'A1:0', revision: 2),
      Step('無版本不同句', sessionId: 'A1', source: 'whisper', eventId: 'A1:0'),
    ], 'preserveConflict', ['已知版本', '無版本不同句']),
    ('G13', [Step('預覽', isFinal: false)], 'ignore', []),
    ('G14', [
      Step('相同文字', sessionId: 'A1', source: 'whisper', eventId: 'A1:0'),
      Step('相同文字', sessionId: 'A2', source: 'whisper', eventId: 'A2:0'),
    ], 'append', ['相同文字', '相同文字']),
    ('G15', [
      Step('請再看一次分錄', sessionId: 'A1', source: 'whisper', eventId: 'A1:0'),
      Step('請再看一次分錄', sessionId: 'A1', source: 'whisper', eventId: 'A1:1'),
    ], 'append', ['請再看一次分錄', '請再看一次分錄']),
    ('G16', [
      Step('接著說明應收帳款', sessionId: 'A1', source: 'whisper', eventId: 'A1:0'),
      Step('接著說明應付帳款', sessionId: 'A1', source: 'whisper', eventId: 'A1:1'),
    ], 'append', ['接著說明應收帳款', '接著說明應付帳款']),
  ];

  buf
    ..writeln('## 決策與寫入')
    ..writeln()
    ..writeln('| 編號 | 預期決策 | 實際決策 | 預期段落 | 實際段落 | 結果 |')
    ..writeln('|---|---|---|---|---|---|');

  var pass = 0;
  for (final c in cases) {
    final vm = EditorViewModel(apiService: ApiService());
    vm.startDraft();
    SpeechCommitAction? last;
    for (final step in c.$2) {
      last = vm.addSpeechSegment(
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
    final decisionOk = last?.name == c.$3;
    final textOk = _same(actual, c.$4);
    var extraOk = true;
    if (c.$1 == 'F10') extraOk = vm.segments.single.eventRevision == 3;
    if (c.$1 == 'G08') extraOk = vm.segments.single.eventRevision == 4;
    if (c.$1 == 'F09') extraOk = vm.segments.single.eventRevision == 2;
    final ok = decisionOk && textOk && extraOk;
    if (ok) pass++;
    buf.writeln(
      '| ${c.$1} | ${c.$3} | ${last?.name} | ${c.$4.join(' / ')} | ${actual.join(' / ')} | ${ok ? '通過' : '失敗'} |',
    );
    vm.dispose();
  }

  // F11 depends on F10 state
  final f11 = EditorViewModel(apiService: ApiService());
  f11.startDraft();
  f11.addSpeechSegment('同一句', '同一句', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', eventRevision: 1);
  f11.addSpeechSegment('同一句', '同一句', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', eventRevision: 3);
  final f11Action = f11.addSpeechSegment('中間版本', '中間版本', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', eventRevision: 2);
  final f11Ok = f11Action == SpeechCommitAction.ignore && f11.segments.single.content == '同一句' && f11.segments.single.eventRevision == 3;
  if (f11Ok) pass++;
  buf.writeln('| F11 | ignore | ${f11Action.name} | 同一句 | ${f11.segments.map((s) => s.content).join(' / ')} | ${f11Ok ? '通過' : '失敗'} |');
  f11.dispose();

  final f13 = EditorViewModel(apiService: ApiService());
  f13.startDraft();
  f13.addSpeechSegment('作業系統的死結有', '作業系統的死結有', sessionId: 'S1', source: 'whisper', eventId: 'S1:0');
  f13.addSpeechSegment('作業系統的死結有四個', '作業系統的死結有四個', sessionId: 'S1', source: 'whisper', eventId: 'S1:0');
  final f13Action = f13.addSpeechSegment('作業系統的死結有四個', '作業系統的死結有四個', sessionId: 'S1', source: 'whisper', eventId: 'S1:0');
  final f13Ok = f13Action == SpeechCommitAction.ignore && f13.segments.length == 2;
  if (f13Ok) pass++;
  buf.writeln('| F13 | ignore | ${f13Action.name} | 兩段 | ${f13.segments.length} 段 | ${f13Ok ? '通過' : '失敗'} |');
  f13.dispose();

  final f14 = EditorViewModel(apiService: ApiService());
  f14.startDraft();
  f14.addSpeechSegment('第一種', '第一種', sessionId: 'S1', source: 'whisper', eventId: 'S1:0');
  f14.addSpeechSegment('第二種', '第二種', sessionId: 'S1', source: 'whisper', eventId: 'S1:0');
  final f14Action = f14.addSpeechSegment('第三種', '第三種', sessionId: 'S1', source: 'whisper', eventId: 'S1:0');
  final f14Ok = f14Action == SpeechCommitAction.preserveConflict && f14.segments.length == 3;
  if (f14Ok) pass++;
  buf.writeln('| F14 | preserveConflict | ${f14Action.name} | 三段 | ${f14.segments.length} 段 | ${f14Ok ? '通過' : '失敗'} |');
  f14.dispose();

  final f15 = EditorViewModel(apiService: ApiService());
  f15.startDraft();
  f15.addSpeechSegment('原始辨識文字', '原始辨識文字', sessionId: 'S1', source: 'whisper', eventId: 'S1:0');
  f15.replaceSegmentRun(0, 1, '手動改正');
  final f15Action = f15.addSpeechSegment('原始辨識文字', '原始辨識文字', sessionId: 'S1', source: 'whisper', eventId: 'S1:0');
  final f15Ok = f15Action == SpeechCommitAction.preserveConflict && _same(f15.segments.map((s) => s.content).toList(), ['手動改正', '原始辨識文字']);
  if (f15Ok) pass++;
  buf.writeln('| F15 | preserveConflict | ${f15Action.name} | 手動改正 / 原始辨識文字 | ${f15.segments.map((s) => s.content).join(' / ')} | ${f15Ok ? '通過' : '失敗'} |');
  f15.dispose();

  final g10 = EditorViewModel(apiService: ApiService());
  g10.startDraft();
  g10.addSpeechSegment('折舊是把成本', '折舊是把成本', sessionId: 'A1', source: 'whisper', eventId: 'A1:0');
  g10.addSpeechSegment('折舊是把成本分攤到各期', '折舊是把成本分攤到各期', sessionId: 'A1', source: 'whisper', eventId: 'A1:0');
  final g10Action = g10.addSpeechSegment('折舊是把成本分攤到各期', '折舊是把成本分攤到各期', sessionId: 'A1', source: 'whisper', eventId: 'A1:0');
  final g10Ok = g10Action == SpeechCommitAction.ignore && g10.segments.length == 2;
  if (g10Ok) pass++;
  buf.writeln('| G10 | ignore | ${g10Action.name} | 兩段 | ${g10.segments.length} 段 | ${g10Ok ? '通過' : '失敗'} |');
  g10.dispose();

  final g11 = EditorViewModel(apiService: ApiService());
  g11.startDraft();
  g11.addSpeechSegment('辨識舊句', '辨識舊句', sessionId: 'A1', source: 'whisper', eventId: 'A1:0');
  g11.replaceSegmentRun(0, 1, '人工分錄');
  final g11Action = g11.addSpeechSegment('辨識舊句', '辨識舊句', sessionId: 'A1', source: 'whisper', eventId: 'A1:0');
  final g11Ok = g11Action == SpeechCommitAction.preserveConflict && _same(g11.segments.map((s) => s.content).toList(), ['人工分錄', '辨識舊句']);
  if (g11Ok) pass++;
  buf.writeln('| G11 | preserveConflict | ${g11Action.name} | 人工分錄 / 辨識舊句 | ${g11.segments.map((s) => s.content).join(' / ')} | ${g11Ok ? '通過' : '失敗'} |');
  g11.dispose();

  final f26 = decideSpeechCommit(
    segments: [
      SpeechSegment(
        id: '1',
        content: '開著的片語',
        createdAt: DateTime(2026),
        sessionId: 'C1',
        source: 'chrome',
        eventId: 'C1:1:1',
      ),
    ],
    incoming: const IncomingSpeechEvent(
      text: '開著的片語句尾延伸',
      sessionId: 'C1',
      source: 'chrome',
      eventId: 'C1:1:1',
      reliableUpdate: true,
    ),
  );
  final f26Ok = f26.action == SpeechCommitAction.update;
  if (f26Ok) pass++;
  buf.writeln('| F26 | update | ${f26.action.name} | 決策模組 | 決策模組 | ${f26Ok ? '通過' : '失敗'} |');

  buf
    ..writeln()
    ..writeln('決策與寫入通過：$pass')
    ..writeln();
}

Future<void> _runCompat(StringBuffer buf) async {
  buf
    ..writeln('## 相容性')
    ..writeln()
    ..writeln('| 編號 | 結果 | 說明 |')
    ..writeln('|---|---|---|');

  final old = SpeechSegment.fromJson({
    'id': '1',
    'content': '舊段落',
    'createdAt': '2026-12-20T00:00:00.000',
  });
  final f19load = old.eventId == null && old.content == '舊段落';
  buf.writeln('| F19 舊 JSON | ${f19load ? '通過' : '失敗'} | eventId=${old.eventId} |');

  final fresh = SpeechSegment(
    id: '2',
    content: '新段落',
    createdAt: DateTime(2026, 12, 20),
    sessionId: 'S1',
    source: 'whisper',
    eventId: 'S1:0',
    eventRevision: 2,
    userEdited: true,
    asrText: '不應再寫出',
  );
  final round = SpeechSegment.fromJson(fresh.toJson());
  final f18 = round.eventId == 'S1:0' && round.eventRevision == 2 && round.userEdited && !fresh.toJson().containsKey('asrText');
  buf.writeln('| F18 JSON | ${f18 ? '通過' : '失敗'} | ${fresh.toJson()} |');

  final formattedSame = applyFormattedTranscript(
    oldSegments: [
      SpeechSegment(id: 'a', content: '第一段', createdAt: DateTime(2026), sessionId: 'S1', source: 'whisper', eventId: 'S1:0'),
      SpeechSegment(id: 'b', content: '第二段', createdAt: DateTime(2026), sessionId: 'S1', source: 'whisper', eventId: 'S1:1'),
    ],
    blocks: const [],
    formattedText: '第一段。\n\n第二段。',
  );
  final formattedMerged = applyFormattedTranscript(
    oldSegments: [
      SpeechSegment(id: 'a', content: '第一段', createdAt: DateTime(2026), eventId: 'S1:0'),
      SpeechSegment(id: 'b', content: '第二段', createdAt: DateTime(2026), eventId: 'S1:1'),
    ],
    blocks: const [],
    formattedText: '第一段與第二段合併。',
  );
  buf.writeln('| F20 段數不變 | ${formattedSame.segments.every((s) => s.eventId != null) ? '通過' : '失敗'} | ${formattedSame.segments.map((s) => s.eventId).join(',')} |');
  buf.writeln('| F20 段數改變 | ${formattedMerged.segments.every((s) => s.eventId == null) ? '通過' : '失敗'} | 合併後不保留原事件編號 |');

  final vm = EditorViewModel(apiService: ApiService());
  vm.startDraft();
  vm.addSpeechSegment('一段文字', '一段文字', sessionId: 'S1', source: 'whisper', eventId: 'S1:0');
  vm.replaceSegmentRun(0, 1, '第一段\n\n第二段');
  final split = vm.segments.length == 2;
  vm.undo();
  final undone = vm.segments.length == 1 && vm.segments.first.content == '一段文字';
  vm.redo();
  final redone = vm.segments.length == 2;
  buf.writeln('| F21 分段復原重做 | ${split && undone && redone ? '通過' : '失敗'} | split=$split undo=$undone redo=$redone |');
  vm.dispose();

  final store = ChapterContentStore.instance;
  await store.ensureLoaded();
  store.save(
    Chapter(
      id: 'v3-anchor',
      courseName: 'anchor',
      lastUpdated: DateTime(2026, 12, 20),
      segments: [
        SpeechSegment(id: '1', content: '第一段', createdAt: DateTime(2026), sessionId: 'S1', source: 'whisper', eventId: 'S1:0', eventRevision: 1),
        SpeechSegment(id: '2', content: '第二段', createdAt: DateTime(2026), sessionId: 'S1', source: 'whisper', eventId: 'S1:1'),
      ],
      blocks: [
        NoteBlock(id: 'slide', type: NoteBlockType.link, content: 'slide://anchor', createdAt: DateTime(2026), insertAfterSegmentCount: 1),
      ],
    ),
  );
  final anchorVm = EditorViewModel(apiService: ApiService());
  await anchorVm.loadChapter('v3-anchor', 'anchor');
  final f16 = anchorVm.addSpeechSegment('第一段已更新', '第一段已更新', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', eventRevision: 2);
  final f16Ok = f16 == SpeechCommitAction.update && anchorVm.segments.first.content == '第一段已更新' && anchorVm.segments.last.content == '第二段';
  final f17Ok = anchorVm.blocks.single.insertAfterSegmentCount == 1;
  buf.writeln('| F16 更新非最後一段 | ${f16Ok ? '通過' : '失敗'} | ${f16.name} |');
  buf.writeln('| F17 錨點 | ${f17Ok ? '通過' : '失敗'} | ${anchorVm.blocks.single.insertAfterSegmentCount} |');
  anchorVm.dispose();

  store.save(
    Chapter(
      id: 'v3-anchor-g',
      courseName: 'anchor',
      lastUpdated: DateTime(2026, 12, 20),
      segments: [
        SpeechSegment(id: '1', content: '第一段', createdAt: DateTime(2026), sessionId: 'A1', source: 'whisper', eventId: 'A1:0', eventRevision: 1),
        SpeechSegment(id: '2', content: '第二段', createdAt: DateTime(2026), sessionId: 'A1', source: 'whisper', eventId: 'A1:1'),
      ],
      blocks: [
        NoteBlock(id: 'slide', type: NoteBlockType.link, content: 'slide://anchor', createdAt: DateTime(2026), insertAfterSegmentCount: 1),
      ],
    ),
  );
  final g12 = EditorViewModel(apiService: ApiService());
  await g12.loadChapter('v3-anchor-g', 'anchor');
  final g12Action = g12.addSpeechSegment('第一段已更新', '第一段已更新', sessionId: 'A1', source: 'whisper', eventId: 'A1:0', eventRevision: 2);
  final g12Ok = g12Action == SpeechCommitAction.update && g12.blocks.single.insertAfterSegmentCount == 1;
  buf.writeln('| G12 錨點 | ${g12Ok ? '通過' : '失敗'} | ${g12Action.name} |');
  g12.dispose();
  buf.writeln();

  buf
    ..writeln('## 補列決策案例')
    ..writeln()
    ..writeln('| 編號 | 預期決策 | 實際決策 | 預期段落 | 實際段落 | 結果 |')
    ..writeln('|---|---|---|---|---|---|');

  final f16vm = EditorViewModel(apiService: ApiService());
  f16vm.startDraft();
  f16vm.addSpeechSegment('第一段', '第一段', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', eventRevision: 1);
  f16vm.addSpeechSegment('第二段', '第二段', sessionId: 'S1', source: 'whisper', eventId: 'S1:1');
  final f16Action = f16vm.addSpeechSegment('第一段已更新', '第一段已更新', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', eventRevision: 2);
  final f16Texts = f16vm.segments.map((s) => s.content).toList();
  final f16DecisionOk = f16Action == SpeechCommitAction.update && _same(f16Texts, ['第一段已更新', '第二段']);
  buf.writeln('| F16 | update | ${f16Action.name} | 第一段已更新 / 第二段 | ${f16Texts.join(' / ')} | ${f16DecisionOk ? '通過' : '失敗'} |');
  f16vm.dispose();

  final f17vm = EditorViewModel(apiService: ApiService());
  f17vm.startDraft();
  f17vm.addSpeechSegment('第一段', '第一段', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', eventRevision: 1);
  f17vm.addSpeechSegment('第二段', '第二段', sessionId: 'S1', source: 'whisper', eventId: 'S1:1');
  final f17Action = f17vm.addSpeechSegment('第一段已更新', '第一段已更新', sessionId: 'S1', source: 'whisper', eventId: 'S1:0', eventRevision: 2);
  final f17DecisionOk = f17Action == SpeechCommitAction.update && f17vm.segments.first.content == '第一段已更新';
  buf.writeln('| F17 | update | ${f17Action.name} | 第一段已更新 / 第二段 | ${f17vm.segments.map((s) => s.content).join(' / ')} | ${f17DecisionOk ? '通過' : '失敗'} |');
  f17vm.dispose();

  store.save(
    Chapter(
      id: 'v3-f19',
      courseName: 'legacy',
      lastUpdated: DateTime(2026, 12, 20),
      segments: [
        SpeechSegment.fromJson({
          'id': 'legacy-1',
          'content': '舊段落',
          'createdAt': '2026-12-20T00:00:00.000',
        }),
      ],
    ),
  );
  final f19vm = EditorViewModel(apiService: ApiService());
  await f19vm.loadChapter('v3-f19', 'legacy');
  final f19Action = f19vm.addSpeechSegment('新文字', '新文字');
  final f19Texts = f19vm.segments.map((s) => s.content).toList();
  final f19Ok = f19Action == SpeechCommitAction.preserveConflict && _same(f19Texts, ['舊段落', '新文字']);
  buf.writeln('| F19 | preserveConflict | ${f19Action.name} | 舊段落 / 新文字 | ${f19Texts.join(' / ')} | ${f19Ok ? '通過' : '失敗'} |');
  f19vm.dispose();

  final g12vm = EditorViewModel(apiService: ApiService());
  g12vm.startDraft();
  g12vm.addSpeechSegment('第一段', '第一段', sessionId: 'A1', source: 'whisper', eventId: 'A1:0', eventRevision: 1);
  g12vm.addSpeechSegment('第二段', '第二段', sessionId: 'A1', source: 'whisper', eventId: 'A1:1');
  final g12Decision = g12vm.addSpeechSegment('第一段已更新', '第一段已更新', sessionId: 'A1', source: 'whisper', eventId: 'A1:0', eventRevision: 2);
  final g12Texts = g12vm.segments.map((s) => s.content).toList();
  final g12DecisionOk = g12Decision == SpeechCommitAction.update && _same(g12Texts, ['第一段已更新', '第二段']);
  buf.writeln('| G12 | update | ${g12Decision.name} | 第一段已更新 / 第二段 | ${g12Texts.join(' / ')} | ${g12DecisionOk ? '通過' : '失敗'} |');
  g12vm.dispose();
  buf.writeln();
}

void _runChrome(StringBuffer buf) {
  buf
    ..writeln('## Chrome 回呼')
    ..writeln()
    ..writeln('走正式 `_onChromeResult`、停頓定稿、重啟與停止入口。不是麥克風實測。')
    ..writeln()
    ..writeln('| 編號 | 實際段落 | 說明 |')
    ..writeln('|---|---|---|');

  String run(void Function(SpeechRecordingService service) body) {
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
    service.beginChromeSessionForTest();
    body(service);
    final text = vm.segments.map((s) => s.content).join(' / ');
    service.dispose();
    vm.dispose();
    return text;
  }

  final c01 = run((s) {
    s.handleChromeResultForTest('我們先看第一個例子');
    s.flushChromePauseForTest();
    s.handleChromeResultForTest('我們先看第二個例子');
    s.flushChromePauseForTest();
  });
  buf.writeln('| C01 | $c01 | 預期兩句都保留 |');

  final c02 = run((s) {
    s.handleChromeResultForTest('死結有四個條件');
    s.flushChromePauseForTest();
    s.handleChromeResultForTest('死結有五個條件');
    s.flushChromePauseForTest();
  });
  buf.writeln('| C02 | $c02 | 預期兩句都保留 |');

  final c03 = run((s) {
    s.handleChromeResultForTest('死結可以預防');
    s.flushChromePauseForTest();
    s.handleChromeResultForTest('死結不可以預防');
    s.flushChromePauseForTest();
  });
  buf.writeln('| C03 | $c03 | 預期兩句都保留 |');

  final previewVm = EditorViewModel(apiService: ApiService());
  previewVm.startDraft();
  String preview = '';
  final previewService = SpeechRecordingService(
    onTextUpdated: (text) => preview = text,
    onStatusChanged: (_) {},
    onSegmentCommitted: (content, fullContext, {replaceLast = false, dropBefore = 0, audioStart, audioEnd, sessionId, source, eventId, eventRevision, isFinal = true}) {
      previewVm.addSpeechSegment(content, fullContext, sessionId: sessionId, source: source, eventId: eventId, isFinal: isFinal);
    },
  );
  previewService.beginChromeSessionForTest();
  previewService.handleChromeResultForTest('作業系統的死結有');
  previewService.handleChromeResultForTest('作業系統的死結有四個');
  buf.writeln('| C04 | ${previewVm.segments.map((s) => s.content).join(' / ')} | 預覽=$preview；提交前筆記應為空 |');
  previewService.dispose();
  previewVm.dispose();

  final c05 = run((s) {
    s.handleChromeResultForTest('死結有四個條件');
    s.handleChromeResultForTest('死結有四個條件');
    s.flushChromePauseForTest();
  });
  buf.writeln('| C05 | $c05 | 同一句回呼重送後停頓提交 |');

  final c06 = run((s) {
    s.handleChromeResultForTest('請記住互斥');
    s.flushChromePauseForTest();
    s.restartChromeListenForTest();
    s.handleChromeResultForTest('請記住互斥');
    s.flushChromePauseForTest();
  });
  buf.writeln('| C06 | $c06 | 重啟前後相同文字；若只留一段，列為無法區分重送與刻意重複 |');

  final shortLong = '這是一段沒有句讀而且長度超過硬切上限的課堂說明文字用來確認長句被切斷之後碎片仍會保留下來繼續往後寫';
  final c07Short = run((s) {
    s.handleChromeResultForTest(shortLong);
    s.flushChromePauseForTest();
  });
  buf.writeln('| C07 原測試字串 | $c07Short | 長度 ${shortLong.length}；VM 硬切門檻 80，這串未達硬切 |');

  final long = '這是一段沒有句讀而且長度確實超過硬切上限的課堂說明文字用來確認長句被切斷之後碎片仍會保留下來並且繼續往後寫下去直到超過門檻為止再補上一段沒有標點的說明文字讓長度超過八十個字';
  final c07 = run((s) {
    s.handleChromeResultForTest(long);
    s.flushChromePauseForTest();
  });
  buf.writeln('| C07 | $c07 | 長句切斷；長度 ${long.length} |');

  String? firstEvent;
  String? secondEvent;
  final restartVm = EditorViewModel(apiService: ApiService());
  restartVm.startDraft();
  final restartService = SpeechRecordingService(
    onTextUpdated: (_) {},
    onStatusChanged: (_) {},
    onSegmentCommitted: (content, fullContext, {replaceLast = false, dropBefore = 0, audioStart, audioEnd, sessionId, source, eventId, eventRevision, isFinal = true}) {
      firstEvent ??= eventId;
      if (firstEvent != eventId) secondEvent = eventId;
      restartVm.addSpeechSegment(content, fullContext, sessionId: sessionId, source: source, eventId: eventId, isFinal: isFinal);
    },
  );
  restartService.beginChromeSessionForTest();
  restartService.handleChromeResultForTest('重啟前的句子');
  restartService.flushChromePauseForTest();
  restartService.restartChromeListenForTest();
  restartService.handleChromeResultForTest('重啟後的句子');
  restartService.flushChromePauseForTest();
  buf.writeln('| C08 | ${restartVm.segments.map((s) => s.content).join(' / ')} | 事件 $firstEvent -> $secondEvent |');
  restartService.dispose();
  restartVm.dispose();

  final c09 = run((s) {
    s.handleChromeResultForTest('停止前尚未提交的文字');
    s.stopChromeForTest();
  });
  buf.writeln('| C09 | $c09 | 停止時提交預覽 |');
  buf.writeln();
}

bool _same(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
