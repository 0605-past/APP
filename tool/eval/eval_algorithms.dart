// 核心演算法離線量化評估（論文 5.3 節）
// 執行：dart run tool/eval/eval_algorithms.dart
// 所有亂數使用固定種子，結果可重現。

import 'dart:io';
import 'dart:math';

import 'package:intellect_archive_app/models/chapter.dart';
import 'package:intellect_archive_app/models/chat_source.dart';
import 'package:intellect_archive_app/models/note_anchor.dart';
import 'package:intellect_archive_app/models/note_block.dart';
import 'package:intellect_archive_app/models/speech_segment.dart';
import 'package:intellect_archive_app/utils/chapter_content_merge.dart';
import 'package:intellect_archive_app/utils/chat_source_resolver.dart';
import 'package:intellect_archive_app/utils/stt_term_correction.dart';
import 'package:intellect_archive_app/utils/text_dedupe.dart';
import 'package:intellect_archive_app/utils/transcript_formatter.dart';

import 'corpus.dart';

final out = StringBuffer();
void emit(String line) {
  stdout.writeln(line);
  out.writeln(line);
}

String pct(num a, num b) => b == 0 ? '-' : '${(a / b * 100).toStringAsFixed(1)}%';

/// 以同音字隨機替換 n 個中文字
String substituteHomophones(String s, int n, Random rng) {
  final chars = s.split('');
  final candidates = <int>[
    for (var i = 0; i < chars.length; i++)
      if (homophones.containsKey(chars[i])) i,
  ]..shuffle(rng);
  for (final i in candidates.take(n)) {
    final alts = homophones[chars[i]]!;
    chars[i] = alts[rng.nextInt(alts.length)];
  }
  return chars.join();
}

int countSubstitutable(String s) =>
    s.split('').where(homophones.containsKey).length;

// ───────────────────────── 實驗一：語音段落去重 ─────────────────────────
void experimentDedupe() {
  emit('\n## 實驗一：語音段落去重與修正判斷\n');
  final rng = Random(101);
  final all = [...osCorpus, ...netCorpus];

  final cases = <({String type, bool positive, String a, String b})>[];
  for (final course in [osCorpus, netCorpus]) {
    for (var i = 0; i < course.length; i++) {
      final s = course[i];
      cases.add((type: 'P1 完全重送', positive: true, a: s, b: s));
      if (countSubstitutable(s) >= 1) {
        cases.add((type: 'P2 同音替換 1 字', positive: true, a: s, b: substituteHomophones(s, 1, rng)));
      }
      if (countSubstitutable(s) >= 2) {
        cases.add((type: 'P3 同音替換 2 字', positive: true, a: s, b: substituteHomophones(s, 2, rng)));
      }
      final cut = 2 + rng.nextInt(max(1, min(4, s.length ~/ 4)));
      cases.add((type: 'P4 句尾截斷', positive: true, a: s, b: s.substring(0, s.length - cut)));
      if (i + 1 < course.length) {
        final next = course[i + 1];
        final ext = 2 + rng.nextInt(3);
        cases.add((type: 'P5 句尾延伸', positive: true, a: s, b: s + next.substring(0, min(ext, next.length))));
        cases.add((type: 'N1 相鄰不同句', positive: false, a: s, b: next));
      }
    }
  }
  for (final pair in hardNegatives) {
    cases.add((type: 'N2 開頭相同之不同句', positive: false, a: pair.$1, b: pair.$2));
  }

  bool exactOnly(String a, String b) => a.trim() == b.trim();
  bool nearOnly(String a, String b) => isNearDuplicateText(a, b);
  bool full(String a, String b) => isNearDuplicateText(a, b) || isLikelySttRevision(a, b);

  final methods = <String, bool Function(String, String)>{
    '僅完全相同': exactOnly,
    '近似重複規則': nearOnly,
    '近似重複＋修正判斷（本系統）': full,
  };

  final types = cases.map((c) => c.type).toSet().toList()..sort();
  emit('表A 各類型判定為「同一句」之比例（正例越高越好、反例越低越好）\n');
  emit('| 類型 | 樣本數 | ${methods.keys.join(' | ')} |');
  emit('|---|---:|${methods.keys.map((_) => '---:').join('|')}|');
  for (final t in types) {
    final sub = cases.where((c) => c.type == t).toList();
    final cells = methods.values.map((m) => pct(sub.where((c) => m(c.a, c.b)).length, sub.length));
    emit('| $t | ${sub.length} | ${cells.join(' | ')} |');
  }

  emit('\n表B 整體指標\n');
  emit('| 方法 | 精確率 | 召回率 | F1 | 誤合併數 |');
  emit('|---|---:|---:|---:|---:|');
  for (final e in methods.entries) {
    var tp = 0, fp = 0, fn = 0;
    for (final c in cases) {
      final pred = e.value(c.a, c.b);
      if (pred && c.positive) tp++;
      if (pred && !c.positive) fp++;
      if (!pred && c.positive) fn++;
    }
    final p = tp / max(1, tp + fp), r = tp / max(1, tp + fn);
    final f1 = p + r == 0 ? 0 : 2 * p * r / (p + r);
    emit('| ${e.key} | ${(p * 100).toStringAsFixed(1)}% | ${(r * 100).toStringAsFixed(1)}% | ${f1.toStringAsFixed(3)} | $fp |');
  }

  emit('\n本系統誤合併之反例：');
  for (final c in cases.where((c) => !c.positive && full(c.a, c.b))) {
    emit('- 「${c.a}」／「${c.b}」 sim=${textSimilarityRatio(c.a, c.b).toStringAsFixed(2)}');
  }
  emit('\n本系統漏判之正例（前 8 筆）：');
  for (final c in cases.where((c) => c.positive && !full(c.a, c.b)).take(8)) {
    emit('- [${c.type}] 「${c.a}」／「${c.b}」 sim=${textSimilarityRatio(c.a, c.b).toStringAsFixed(2)}');
  }
  emit('\n語料：${all.length} 句（作業系統 ${osCorpus.length}、計算機網路 ${netCorpus.length}），開頭相同反例 ${hardNegatives.length} 組。');
}

// ───────────────────────── 實驗二：專有名詞校正 ─────────────────────────
String perturbLatin(String term, Random rng) {
  final lower = term.toLowerCase();
  final letters = <int>[
    for (var i = 1; i < lower.length - 1; i++)
      if (RegExp('[a-z]').hasMatch(lower[i])) i,
  ];
  final i = letters[rng.nextInt(letters.length)];
  if (rng.nextBool()) {
    return lower.substring(0, i) + lower.substring(i + 1);
  }
  const alphabet = 'abcdefghijklmnopqrstuvwxyz';
  var c = lower[i];
  while (c == lower[i]) {
    c = alphabet[rng.nextInt(alphabet.length)];
  }
  return lower.substring(0, i) + c + lower.substring(i + 1);
}

void experimentTerms() {
  emit('\n## 實驗二：專有名詞校正\n');
  final rng = Random(202);
  final allTerms = [...osTerms, ...netTerms];

  String category(String t) {
    if (RegExp(r'^[A-Za-z0-9\s\-().]+$').hasMatch(t)) {
      return t.replaceAll(' ', '').length <= 3 ? '英文（≤3 字母）' : '英文（≥4 字母）';
    }
    if (t.length <= 3) return '中文（2～3 字）';
    return '中文（≥4 字）';
  }

  final stats = <String, List<int>>{}; // [樣本, 正確校正, 改錯位置]
  final stats2 = <String, List<int>>{};
  for (final term in allTerms) {
    final isLatin = RegExp(r'^[A-Za-z0-9\s\-().]+$').hasMatch(term);
    for (final tpl in termTemplates) {
      final expected = tpl.replaceAll('{T}', term);
      final noisy1 = isLatin ? perturbLatin(term, rng) : substituteHomophones(term, 1, rng);
      if (noisy1 == term) continue;
      final got = applySttTerminologyHints(tpl.replaceAll('{T}', noisy1), terminology: allTerms);
      final s = stats.putIfAbsent(category(term), () => [0, 0, 0]);
      s[0]++;
      if (got == expected) {
        s[1]++;
      } else if (got.contains(term)) {
        s[2]++;
      }
      if (!isLatin && term.length >= 4 && countSubstitutable(term) >= 2) {
        final noisy2 = substituteHomophones(term, 2, rng);
        final got2 = applySttTerminologyHints(tpl.replaceAll('{T}', noisy2), terminology: allTerms);
        final s2 = stats2.putIfAbsent('中文（≥4 字）錯 2 字', () => [0, 0, 0]);
        s2[0]++;
        if (got2 == expected) s2[1]++;
      }
    }
  }

  emit('表C 誤聽專有名詞之校正率（每個名詞套入 ${termTemplates.length} 種句型，錯 1 字）\n');
  emit('| 名詞類別 | 樣本數 | 完全校正 | 已補入名詞但範圍有誤 | 未校正 |');
  emit('|---|---:|---:|---:|---:|');
  final order = ['中文（2～3 字）', '中文（≥4 字）', '英文（≤3 字母）', '英文（≥4 字母）'];
  for (final k in order) {
    final s = stats[k];
    if (s == null) continue;
    emit('| $k | ${s[0]} | ${pct(s[1], s[0])} | ${pct(s[2], s[0])} | ${pct(s[0] - s[1] - s[2], s[0])} |');
  }
  for (final e in stats2.entries) {
    emit('| ${e.key} | ${e.value[0]} | ${pct(e.value[1], e.value[0])} | - | ${pct(e.value[0] - e.value[1], e.value[0])} |');
  }

  final clean = [
    ...osCorpus,
    ...netCorpus,
    for (final p in hardNegatives) ...[p.$1, p.$2],
  ];
  final changed = <String>[];
  for (final s in clean) {
    final got = applySttTerminologyHints(s, terminology: allTerms);
    if (got != s) changed.add('「$s」→「$got」');
  }
  emit('\n誤改率：${clean.length} 句無誤聽的正確句子中，被改動 ${changed.length} 句（${pct(changed.length, clean.length)}）。');
  for (final c in changed) {
    emit('- $c');
  }
  emit('\n名詞表：${allTerms.length} 個（${allTerms.join('、')}）。');
}

// ───────────────────────── 實驗三：錨點重映射 ─────────────────────────
class _Lecture {
  final List<String> segments; // 原始語音段落
  final List<String> paragraphs; // 排版後段落
  final List<int> anchors; // 舊錨點
  final List<int> truth; // 正確的新錨點
  _Lecture(this.segments, this.paragraphs, this.anchors, this.truth);
}

_Lecture buildLecture(Random rng, double fillerRate, {bool skewed = false}) {
  final pool = [...osCorpus, ...netCorpus];
  final len = 20 + rng.nextInt(21);
  final start = rng.nextInt(pool.length);
  final sentences = [for (var i = 0; i < len; i++) pool[(start + i) % pool.length]];

  // 每個原始字元：是否為贅詞、屬於第幾句、在乾淨句中的位置
  final segs = <String>[];
  final segCleanEnd = <int>[]; // 每段結束時，已涵蓋的乾淨字元在排版全文中的位置
  final fmtSentenceStart = <int>[];
  var fmtPos = 0;
  for (final s in sentences) {
    fmtSentenceStart.add(fmtPos);
    fmtPos += s.length + 1; // 句號
  }

  for (var j = 0; j < sentences.length; j++) {
    final clean = sentences[j];
    final rate = skewed ? (j < sentences.length / 2 ? fillerRate * 2 : 0.0) : fillerRate;
    final raw = <({String ch, int cleanIdx})>[];
    if (rng.nextDouble() < rate) {
      for (final ch in fillers[rng.nextInt(fillers.length)].split('')) {
        raw.add((ch: ch, cleanIdx: -1));
      }
    }
    final mid = rng.nextDouble() < rate / 2 ? 1 + rng.nextInt(max(1, clean.length - 1)) : -1;
    for (var k = 0; k < clean.length; k++) {
      if (k == mid) {
        for (final ch in fillers[rng.nextInt(fillers.length)].split('')) {
          raw.add((ch: ch, cleanIdx: -1));
        }
      }
      raw.add((ch: clean[k], cleanIdx: k));
    }

    // 切段：超過 32 字切開；另有 25% 機率在句中停頓切段
    final cuts = <int>[];
    if (raw.length > 32) {
      cuts.add(32);
    } else if (rng.nextDouble() < 0.25 && raw.length > 6) {
      cuts.add(3 + rng.nextInt(raw.length - 5));
    }
    cuts.add(raw.length);
    var from = 0;
    for (final c in cuts) {
      final piece = raw.sublist(from, c);
      segs.add(piece.map((e) => e.ch).join());
      final lastClean = raw.sublist(0, c).lastWhere((e) => e.cleanIdx >= 0, orElse: () => (ch: '', cleanIdx: -1));
      final covered = lastClean.cleanIdx + 1;
      final isSentenceEnd = c == raw.length;
      segCleanEnd.add(fmtSentenceStart[j] + covered + (isSentenceEnd ? 1 : 0));
      from = c;
    }
  }

  // 排版：每 1～4 句合成一段，句尾加句號
  final paragraphs = <String>[];
  final paraEnd = <int>[];
  var i = 0, cum = 0;
  while (i < sentences.length) {
    final n = 1 + rng.nextInt(4);
    final group = sentences.sublist(i, min(i + n, sentences.length));
    final p = group.map((s) => '$s。').join();
    paragraphs.add(p);
    cum += p.length;
    paraEnd.add(cum);
    i += n;
  }

  final anchors = <int>[];
  final truth = <int>[];
  final picks = <int>{};
  while (picks.length < min(3, segs.length - 1)) {
    picks.add(1 + rng.nextInt(segs.length - 1));
  }
  for (final k in picks.toList()..sort()) {
    anchors.add(k);
    final pos = segCleanEnd[k - 1];
    var t = paraEnd.indexWhere((e) => pos <= e) + 1;
    if (t <= 0) t = paragraphs.length;
    truth.add(t);
  }
  return _Lecture(segs, paragraphs, anchors, truth);
}

void experimentAnchors() {
  emit('\n## 實驗三：自動排版後之錨點重映射\n');
  const trials = 400;
  final scenarios = <(String, double, bool)>[
    ('無贅詞', 0.0, false),
    ('贅詞 20%（均勻）', 0.2, false),
    ('贅詞 40%（均勻）', 0.4, false),
    ('贅詞集中於前半（前半 60%）', 0.3, true),
  ];
  final now = DateTime(2026);

  emit('表D 各方法之錨點正確率（每情境 $trials 堂模擬課程、每堂 3 個錨點）\n');
  emit('| 情境 | 方法 | 完全正確 | 誤差 ≤1 段 | 平均誤差（段） |');
  emit('|---|---|---:|---:|---:|');
  for (final (name, rate, skewed) in scenarios) {
    final rng = Random(303 + (rate * 100).round() + (skewed ? 7 : 0));
    final results = <String, List<int>>{'不重映射': [], '依段數比例': [], '依字元位置比例（本系統）': []};
    var segTotal = 0, paraTotal = 0;
    for (var t = 0; t < trials; t++) {
      final lec = buildLecture(rng, rate, skewed: skewed);
      segTotal += lec.segments.length;
      paraTotal += lec.paragraphs.length;
      final m = lec.segments.length, n = lec.paragraphs.length;
      final oldSegs = [
        for (var k = 0; k < m; k++) SpeechSegment(id: 's$k', content: lec.segments[k], createdAt: now),
      ];
      final blocks = [
        for (var k = 0; k < lec.anchors.length; k++)
          NoteBlock(
            id: 'b$k',
            type: NoteBlockType.image,
            content: '',
            createdAt: now,
            order: k,
            insertAfterSegmentCount: lec.anchors[k],
          ),
      ];
      final mapped = applyFormattedTranscript(
        oldSegments: oldSegs,
        blocks: blocks,
        formattedText: lec.paragraphs.join('\n\n'),
      );
      for (var k = 0; k < lec.anchors.length; k++) {
        final a = lec.anchors[k], truth = lec.truth[k];
        results['不重映射']!.add((min(a, n) - truth).abs());
        results['依段數比例']!.add(((a * n / m).round().clamp(1, n) - truth).abs());
        results['依字元位置比例（本系統）']!.add((mapped.blocks[k].insertAfterSegmentCount - truth).abs());
      }
    }
    var first = true;
    for (final e in results.entries) {
      final errs = e.value;
      final exact = errs.where((x) => x == 0).length;
      final near = errs.where((x) => x <= 1).length;
      final mae = errs.reduce((a, b) => a + b) / errs.length;
      emit('| ${first ? '$name（平均 ${(segTotal / trials).toStringAsFixed(1)} 段→${(paraTotal / trials).toStringAsFixed(1)} 段）' : ''} | ${e.key} | ${pct(exact, errs.length)} | ${pct(near, errs.length)} | ${mae.toStringAsFixed(2)} |');
      first = false;
    }
  }
}

// ───────────────────────── 實驗四：出處解析 ─────────────────────────
void experimentSources() {
  emit('\n## 實驗四：AI 出處解析\n');
  final rng = Random(404);
  final pool = [...osCorpus, ...netCorpus];
  final now = DateTime(2026);

  final stats = <String, List<int>>{}; // [樣本, 正確定位, 定位錯誤, 被過濾/無法確認]
  var valid = 0, validCorrect = 0, validRejected = 0;
  var invalid = 0, invalidFiltered = 0, wrong = 0, unconfirmed = 0;
  void record(String cat, ChatSource src, List<SpeechSegment> segs, List<NoteBlock> blocks,
      {int? segTruth, String? blockTruth, bool validCase = false}) {
    final s = stats.putIfAbsent(cat, () => [0, 0, 0, 0]);
    s[0]++;
    final result = verifyChatSource(src, segs, blocks);
    if (!result.accepted) {
      s[3]++;
      unconfirmed++;
      if (validCase) {
        valid++;
        validRejected++;
      } else {
        invalid++;
        invalidFiltered++;
      }
      return;
    }
    final anchor = result.anchor!;
    final ok = segTruth != null
        ? anchor.kind == NoteAnchorKind.segment && anchor.segmentIndex == segTruth
        : anchor.kind == NoteAnchorKind.block && anchor.blockId == blockTruth;
    s[ok ? 1 : 2]++;
    if (!ok) wrong++;
    if (validCase) {
      valid++;
      if (ok) validCorrect++;
    } else {
      invalid++;
    }
  }

  for (var c = 0; c < 30; c++) {
    final n = 10 + rng.nextInt(11);
    final start = rng.nextInt(pool.length);
    final segs = [
      for (var k = 0; k < n; k++)
        SpeechSegment(id: 's$k', content: pool[(start + k) % pool.length], createdAt: now),
    ];
    // 3 張投影片，第 1、2 張之間夾一個連結區塊
    final ocrHeads = ['死結的四個必要條件整理', 'TCP三向交握流程圖示', '虛擬記憶體與分頁表的對應'];
    final blocks = <NoteBlock>[
      NoteBlock(id: 'img0', type: NoteBlockType.image, content: '', name: 'slide1.png', extractedText: '${ocrHeads[0]}：互斥、持有並等待、不可搶占、循環等待', createdAt: now, order: 0),
      NoteBlock(id: 'lnk0', type: NoteBlockType.link, content: 'https://example.com', name: 'https://example.com', extractedText: '參考網頁摘要內容說明', createdAt: now, order: 1),
      NoteBlock(id: 'img1', type: NoteBlockType.image, content: '', name: 'slide2.png', extractedText: '${ocrHeads[1]}：SYN、SYN-ACK、ACK', createdAt: now, order: 2),
      NoteBlock(id: 'img2', type: NoteBlockType.image, content: '', name: 'slide3.png', extractedText: '${ocrHeads[2]}：虛擬位址轉換成實體位址', createdAt: now, order: 3),
    ];
    final images = ['img0', 'img1', 'img2'];

    for (var t = 0; t < n; t++) {
      final text = segs[t].content;
      final snipStart = rng.nextInt(max(1, text.length - 8));
      final snippet = text.substring(snipStart, min(text.length, snipStart + 8));
      record('S1 索引正確（0 起算）＋標籤', ChatSource(type: 'segment', label: '第${t + 1}段', segmentIndex: t), segs, blocks, segTruth: t);
      record('S0 正確 segment_id＋逐字摘錄', ChatSource(type: 'segment', label: '第${t + 1}段', segmentId: segs[t].id, snippet: snippet), segs, blocks, segTruth: t, validCase: true);
      if (t + 1 < n) {
        record('S2 索引誤用 1 起算＋標籤', ChatSource(type: 'segment', label: '第${t + 1}段', segmentIndex: t + 1), segs, blocks, segTruth: t);
      }
      record('S3 只有標籤', ChatSource(type: 'segment', label: '第${t + 1}段'), segs, blocks, segTruth: t);
      record('S4 只有摘錄文字', ChatSource(type: 'segment', label: '逐字稿', snippet: snippet), segs, blocks, segTruth: t, validCase: true);
      if (t + 1 < n) {
        record('S5 索引誤用 1 起算、無標籤', ChatSource(type: 'segment', label: '逐字稿', segmentIndex: t + 1), segs, blocks, segTruth: t);
      }
      if (t + 1 < n) {
        record('S6 索引誤用 1 起算、無標籤、附摘錄', ChatSource(type: 'segment', label: '逐字稿', segmentIndex: t + 1, snippet: snippet), segs, blocks, segTruth: t, validCase: true);
      }
      final wrong = (t + 1 + rng.nextInt(n - 1)) % n;
      record('F2 引用錯誤段落、無摘錄', ChatSource(type: 'segment', label: '第${wrong + 1}段', segmentIndex: wrong), segs, blocks, segTruth: t);
      record('F3 引用錯誤段落、摘錄為原文', ChatSource(type: 'segment', label: '第${wrong + 1}段', segmentIndex: wrong, snippet: snippet), segs, blocks, segTruth: t, validCase: true);
      record('F4 引用錯誤段落、摘錄為改寫', ChatSource(type: 'segment', label: '第${wrong + 1}段', segmentIndex: wrong, snippet: '老師提到的重點觀念'), segs, blocks, segTruth: t);
    }
    for (var k = 0; k < 3; k++) {
      record('I1 「第 N 張投影片」', ChatSource(type: 'image', label: '第${k + 1}張投影片'), segs, blocks, blockTruth: images[k]);
      record('I2 投影片檔名', ChatSource(type: 'image', label: 'slide${k + 1}.png'), segs, blocks, blockTruth: images[k]);
      record('I3 摘錄 OCR 文字', ChatSource(type: 'image', label: '投影片', snippet: ocrHeads[k].substring(2, 8)), segs, blocks, blockTruth: images[k], validCase: true);
      record('I0 正確 block_id＋OCR 摘錄', ChatSource(type: 'image', label: '第${k + 1}張投影片', blockId: images[k], snippet: ocrHeads[k].substring(2, 8)), segs, blocks, blockTruth: images[k], validCase: true);
    }
    record('F1 不存在的段落（超出範圍）', ChatSource(type: 'segment', label: '第${n + 3}段'), segs, blocks, segTruth: -1);
    record('F1 不存在的投影片', ChatSource(type: 'image', label: '第7張投影片'), segs, blocks, blockTruth: '-');
    record('F1 無法辨識的出處', ChatSource(type: 'segment', label: '課本補充'), segs, blocks, segTruth: -1);
  }

  emit('表E 各類出處之解析結果（30 個模擬章節，每章 10～20 段、3 張投影片＋1 個連結）\n');
  emit('| 出處類型 | 樣本數 | 正確定位 | 定位錯誤 | 被過濾 |');
  emit('|---|---:|---:|---:|---:|');
  final keys = stats.keys.toList()..sort();
  for (final k in keys) {
    final s = stats[k]!;
    emit('| $k | ${s[0]} | ${pct(s[1], s[0])} | ${pct(s[2], s[0])} | ${pct(s[3], s[0])} |');
  }
  emit('');
  emit('綜合指標（不得靠拒絕全部來源取得低錯誤率）');
  emit('- 有效來源正確定位率：${pct(validCorrect, valid)}（$validCorrect / $valid）');
  emit('- 錯誤定位率：${pct(wrong, valid + invalid)}（$wrong / ${valid + invalid}）');
  emit('- 無效來源過濾率：${pct(invalidFiltered, invalid)}（$invalidFiltered / $invalid）');
  emit('- 有效來源誤拒率：${pct(validRejected, valid)}（$validRejected / $valid）');
  emit('- 無法確認比例：${pct(unconfirmed, valid + invalid)}（$unconfirmed / ${valid + invalid}）');
}

// ───────────────────────── 實驗五：版本合併情境 ─────────────────────────
void experimentMerge() {
  emit('\n## 實驗五：本機／雲端版本選擇情境\n');
  final old = DateTime(2026, 12, 1, 10), newer = DateTime(2026, 12, 1, 11);
  List<SpeechSegment> segs(int n, [int len = 20]) => [
        for (var i = 0; i < n; i++) SpeechSegment(id: 's$i', content: osCorpus[i % osCorpus.length].padRight(len, '。').substring(0, len), createdAt: old),
      ];
  Chapter ch(List<SpeechSegment> s, DateTime t) => Chapter(id: 'c', courseName: 'OS', segments: s, lastUpdated: t);

  final cases = <(String, Chapter?, Chapter?, String, String)>[
    ('首次在新電腦開啟', null, ch(segs(10), old), 'remote', '還原雲端'),
    ('本機快取被清空（較新）', ch([], newer), ch(segs(10), old), 'remote', '還原雲端'),
    ('雲端為空、本機有內容', ch(segs(10), old), ch([], newer), 'local', '保留本機'),
    ('本機新增 1 段（+20 字）', ch(segs(11), newer), ch(segs(10), old), 'local', '保留本機'),
    ('本機刪除 1 段（−20 字）', ch(segs(9), newer), ch(segs(10), old), 'local', '保留刪除'),
    ('雲端多 5 段但時間較舊', ch(segs(10), newer), ch(segs(15), old), 'local', '無同步基準時保留本機，不依內容多寡取雲端'),
    ('本機刪除 5 段後未上傳即重新開啟', ch(segs(5), newer), ch(segs(10), old), 'local', '保留刪除'),
  ];

  emit('表F 版本選擇情境測試\n');
  emit('| 情境 | 期望 | pickBestChapter 結果 | 符合 |');
  emit('|---|---|---|:-:|');
  for (final (name, local, remote, expect, desc) in cases) {
    final best = pickBestChapter(chapterId: 'c', courseName: 'OS', local: local, remote: remote);
    final isRemote = remote != null && best.segments.length == remote.segments.length && (local == null || local.segments.length != remote.segments.length);
    final got = isRemote ? 'remote' : 'local';
    emit('| $name | $desc | ${got == 'remote' ? '雲端版本' : '本機版本'} | ${got == expect ? '✓' : '✗'} |');
  }

  final remote10 = ch(segs(10), old);
  final other = DateTime(2026, 12, 1, 10, 30);
  final uploadCases = <(String, Chapter, DateTime?, bool)>[
    // (情境, 本機, 本機所依據的雲端版本時間, 期望可上傳)
    ('本機快取被清空後誤觸儲存（未曾載入雲端）', ch([], newer), null, false),
    ('本機刪除 1 段後儲存', ch(segs(9), newer), old, true),
    ('本機刻意刪除 5 段後儲存', ch(segs(5), newer), old, true),
    ('自動排版移除贅詞（−100 字）後儲存', ch(segs(5), newer), old, true),
    ('另一台裝置已寫入較完整版本，本機為舊快取', ch(segs(5), newer), other, false),
  ];
  emit('\n表G 上傳前覆寫檢查（雲端現有 10 段）\n');
  emit('| 情境 | 期望 | 修正前 | 修正後（加入版本基準） |');
  emit('|---|---|---|---|');
  for (final (name, local, base, expect) in uploadCases) {
    final before = !shouldSkipCloudOverwrite(local: local, remote: remote10);
    final got = canOverwriteCloud(local: local, remote: remote10, cloudBase: base);
    String fmt(bool v) => '${v ? '上傳' : '拒絕並還原雲端'} ${v == expect ? '✓' : '✗'}';
    emit('| $name | ${expect ? '上傳' : '拒絕'} | ${fmt(before)} | ${fmt(got)} |');
  }
}

// ───────────────────────── 實驗六：執行時間 ─────────────────────────
void experimentTiming() {
  emit('\n## 實驗六：執行時間\n');
  final a = osCorpus[1].padRight(32, '統').substring(0, 32);
  final b = substituteHomophones(a, 3, Random(606));
  final terms = [...osTerms, ...netTerms];
  const reps = 20000;

  double timeIt(void Function() f, int n) {
    for (var i = 0; i < 200; i++) {
      f();
    }
    final sw = Stopwatch()..start();
    for (var i = 0; i < n; i++) {
      f();
    }
    sw.stop();
    return sw.elapsedMicroseconds / n;
  }

  final tDedupe = timeIt(() => isNearDuplicateText(a, b) || isLikelySttRevision(a, b), reps);
  final tTerms = timeIt(() => applySttTerminologyHints(a, terminology: terms), 2000);

  final now = DateTime(2026);
  final segs = [for (var i = 0; i < 300; i++) SpeechSegment(id: '$i', content: osCorpus[i % osCorpus.length], createdAt: now)];
  final blocks = [for (var i = 0; i < 30; i++) NoteBlock(id: 'b$i', type: NoteBlockType.image, content: '', createdAt: now, insertAfterSegmentCount: i * 10 + 1)];
  final formatted = [for (var i = 0; i < 300; i += 4) osCorpus.skip(i % 36).take(4).join('。')].join('\n\n');
  final tRemap = timeIt(() => applyFormattedTranscript(oldSegments: segs, blocks: blocks, formattedText: formatted), 200);

  emit('| 運算 | 輸入規模 | 平均每次耗時 |');
  emit('|---|---|---:|');
  emit('| 去重與修正判斷 | 兩段各 32 字 | ${tDedupe.toStringAsFixed(1)} µs |');
  emit('| 專有名詞校正 | 32 字、${terms.length} 個名詞 | ${tTerms.toStringAsFixed(1)} µs |');
  emit('| 排版寫回＋錨點重映射 | 300 段、30 個區塊 | ${(tRemap / 1000).toStringAsFixed(2)} ms |');
  emit('\n環境：Dart ${Platform.version.split(' ').first}，${Platform.operatingSystem}，${Platform.numberOfProcessors} 執行緒（以 dart run 於桌面 VM 執行，瀏覽器中編譯為 JavaScript 後的耗時可能較高）。');
}

void main() {
  emit('# 核心演算法離線評估結果');
  emit('\n產生時間：${DateTime.now().toIso8601String()}');
  experimentDedupe();
  experimentTerms();
  experimentAnchors();
  experimentSources();
  experimentMerge();
  experimentTiming();
  File('tool/eval/results.md').writeAsStringSync(out.toString());
}
