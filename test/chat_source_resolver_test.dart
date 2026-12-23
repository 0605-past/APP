import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/models/chat_source.dart';
import 'package:intellect_archive_app/models/note_anchor.dart';
import 'package:intellect_archive_app/models/note_block.dart';
import 'package:intellect_archive_app/models/speech_segment.dart';
import 'package:intellect_archive_app/utils/chat_source_resolver.dart';

SpeechSegment _seg(String id, String content) => SpeechSegment(
      id: id,
      content: content,
      createdAt: DateTime(2026, 12, 23),
    );

NoteBlock _image(String id, String ocr) => NoteBlock(
      id: id,
      type: NoteBlockType.image,
      content: '',
      name: '$id.png',
      extractedText: ocr,
      createdAt: DateTime(2026, 12, 23),
    );

void main() {
  final segments = [
    _seg('seg-a', '死結是指兩個以上的行程互相等待對方釋放資源'),
    _seg('seg-b', '第一個條件是互斥也就是資源一次只能給一個行程使用'),
    _seg('seg-c', '銀行家演算法會判斷分配之後系統是不是還在安全狀態'),
  ];
  final blocks = [
    _image('img-1', '死結的四個必要條件整理：互斥、持有並等待、不可搶占、循環等待'),
  ];

  test('正確 segment_id 搭配逐字摘錄可定位', () {
    final result = verifyChatSource(
      const ChatSource(
        type: 'segment',
        label: '第1段',
        segmentId: 'seg-a',
        snippet: '兩個以上的行程互相等待',
      ),
      segments,
      blocks,
    );
    expect(result.status, SourceVerifyStatus.verified);
    expect(result.anchor?.segmentIndex, 0);
  });

  test('正確 block_id 搭配 OCR 逐字摘錄可定位', () {
    final result = verifyChatSource(
      const ChatSource(
        type: 'image',
        label: '第1張投影片',
        blockId: 'img-1',
        snippet: '四個必要條件整理',
      ),
      segments,
      blocks,
    );
    expect(result.status, SourceVerifyStatus.verified);
    expect(result.anchor?.blockId, 'img-1');
  });

  test('只有合法索引或標籤、沒有摘錄，不得採用', () {
    final kept = enrichChatSources(
      const [
        ChatSource(type: 'segment', label: '第1段', segmentIndex: 0),
      ],
      segments,
      blocks,
    );
    expect(kept, isEmpty);
  });

  test('不存在的來源 ID 且摘錄無法唯一命中時過濾', () {
    final result = verifyChatSource(
      const ChatSource(
        type: 'segment',
        label: '第9段',
        segmentId: 'missing',
        snippet: '這段文字不在筆記裡',
      ),
      segments,
      blocks,
    );
    expect(result.accepted, isFalse);
  });

  test('正確 ID 搭配錯誤摘錄不得定位', () {
    final result = verifyChatSource(
      const ChatSource(
        type: 'segment',
        label: '第1段',
        segmentId: 'seg-a',
        snippet: '這是一段被改寫的摘錄內容',
      ),
      segments,
      blocks,
    );
    expect(result.accepted, isFalse);
  });

  test('錯誤 ID 搭配唯一正確摘錄可重新定位', () {
    final result = verifyChatSource(
      const ChatSource(
        type: 'segment',
        label: '第1段',
        segmentId: 'seg-a',
        snippet: '銀行家演算法會判斷分配之後',
      ),
      segments,
      blocks,
    );
    expect(result.status, SourceVerifyStatus.relocated);
    expect(result.source?.segmentId, 'seg-c');
  });

  test('改寫摘錄不得猜測定位', () {
    final result = verifyChatSource(
      const ChatSource(
        type: 'segment',
        label: '第1段',
        segmentId: 'seg-a',
        snippet: '老師提到的重點觀念',
      ),
      segments,
      blocks,
    );
    expect(result.accepted, isFalse);
  });

  test('過短摘錄不得確認', () {
    final result = verifyChatSource(
      const ChatSource(
        type: 'segment',
        label: '第1段',
        segmentId: 'seg-a',
        snippet: '死結',
      ),
      segments,
      blocks,
    );
    expect(result.accepted, isFalse);
  });

  test('重複摘錄無法區分時不得猜測', () {
    final dup = [
      _seg('d1', '這是一段重複出現的課堂說明文字'),
      _seg('d2', '這是一段重複出現的課堂說明文字'),
    ];
    final result = verifyChatSource(
      const ChatSource(
        type: 'segment',
        label: '逐字稿',
        snippet: '重複出現的課堂說明',
      ),
      dup,
      const [],
    );
    expect(result.status, SourceVerifyStatus.unconfirmed);
  });

  test('已刪除段落的舊 ID 不得跳到其他段', () {
    final remaining = [segments[1], segments[2]];
    final result = verifyChatSource(
      const ChatSource(
        type: 'segment',
        label: '第1段',
        segmentId: 'seg-a',
        snippet: '兩個以上的行程互相等待',
      ),
      remaining,
      blocks,
    );
    expect(result.accepted, isFalse);
  });

  test('排版後舊索引不得誤跳，唯一摘錄可重定位到新 ID', () {
    final reformatted = [
      _seg('new-1', '死結是指兩個以上的行程互相等待對方釋放資源，並造成系統停擺'),
      _seg('new-2', '銀行家演算法會判斷分配之後系統是不是還在安全狀態'),
    ];
    final oldIndex = resolveChatSource(
      const ChatSource(
        type: 'segment',
        label: '第1段',
        segmentIndex: 0,
      ),
      reformatted,
      blocks,
    );
    expect(oldIndex, isNull);

    final relocated = verifyChatSource(
      const ChatSource(
        type: 'segment',
        label: '舊第1段',
        segmentId: 'seg-a',
        snippet: '兩個以上的行程互相等待',
      ),
      reformatted,
      blocks,
    );
    expect(relocated.status, SourceVerifyStatus.relocated);
    expect(relocated.source?.segmentId, 'new-1');
  });

  test('來源定位通過不代表回答被引用支持', () {
    final result = verifyChatSource(
      const ChatSource(
        type: 'segment',
        label: '第1段',
        segmentId: 'seg-a',
        snippet: '兩個以上的行程互相等待',
      ),
      segments,
      blocks,
    );
    expect(result.accepted, isTrue);
    const answer = '今天天氣很好，這句回答沒有使用課堂內容。';
    expect(answer.contains('互相等待'), isFalse);
  });

  test('原有模擬案例與新案例統計不得靠拒絕全部來源取勝', () {
    final rng = Random(404);
    final pool = [
      '今天我們要講作業系統裡面的死結問題',
      '死結是指兩個以上的行程互相等待對方釋放資源',
      '所以大家要先記得死結發生的四個必要條件',
      '第一個條件是互斥也就是資源一次只能給一個行程使用',
      '第二個條件是持有並等待',
      '意思是行程已經拿到一些資源但還在等其他資源',
      '第三個條件是不可搶占',
      '資源只能由持有它的行程自己釋放',
      '第四個條件是循環等待',
      '這四個條件同時成立才可能發生死結',
    ];

    var valid = 0;
    var validCorrect = 0;
    var validRejected = 0;
    var invalid = 0;
    var invalidFiltered = 0;
    var wrong = 0;
    var unconfirmed = 0;
    var total = 0;

    void tally({
      required ChatSource src,
      required List<SpeechSegment> segs,
      required List<NoteBlock> blks,
      required bool isValidCase,
      int? segTruth,
      String? blockTruth,
    }) {
      total++;
      final result = verifyChatSource(src, segs, blks);
      if (!result.accepted) {
        unconfirmed++;
        if (isValidCase) {
          valid++;
          validRejected++;
        } else {
          invalid++;
          invalidFiltered++;
        }
        return;
      }
      final ok = segTruth != null
          ? result.anchor?.kind == NoteAnchorKind.segment &&
              result.anchor?.segmentIndex == segTruth
          : result.anchor?.kind == NoteAnchorKind.block &&
              result.anchor?.blockId == blockTruth;
      if (isValidCase) {
        valid++;
        if (ok) {
          validCorrect++;
        } else {
          wrong++;
        }
      } else {
        invalid++;
        if (!ok) {
          wrong++;
        }
      }
    }

    for (var c = 0; c < 30; c++) {
      final n = 10;
      final start = rng.nextInt(pool.length);
      final segs = [
        for (var k = 0; k < n; k++)
          _seg('s$c-$k', pool[(start + k) % pool.length]),
      ];
      final blks = [
        _image('img$c-0', '死結的四個必要條件整理：互斥、持有並等待、不可搶占、循環等待'),
      ];
      for (var t = 0; t < n; t++) {
        final text = segs[t].content;
        final snippet = text.substring(0, min(8, text.length));
        tally(
          src: ChatSource(
            type: 'segment',
            label: '第${t + 1}段',
            segmentId: segs[t].id,
            snippet: snippet,
          ),
          segs: segs,
          blks: blks,
          isValidCase: true,
          segTruth: t,
        );
        tally(
          src: ChatSource(
            type: 'segment',
            label: '第${t + 1}段',
            segmentIndex: t,
          ),
          segs: segs,
          blks: blks,
          isValidCase: false,
          segTruth: t,
        );
        final wrongIdx = (t + 1) % n;
        tally(
          src: ChatSource(
            type: 'segment',
            label: '第${wrongIdx + 1}段',
            segmentId: segs[wrongIdx].id,
            snippet: snippet,
          ),
          segs: segs,
          blks: blks,
          isValidCase: true,
          segTruth: t,
        );
        tally(
          src: ChatSource(
            type: 'segment',
            label: '第${wrongIdx + 1}段',
            segmentId: segs[wrongIdx].id,
            snippet: '老師提到的重點觀念',
          ),
          segs: segs,
          blks: blks,
          isValidCase: false,
          segTruth: t,
        );
      }
      tally(
        src: ChatSource(
          type: 'image',
          label: '第1張投影片',
          blockId: blks.first.id,
          snippet: '四個必要條件整理',
        ),
        segs: segs,
        blks: blks,
        isValidCase: true,
        blockTruth: blks.first.id,
      );
      tally(
        src: const ChatSource(type: 'image', label: '第7張投影片'),
        segs: segs,
        blks: blks,
        isValidCase: false,
        blockTruth: '-',
      );
    }

    expect(validCorrect, greaterThan(0));
    expect(validCorrect / valid, greaterThan(0.9));
    expect(validRejected / valid, lessThan(0.1));
    expect(invalidFiltered / invalid, greaterThan(0.9));
    expect(wrong, 0);
    expect(unconfirmed, greaterThan(0));
    expect(total, valid + invalid);
  });
}
