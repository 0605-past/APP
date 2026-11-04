import '../models/chapter.dart';

/// 估算章節內容量，用於本機／雲端版本比對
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

/// 本機與雲端皆有資料時，選較完整或較新的一版
Chapter pickBestChapter({
  required String chapterId,
  required String courseName,
  Chapter? local,
  Chapter? remote,
}) {
  final empty = Chapter(
    id: chapterId,
    courseName: courseName,
    segments: const [],
    lastUpdated: DateTime.now(),
  );

  if (local == null && remote == null) return empty;
  if (local == null) return remote!.copyWith(courseName: courseName);
  if (remote == null) return local.copyWith(courseName: courseName);

  final localWeight = chapterContentWeight(local);
  final remoteWeight = chapterContentWeight(remote);

  if (remoteWeight > localWeight + 50) {
    return remote.copyWith(courseName: courseName);
  }
  if (localWeight > remoteWeight + 50) {
    return local.copyWith(courseName: courseName);
  }

  if (remote.lastUpdated.isAfter(local.lastUpdated)) {
    return remote.copyWith(courseName: courseName);
  }
  return local.copyWith(courseName: courseName);
}

/// 雲端明顯比本機完整時，不應以本機覆寫雲端
bool shouldSkipCloudOverwrite({
  required Chapter local,
  required Chapter remote,
}) {
  if (!remote.hasNoteContent) return false;
  if (!local.hasNoteContent) return true;
  return chapterContentWeight(remote) > chapterContentWeight(local) + 50;
}
