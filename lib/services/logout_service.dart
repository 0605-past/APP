import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../utils/content_fingerprint.dart';
import 'account_session.dart';
import 'closed_event_store.dart';
import 'auth_service.dart';
import 'chapter_content_store.dart';
import 'chapter_sync_state_store.dart';
import 'cloud_data_service.dart';
import 'course_store.dart';
import 'recent_session_store.dart';

enum LogoutResult { signedOut, cancelled, syncFailed }

/// 安全登出：先停錄音與同步，失敗時可重試或取消。不刪雲端、匯出檔或研究錄音。
class LogoutService {
  static Future<LogoutResult> confirmAndSignOut(BuildContext context) async {
    await AccountSession.instance.stopActiveRecording();
    await _clearSessionTempAudio();

    var synced = await _trySync();
    while (!synced) {
      if (!context.mounted) return LogoutResult.cancelled;
      final action = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('尚有未同步的筆記'),
          content: const Text(
            '登出前無法完成雲端同步。你可以重試同步，或取消登出以保留本機資料。未同步資料不會被刪除。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'cancel'),
              child: const Text('取消登出'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'retry'),
              child: const Text('重試同步'),
            ),
          ],
        ),
      );
      if (action != 'retry') return LogoutResult.cancelled;
      synced = await _trySync();
    }

    AccountSession.instance.blockSync();
    await CourseStore.instance.clearForLogout();
    await ChapterContentStore.instance.clearForLogout();
    await ChapterSyncStateStore.instance.clearForLogout();
    await RecentSessionStore.instance.clearForLogout();
    await ClosedEventStore.instance.clearForLogout();
    AccountSession.instance.detachEditor();
    await AuthService.instance.signOut();
    AccountSession.instance.bind(null);
    AccountSession.instance.unblockSync();
    return LogoutResult.signedOut;
  }

  /// 只清該帳號的課堂暫存 wav。研究目錄與使用者已下載的匯出檔都不刪。
  static Future<void> _clearSessionTempAudio() async {
    final userId = AccountSession.instance.userId;
    if (userId == null || userId.isEmpty) return;
    try {
      await http
          .post(
            Uri.parse('http://localhost:8765/sessions/logout-cleanup'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'user_id': userId}),
          )
          .timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('Logout session temp cleanup skipped: $e');
    }
  }

  static Future<bool> _trySync() async {
    try {
      final editorOk = await AccountSession.instance.flushActiveEditor();
      if (!editorOk) return false;
      final coursesOk = await CourseStore.instance.syncNow();
      if (!coursesOk) return false;

      await ChapterContentStore.instance.ensureLoaded();
      await ChapterSyncStateStore.instance.bindUser(
        AccountSession.instance.userId,
      );
      final cloud = CloudDataService.instance;
      if (!cloud.isAvailable) {
        return !ChapterSyncStateStore.instance.hasDirty;
      }

      for (final chapterId in ChapterSyncStateStore.instance.dirtyChapterIds) {
        final local = ChapterContentStore.instance.get(chapterId);
        if (local == null || !local.hasNoteContent) continue;
        final record = ChapterSyncStateStore.instance.get(chapterId);
        final remote = await cloud.fetchChapterContent(chapterId);
        if (remote != null &&
            record?.cloudBaseUpdatedAt != null &&
            !remote.lastUpdated.isAtSameMomentAs(record!.cloudBaseUpdatedAt!) &&
            chapterFingerprint(remote) != record.syncedHash) {
          await ChapterSyncStateStore.instance.saveConflict(chapterId, remote);
          return false;
        }
        await cloud.upsertChapterContent(
          local,
          expectedCloudUpdatedAt: record?.cloudBaseUpdatedAt,
        );
        final refreshed = await cloud.fetchChapterContent(chapterId);
        await ChapterSyncStateStore.instance.markSynced(
          chapterId: chapterId,
          hash: chapterFingerprint(local),
          cloudUpdatedAt: refreshed?.lastUpdated ?? DateTime.now(),
        );
      }
      return true;
    } catch (e) {
      debugPrint('Logout sync failed: $e');
      return false;
    }
  }
}
