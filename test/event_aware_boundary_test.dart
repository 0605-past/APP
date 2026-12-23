import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/models/chapter.dart';
import 'package:intellect_archive_app/models/chat_source.dart';
import 'package:intellect_archive_app/models/note_block.dart';
import 'package:intellect_archive_app/models/speech_segment.dart';
import 'package:intellect_archive_app/services/account_session.dart';
import 'package:intellect_archive_app/services/api_service.dart';
import 'package:intellect_archive_app/services/chapter_content_store.dart';
import 'package:intellect_archive_app/services/chapter_sync_state_store.dart';
import 'package:intellect_archive_app/services/speech_recording_service.dart';
import 'package:intellect_archive_app/utils/chat_source_resolver.dart';
import 'package:intellect_archive_app/utils/transcript_formatter.dart';
import 'package:intellect_archive_app/viewmodels/editor_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out =
    r'C:\Users\cwps1\AppData\Local\Cursor\AgentStores\cursor_agent_stores\bc-78bcf173-c4b6-4766-b44c-23454565f61e\files\docs\batch3-eval\event-aware-boundary-raw-output.md';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('record boundary audit', () async {
    SharedPreferences.setMockInitialValues({});
    AccountSession.instance.bind('event-aware-test');
    await ChapterContentStore.instance.bindUser('event-aware-test');
    await ChapterSyncStateStore.instance.bindUser('event-aware-test');
    final buf = StringBuffer()
      ..writeln('# 事件感知邊界查核原始輸出')
      ..writeln()
      ..writeln('執行時間：${DateTime.now().toIso8601String()}')
      ..writeln();

    _auditFormat(buf);
    _auditChromePrefix(buf);
    await _auditDeleteResend(buf);
    await _auditAnchorAndSource(buf);

    File(_out).writeAsStringSync(buf.toString());
  });
}

SpeechSegment _seg(String id, String text, String eventId) {
  return SpeechSegment(
    id: id,
    content: text,
    createdAt: DateTime(2026),
    sessionId: 'S1',
    source: 'whisper',
    eventId: eventId,
  );
}

void _auditFormat(StringBuffer buf) {
  buf.writeln('## AI 排版');
  buf.writeln();

  final redistributed = applyFormattedTranscript(
    oldSegments: [_seg('a', '甲句', 'S1:0'), _seg('b', '乙句', 'S1:1')],
    blocks: const [],
    formattedText: '乙句。\n\n甲句。',
  );
  buf.writeln(
    '- 內容對調後事件：${redistributed.segments.map((s) => '${s.content}/${s.eventId}').join('；')}',
  );

  final mergedSplit = applyFormattedTranscript(
    oldSegments: [_seg('a', '前半', 'S1:0'), _seg('b', '後半', 'S1:1')],
    blocks: const [],
    formattedText: '前半後半。\n\n補充。',
  );
  buf.writeln(
    '- 合併後再拆成兩段的事件：${mergedSplit.segments.map((s) => '${s.content}/${s.eventId}').join('；')}',
  );

  final reordered = applyFormattedTranscript(
    oldSegments: [
      _seg('a', '第一', 'S1:0'),
      _seg('b', '第二', 'S1:1'),
      _seg('c', '第三', 'S1:2'),
    ],
    blocks: const [],
    formattedText: '第三。\n\n第一。\n\n第二。',
  );
  buf.writeln(
    '- 順序改變後事件：${reordered.segments.map((s) => '${s.content}/${s.eventId}').join('；')}',
  );

  final formatted = applyFormattedTranscript(
    oldSegments: [_seg('a', '原始辨識', 'S1:0')],
    blocks: const [],
    formattedText: '排版後的句子。',
  );
  final formatVm = EditorViewModel(apiService: ApiService());
  formatVm.startDraft();
  formatVm.addSpeechSegment(
    '原始辨識',
    '原始辨識',
    sessionId: 'S1',
    source: 'whisper',
    eventId: 'S1:0',
  );
  formatVm.applyFormattedTranscriptForTest('排版後的句子。');
  final formatAction = formatVm.addSpeechSegment(
    '原始辨識',
    '原始辨識',
    sessionId: 'S1',
    source: 'whisper',
    eventId: 'S1:0',
  );
  buf.writeln(
    '- 排版後收到舊事件重送：決策 ${formatAction.name}，排版段事件 ${formatted.segments.single.eventId}，筆記 ${formatVm.segments.map((s) => s.content).join(' / ')}',
  );
  formatVm.dispose();
  buf.writeln();
}

void _auditChromePrefix(StringBuffer buf) {
  buf.writeln('## Chrome 完全相同前綴');
  buf.writeln();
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
        isFinal: isFinal,
      );
    },
  );
  service.beginChromeSessionForTest();
  service.handleChromeResultForTest('這是第一個例子');
  service.flushChromePauseForTest();
  service.handleChromeResultForTest('這是第一個例子的解法');
  service.flushChromePauseForTest();
  buf.writeln('- 實際段落：${vm.segments.map((s) => s.content).join(' / ')}');
  service.dispose();
  vm.dispose();
  buf.writeln();
}

Future<void> _auditDeleteResend(StringBuffer buf) async {
  buf.writeln('## 人工刪除後舊事件重送');
  buf.writeln();
  final vm = EditorViewModel(apiService: ApiService());
  vm.startDraft();
  vm.addSpeechSegment(
    '即將刪除的句子',
    '即將刪除的句子',
    sessionId: 'S1',
    source: 'whisper',
    eventId: 'S1:0',
  );
  vm.replaceSegmentRun(0, 1, '');
  final action = vm.addSpeechSegment(
    '即將刪除的句子',
    '即將刪除的句子',
    sessionId: 'S1',
    source: 'whisper',
    eventId: 'S1:0',
  );
  buf.writeln(
    '- 刪除後重送決策 ${action.name}，筆記：${vm.segments.map((s) => s.content).join(' / ')}',
  );
  vm.dispose();
  buf.writeln();
}

Future<void> _auditAnchorAndSource(StringBuffer buf) async {
  buf.writeln('## 衝突新增後的錨點與問答索引');
  buf.writeln();
  final store = ChapterContentStore.instance;
  await store.ensureLoaded();
  store.save(
    Chapter(
      id: 'boundary-anchor',
      courseName: 'anchor',
      lastUpdated: DateTime(2026, 12, 21),
      segments: [
        _seg('1', '第一段', 'S1:0'),
        _seg('2', '第二段', 'S1:1'),
      ],
      blocks: [
        NoteBlock(
          id: 'slide',
          type: NoteBlockType.link,
          content: 'slide://anchor',
          createdAt: DateTime(2026),
          insertAfterSegmentCount: 1,
        ),
      ],
    ),
  );
  final vm = EditorViewModel(apiService: ApiService());
  await vm.loadChapter('boundary-anchor', 'anchor');
  final action = vm.addSpeechSegment(
    '衝突新句',
    '衝突新句',
    sessionId: 'S1',
    source: 'whisper',
    eventId: 'S1:0',
  );
  final source = resolveChatSource(
    const ChatSource(
      type: 'segment',
      label: '第 1 段',
      segmentIndex: 0,
      snippet: '第一段',
    ),
    vm.segments,
    vm.blocks,
  );
  buf.writeln('- 衝突決策 ${action.name}');
  buf.writeln('- 段落：${vm.segments.map((s) => s.content).join(' / ')}');
  buf.writeln('- 錨點 insertAfterSegmentCount=${vm.blocks.single.insertAfterSegmentCount}');
  buf.writeln('- 第 1 段來源解析：${source?.cacheKey}');
  vm.dispose();

  store.save(
    Chapter(
      id: 'boundary-anchor-end',
      courseName: 'anchor',
      lastUpdated: DateTime(2026, 12, 21),
      segments: [
        _seg('1', '第一段', 'S1:0'),
        _seg('2', '第二段', 'S1:1'),
      ],
      blocks: [
        NoteBlock(
          id: 'slide-end',
          type: NoteBlockType.link,
          content: 'slide://end',
          createdAt: DateTime(2026),
          insertAfterSegmentCount: 2,
        ),
      ],
    ),
  );
  final endVm = EditorViewModel(apiService: ApiService());
  await endVm.loadChapter('boundary-anchor-end', 'anchor');
  final endAction = endVm.addSpeechSegment(
    '衝突新句',
    '衝突新句',
    sessionId: 'S1',
    source: 'whisper',
    eventId: 'S1:0',
  );
  buf.writeln('- 尾端錨點衝突決策 ${endAction.name}');
  buf.writeln('- 尾端錨點段落：${endVm.segments.map((s) => s.content).join(' / ')}');
  buf.writeln(
    '- 尾端錨點 insertAfterSegmentCount=${endVm.blocks.single.insertAfterSegmentCount}，段落數=${endVm.segments.length}',
  );
  endVm.dispose();
  buf.writeln();
}
