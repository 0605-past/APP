import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chapter.dart';
import '../models/course.dart';
import '../models/note_block.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

/// Supabase 雲端：課程／章節 CRUD＋圖片 Storage
class CloudDataService {
  CloudDataService._();
  static final CloudDataService instance = CloudDataService._();

  static const _coursesTable = 'courses';
  static const _chaptersTable = 'chapter_contents';
  static const _imageBucket = 'chapter-images';

  SupabaseClient get _client => SupabaseService.client;

  String get _userId {
    final id = AuthService.instance.userId;
    if (id == null || id.isEmpty) {
      throw StateError('尚未登入，無法存取雲端資料');
    }
    return id;
  }

  bool get isAvailable =>
      SupabaseService.isReady && AuthService.instance.isSignedIn;

  // ---------- Courses ----------

  Future<List<Course>> fetchCourses() async {
    if (!isAvailable) return [];
    final rows = await _client
        .from(_coursesTable)
        .select()
        .eq('user_id', _userId)
        .order('updated_at', ascending: false);

    return (rows as List<dynamic>)
        .map((e) => _courseFromRow(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> upsertCourse(Course course) async {
    if (!isAvailable) return;
    await _client.from(_coursesTable).upsert({
      'id': course.id,
      'user_id': _userId,
      'name': course.name,
      'description': course.description,
      'semester': course.semester,
      'language': course.language.name,
      'terminology': course.terminology,
      'chapters': course.chapters.map((c) => c.toJson()).toList(),
      'updated_at': course.updatedAt.toIso8601String(),
    });
  }

  Future<void> upsertCourses(List<Course> courses) async {
    if (!isAvailable || courses.isEmpty) return;
    final payload = courses
        .map(
          (course) => {
            'id': course.id,
            'user_id': _userId,
            'name': course.name,
            'description': course.description,
            'semester': course.semester,
            'language': course.language.name,
            'terminology': course.terminology,
            'chapters': course.chapters.map((c) => c.toJson()).toList(),
            'updated_at': course.updatedAt.toIso8601String(),
          },
        )
        .toList();
    await _client.from(_coursesTable).upsert(payload);
  }

  Future<void> deleteCourse(String courseId) async {
    if (!isAvailable) return;
    await _client
        .from(_chaptersTable)
        .delete()
        .eq('user_id', _userId)
        .eq('course_id', courseId);
    await _client
        .from(_coursesTable)
        .delete()
        .eq('user_id', _userId)
        .eq('id', courseId);
  }

  Course _courseFromRow(Map<String, dynamic> row) {
    return Course.fromJson({
      'id': row['id'],
      'name': row['name'] ?? '',
      'description': row['description'] ?? '',
      'semester': row['semester'] ?? '',
      'language': row['language'] ?? 'zhTW',
      'terminology': row['terminology'] ?? [],
      'chapters': row['chapters'] ?? [],
      'updated_at': row['updated_at'] ?? DateTime.now().toIso8601String(),
    });
  }

  // ---------- Chapter contents ----------

  Future<Chapter?> fetchChapterContent(String chapterId) async {
    if (!isAvailable) return null;
    final row = await _client
        .from(_chaptersTable)
        .select()
        .eq('user_id', _userId)
        .eq('id', chapterId)
        .maybeSingle();

    if (row == null) return null;
    return _chapterFromRow(Map<String, dynamic>.from(row));
  }

  Future<void> upsertChapterContent(
    Chapter chapter, {
    String? courseId,
    String? chapterName,
    ChapterMode? chapterMode,
    DateTime? expectedCloudUpdatedAt,
  }) async {
    if (!isAvailable) return;

    if (expectedCloudUpdatedAt != null) {
      final current = await fetchChapterContent(chapter.id);
      if (current != null &&
          !current.lastUpdated.isAtSameMomentAs(expectedCloudUpdatedAt)) {
        throw StateError('雲端版本已變更，已取消覆寫');
      }
    }

    final prepared = await _prepareChapterForCloud(chapter);
    final content = {
      'chapter_id': prepared.id,
      'course_name': prepared.courseName,
      'chapter_name': chapterName ?? '',
      'chapter_mode': chapterMode?.name ?? '',
      'segments': prepared.segments.map((e) => e.toJson()).toList(),
      'blocks': prepared.blocks
          .map((e) => e.toJson(includeBinary: false))
          .toList(),
      'generated_output': prepared.generatedOutput,
      'generated_output_tool': prepared.generatedOutputTool,
      'last_updated': prepared.lastUpdated.toIso8601String(),
    };

    await _client.from(_chaptersTable).upsert({
      'id': prepared.id,
      'user_id': _userId,
      'course_id': courseId,
      'course_name': prepared.courseName,
      'content': content,
      'last_updated': prepared.lastUpdated.toIso8601String(),
    });
  }

  Future<void> deleteChapterContent(String chapterId) async {
    if (!isAvailable) return;
    await _client
        .from(_chaptersTable)
        .delete()
        .eq('user_id', _userId)
        .eq('id', chapterId);
  }

  Chapter _chapterFromRow(Map<String, dynamic> row) {
    final raw = row['content'];
    Map<String, dynamic> content;
    if (raw is Map<String, dynamic>) {
      content = raw;
    } else if (raw is Map) {
      content = Map<String, dynamic>.from(raw);
    } else if (raw is String && raw.isNotEmpty) {
      content = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } else {
      content = {};
    }

    return Chapter.fromJson({
      'id': row['id'] ?? content['chapter_id'],
      'course_name': row['course_name'] ?? content['course_name'] ?? '',
      'segments': content['segments'] ?? [],
      'blocks': content['blocks'] ?? [],
      'generated_output': content['generated_output'],
      'generated_output_tool': content['generated_output_tool'],
      'last_updated':
          row['last_updated'] ??
          content['last_updated'] ??
          DateTime.now().toIso8601String(),
    });
  }

  /// 上傳尚未上雲的圖片，寫入 storage_url，雲端 JSON 不帶 base64
  Future<Chapter> _prepareChapterForCloud(Chapter chapter) async {
    final updatedBlocks = <NoteBlock>[];
    for (final block in chapter.blocks) {
      if (block.type != NoteBlockType.image) {
        updatedBlocks.add(block);
        continue;
      }
      if (block.storageUrl != null && block.storageUrl!.isNotEmpty) {
        updatedBlocks.add(block);
        continue;
      }
      if (block.content.isEmpty) {
        updatedBlocks.add(block);
        continue;
      }
      try {
        final path = await uploadImageBlock(
          chapterId: chapter.id,
          blockId: block.id,
          base64Data: block.content,
          fileName: block.name,
        );
        updatedBlocks.add(
          block.copyWith(
            storageUrl: path,
            // 保留本機 content；雲端序列化時 includeBinary:false
          ),
        );
      } catch (e) {
        debugPrint('Image upload failed for ${block.id}: $e');
        updatedBlocks.add(block);
      }
    }
    return chapter.copyWith(blocks: updatedBlocks);
  }

  // ---------- Storage ----------

  Future<String> uploadImageBlock({
    required String chapterId,
    required String blockId,
    required String base64Data,
    String? fileName,
  }) async {
    final bytes = base64Decode(base64Data);
    final safeName = (fileName ?? 'image.jpg').replaceAll(
      RegExp(r'[^\w.\-]+'),
      '_',
    );
    final path = '$_userId/$chapterId/${blockId}_$safeName';
    await _client.storage
        .from(_imageBucket)
        .uploadBinary(
          path,
          Uint8List.fromList(bytes),
          fileOptions: const FileOptions(upsert: true),
        );
    return path;
  }

  /// 取得可顯示的暫時 URL（private bucket）
  Future<String?> createSignedImageUrl(String storagePath) async {
    if (!isAvailable || storagePath.isEmpty) return null;
    try {
      return await _client.storage
          .from(_imageBucket)
          .createSignedUrl(storagePath, 60 * 60 * 24);
    } catch (e) {
      debugPrint('Signed URL failed: $e');
      return null;
    }
  }

  Future<Uint8List?> downloadImageBytes(String storagePath) async {
    if (!isAvailable || storagePath.isEmpty) return null;
    try {
      return await _client.storage.from(_imageBucket).download(storagePath);
    } catch (e) {
      debugPrint('Image download failed: $e');
      return null;
    }
  }
}
