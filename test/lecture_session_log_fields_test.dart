import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/models/lecture_session_log.dart';

const _out =
    r'C:\Users\cwps1\AppData\Local\Cursor\AgentStores\cursor_agent_stores\bc-78bcf173-c4b6-4766-b44c-23454565f61e\files\docs\batch3-eval\lecture-session-log-sample.json';

void main() {
  test('diagnostic json contains experiment fields', () {
    final log = LectureSessionLog()..begin();
    log.onLiveText('死結有四個');
    log.onCommit('死結有四個條件');
    log.addTrace('commit', '死結有四個條件');
    final json = log.toJson(
      courseName: '實驗課',
      chapterName: '空白測試章節',
      audioFile: 'lecture_空白測試章節_sample.webm',
      audioMime: 'audio/webm',
      audioDurationMs: 1200,
    );
    File(_out).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(json));

    expect(json.keys, containsAll([
      'version',
      'course',
      'chapter',
      'startedAt',
      'audioFile',
      'audioMime',
      'audioDurationMs',
      'timestampNote',
      'entries',
      'trace',
    ]));
    final entry = (json['entries'] as List).single as Map;
    expect(entry.keys, containsAll(['index', 'startMs', 'committedMs', 'text', 'revisions']));
    expect(json['timestampNote'], contains('即時預覽文字首次出現'));
    expect(json.containsKey('speaker'), isFalse);
    expect(json.containsKey('engine'), isFalse);
  });
}
