import '../models/chapter.dart';

/// 章節文稿本地快取（優先讀取；雲端為備援）
class ChapterContentStore {
  ChapterContentStore._();
  static final ChapterContentStore instance = ChapterContentStore._();

  final Map<String, Chapter> _cache = {};

  Chapter? get(String chapterId) => _cache[chapterId];

  void save(Chapter chapter) {
    _cache[chapter.id] = chapter;
  }

  void remove(String chapterId) {
    _cache.remove(chapterId);
  }
}
