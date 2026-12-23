import '../models/chapter.dart';
import 'content_fingerprint.dart';

/// 估算章節內容量。僅供診斷，不再作為主要版本取捨依據。
int chapterContentWeight(Chapter chapter) {
  var weight = 0;
  for (final segment in chapter.segments) {
    weight += segment.content.trim().length;
  }
  for (final block in chapter.blocks) {
    weight += block.content.trim().length;
    weight += block.extractedText?.trim().length ?? 0;
  }
  for (final image in chapter.images) {
    weight += image.name.length;
    if (image.base64Data.isNotEmpty) weight += 32;
  }
  return weight;
}

enum ChapterPickKind { local, remote, empty, conflict }

class ChapterPickResult {
  final ChapterPickKind kind;
  final Chapter chapter;
  final Chapter? conflictRemote;

  const ChapterPickResult({
    required this.kind,
    required this.chapter,
    this.conflictRemote,
  });
}

/// 依最後同步基準、內容指紋與是否修改選擇版本。
/// 雙方都改過時回傳 conflict，呼叫端必須保留兩份。
ChapterPickResult pickChapterVersion({
  required String chapterId,
  required String courseName,
  Chapter? local,
  Chapter? remote,
  String? lastSyncedHash,
  DateTime? cloudBaseUpdatedAt,
  bool localDirty = false,
}) {
  final empty = Chapter(
    id: chapterId,
    courseName: courseName,
    segments: const [],
    lastUpdated: DateTime.now(),
  );

  if (local == null && remote == null) {
    return ChapterPickResult(kind: ChapterPickKind.empty, chapter: empty);
  }
  if (local == null) {
    return ChapterPickResult(
      kind: ChapterPickKind.remote,
      chapter: remote!.copyWith(courseName: courseName),
    );
  }
  if (remote == null) {
    return ChapterPickResult(
      kind: ChapterPickKind.local,
      chapter: local.copyWith(courseName: courseName),
    );
  }

  final localHash = chapterFingerprint(local);
  final remoteHash = chapterFingerprint(remote);
  if (localHash == remoteHash) {
    final chosen = remote.lastUpdated.isAfter(local.lastUpdated) ? remote : local;
    return ChapterPickResult(
      kind: chosen == remote ? ChapterPickKind.remote : ChapterPickKind.local,
      chapter: chosen.copyWith(courseName: courseName),
    );
  }

  final localChanged = localDirty ||
      (lastSyncedHash != null && localHash != lastSyncedHash) ||
      (lastSyncedHash == null && local.hasNoteContent);
  final remoteChanged = lastSyncedHash == null
      ? remote.hasNoteContent
      : remoteHash != lastSyncedHash ||
          (cloudBaseUpdatedAt != null &&
              !remote.lastUpdated.isAtSameMomentAs(cloudBaseUpdatedAt) &&
              remoteHash != lastSyncedHash);

  if (localChanged && remoteChanged && localHash != remoteHash) {
    return ChapterPickResult(
      kind: ChapterPickKind.conflict,
      chapter: local.copyWith(courseName: courseName),
      conflictRemote: remote.copyWith(courseName: courseName),
    );
  }
  if (remoteChanged && !localChanged) {
    return ChapterPickResult(
      kind: ChapterPickKind.remote,
      chapter: remote.copyWith(courseName: courseName),
    );
  }
  return ChapterPickResult(
    kind: ChapterPickKind.local,
    chapter: local.copyWith(courseName: courseName),
  );
}

/// 相容舊呼叫端。主要判斷已改走 [pickChapterVersion]。
Chapter pickBestChapter({
  required String chapterId,
  required String courseName,
  Chapter? local,
  Chapter? remote,
  String? lastSyncedHash,
  DateTime? cloudBaseUpdatedAt,
  bool localDirty = false,
}) {
  return pickChapterVersion(
    chapterId: chapterId,
    courseName: courseName,
    local: local,
    remote: remote,
    lastSyncedHash: lastSyncedHash,
    cloudBaseUpdatedAt: cloudBaseUpdatedAt,
    localDirty: localDirty,
  ).chapter;
}

enum CloudOverwriteDecision { allow, skipUnchangedCloud, conflict, cloudUnknown }

class CloudOverwriteCheck {
  final CloudOverwriteDecision decision;
  final String reason;

  const CloudOverwriteCheck(this.decision, this.reason);

  bool get allowed => decision == CloudOverwriteDecision.allow;
}

/// 上傳前判斷能否覆寫雲端。雲端狀態未知時禁止覆蓋。
CloudOverwriteCheck decideCloudOverwrite({
  required Chapter local,
  required Chapter? remote,
  required bool cloudReadable,
  String? lastSyncedHash,
  DateTime? cloudBaseUpdatedAt,
}) {
  if (!cloudReadable) {
    return const CloudOverwriteCheck(
      CloudOverwriteDecision.cloudUnknown,
      '雲端狀態無法確認，未覆寫雲端',
    );
  }
  if (!local.hasNoteContent) {
    return const CloudOverwriteCheck(
      CloudOverwriteDecision.skipUnchangedCloud,
      '本機沒有可上傳內容',
    );
  }
  if (remote == null || !remote.hasNoteContent) {
    return const CloudOverwriteCheck(
      CloudOverwriteDecision.allow,
      '雲端尚無內容',
    );
  }

  final localHash = chapterFingerprint(local);
  final remoteHash = chapterFingerprint(remote);
  if (localHash == remoteHash) {
    return const CloudOverwriteCheck(
      CloudOverwriteDecision.allow,
      '本機與雲端內容相同',
    );
  }

  final cloudUnchanged = (cloudBaseUpdatedAt != null &&
          remote.lastUpdated.isAtSameMomentAs(cloudBaseUpdatedAt)) ||
      (lastSyncedHash != null && remoteHash == lastSyncedHash);
  if (cloudUnchanged) {
    return const CloudOverwriteCheck(
      CloudOverwriteDecision.allow,
      '雲端仍停在最後同步基準',
    );
  }

  return const CloudOverwriteCheck(
    CloudOverwriteDecision.conflict,
    '雲端在本機同步後又有變更',
  );
}

/// 上傳前判斷能否覆寫雲端。[cloudBase] 為本機版本所依據的雲端版本時間。
bool canOverwriteCloud({
  required Chapter local,
  required Chapter remote,
  DateTime? cloudBase,
  String? lastSyncedHash,
  bool cloudReadable = true,
}) {
  return decideCloudOverwrite(
    local: local,
    remote: remote,
    cloudReadable: cloudReadable,
    lastSyncedHash: lastSyncedHash,
    cloudBaseUpdatedAt: cloudBase,
  ).allowed;
}

/// 舊的「雲端明顯比較完整就不覆寫」規則，僅保留給尚未改完的呼叫端。
bool shouldSkipCloudOverwrite({
  required Chapter local,
  required Chapter remote,
}) {
  return !canOverwriteCloud(local: local, remote: remote);
}
