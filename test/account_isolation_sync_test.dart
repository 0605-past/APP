import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/models/chapter.dart';
import 'package:intellect_archive_app/models/speech_segment.dart';
import 'package:intellect_archive_app/services/account_session.dart';
import 'package:intellect_archive_app/services/account_storage_keys.dart';
import 'package:intellect_archive_app/services/chapter_content_store.dart';
import 'package:intellect_archive_app/services/chapter_sync_state_store.dart';
import 'package:intellect_archive_app/services/course_store.dart';
import 'package:intellect_archive_app/services/legacy_cache_quarantine.dart';
import 'package:intellect_archive_app/services/recent_session_store.dart';
import 'package:intellect_archive_app/utils/chapter_content_merge.dart';
import 'package:intellect_archive_app/utils/content_fingerprint.dart';
import 'package:shared_preferences/shared_preferences.dart';

Chapter _chapter(String id, String text, {DateTime? updated}) {
  return Chapter(
    id: id,
    courseName: '測試課',
    lastUpdated: updated ?? DateTime(2026, 12, 23, 10),
    segments: [
      SpeechSegment(
        id: 's1',
        content: text,
        createdAt: DateTime(2026, 12, 23, 10),
      ),
    ],
  );
}

Future<void> _waitForChapterPersist(String userId, String chapterId) async {
  for (var i = 0; i < 40; i++) {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AccountStorageKeys.chapters(userId));
    if (raw != null && raw.contains(chapterId)) return;
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
}

Future<void> _bind(String userId) async {
  AccountSession.instance.bind(userId);
  await CourseStore.instance.bindUser(userId);
  await ChapterContentStore.instance.bindUser(userId);
  await ChapterSyncStateStore.instance.bindUser(userId);
  await RecentSessionStore.instance.bindUser(userId);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AccountSession.instance.bind(null);
    await CourseStore.instance.clearForLogout();
    await ChapterContentStore.instance.clearForLogout();
    await ChapterSyncStateStore.instance.clearForLogout();
    await RecentSessionStore.instance.clearForLogout();
  });

  test('A、B 帳號章節與最近瀏覽互不可見', () async {
    await _bind('user-a');
    ChapterContentStore.instance.save(_chapter('ch1', 'A 的筆記'));
    await RecentSessionStore.instance.save(
      const RecentSession(
        courseId: 'c1',
        courseName: '測試課',
        chapterId: 'ch1',
        chapterName: '第一章',
      ),
    );
    await _waitForChapterPersist('user-a', 'ch1');

    await _bind('user-b');
    expect(ChapterContentStore.instance.get('ch1'), isNull);
    expect(RecentSessionStore.instance.session, isNull);

    await _bind('user-a');
    expect(ChapterContentStore.instance.get('ch1')?.segments.first.content, 'A 的筆記');
    expect(RecentSessionStore.instance.session?.chapterId, 'ch1');
  });

  test('舊版共用快取只隔離，不歸給目前登入者', () async {
    SharedPreferences.setMockInitialValues({
      AccountStorageKeys.legacyCourses: '[{"id":"legacy-course"}]',
      AccountStorageKeys.legacyChapters: '{"chapters":{"old":{}}}',
      AccountStorageKeys.legacyRecent: '{"chapter_id":"old"}',
    });
    await LegacyCacheQuarantine.isolateUnscopedCaches();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AccountStorageKeys.legacyCourses), isNull);
    expect(prefs.getString(AccountStorageKeys.legacyChapters), isNull);
    expect(prefs.getString(AccountStorageKeys.legacyRecent), isNull);
    expect(
      prefs.getString(AccountStorageKeys.quarantineCourses),
      '[{"id":"legacy-course"}]',
    );
    expect(
      prefs.getString(AccountStorageKeys.quarantineChapters),
      '{"chapters":{"old":{}}}',
    );

    await _bind('user-a');
    expect(CourseStore.instance.courses, isEmpty);
    expect(ChapterContentStore.instance.get('old'), isNull);
    expect(RecentSessionStore.instance.session, isNull);
    expect(
      prefs.getString(AccountStorageKeys.quarantineCourses),
      '[{"id":"legacy-course"}]',
    );
  });

  test('登出清除該帳號本機快取，但不刪隔離區', () async {
    SharedPreferences.setMockInitialValues({
      AccountStorageKeys.quarantineCourses: 'keep-me',
    });
    await _bind('user-a');
    ChapterContentStore.instance.save(_chapter('ch1', '即將登出'));
    await _waitForChapterPersist('user-a', 'ch1');
    await ChapterContentStore.instance.clearForLogout();
    await CourseStore.instance.clearForLogout();
    await RecentSessionStore.instance.clearForLogout();
    await ChapterSyncStateStore.instance.clearForLogout();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AccountStorageKeys.chapters('user-a')), isNull);
    expect(prefs.getString(AccountStorageKeys.quarantineCourses), 'keep-me');
  });

  test('延遲回呼的帳號世代在換帳號後失效', () {
    AccountSession.instance.bind('user-a');
    final token = AccountSession.instance.capture();
    expect(AccountSession.instance.isCurrent(token), isTrue);
    AccountSession.instance.bind('user-b');
    expect(AccountSession.instance.isCurrent(token), isFalse);
    AccountSession.instance.blockSync();
    expect(AccountSession.instance.canSync, isFalse);
  });

  test('未同步狀態可在重新綁定後保留', () async {
    await _bind('user-a');
    final local = _chapter('ch-dirty', '尚未上傳');
    await ChapterSyncStateStore.instance.markDirty(
      local.id,
      chapterFingerprint(local),
    );
    await ChapterSyncStateStore.instance.bindUser(null);
    await ChapterSyncStateStore.instance.bindUser('user-a');
    expect(ChapterSyncStateStore.instance.get('ch-dirty')?.dirty, isTrue);
    expect(ChapterSyncStateStore.instance.hasDirty, isTrue);
  });

  test('刻意刪除後重新開啟，不得因雲端較長而救回舊內容', () {
    final synced = _chapter('ch1', '第一段。第二段。第三段。');
    final localDeleted = _chapter('ch1', '第一段。');
    final remote = _chapter('ch1', '第一段。第二段。第三段。');
    final pick = pickChapterVersion(
      chapterId: 'ch1',
      courseName: '測試課',
      local: localDeleted,
      remote: remote,
      lastSyncedHash: chapterFingerprint(synced),
      cloudBaseUpdatedAt: synced.lastUpdated,
      localDirty: true,
    );
    expect(pick.kind, ChapterPickKind.local);
    expect(pick.chapter.segments.first.content, '第一段。');
  });

  test('雙方都修改時保留衝突，不靜默丟棄', () {
    final synced = _chapter('ch1', '共同基準');
    final local = _chapter('ch1', '本機改過');
    final remote = _chapter(
      'ch1',
      '雲端改過',
      updated: DateTime(2026, 12, 23, 11),
    );
    final pick = pickChapterVersion(
      chapterId: 'ch1',
      courseName: '測試課',
      local: local,
      remote: remote,
      lastSyncedHash: chapterFingerprint(synced),
      cloudBaseUpdatedAt: synced.lastUpdated,
      localDirty: true,
    );
    expect(pick.kind, ChapterPickKind.conflict);
    expect(pick.chapter.segments.first.content, '本機改過');
    expect(pick.conflictRemote?.segments.first.content, '雲端改過');
  });

  test('雲端狀態無法確認時禁止覆蓋', () {
    final local = _chapter('ch1', '本機內容');
    final remote = _chapter('ch1', '雲端內容');
    final check = decideCloudOverwrite(
      local: local,
      remote: remote,
      cloudReadable: false,
    );
    expect(check.decision, CloudOverwriteDecision.cloudUnknown);
    expect(check.allowed, isFalse);
    expect(
      canOverwriteCloud(local: local, remote: remote, cloudReadable: false),
      isFalse,
    );
  });

  test('雲端仍停在最後同步基準時，允許上傳本機刪減', () {
    final synced = _chapter('ch1', '完整內容還在雲端');
    final local = _chapter('ch1', '已刪減');
    final check = decideCloudOverwrite(
      local: local,
      remote: synced,
      cloudReadable: true,
      lastSyncedHash: chapterFingerprint(synced),
      cloudBaseUpdatedAt: synced.lastUpdated,
    );
    expect(check.allowed, isTrue);
  });

  test('雲端在同步後又變更時視為衝突', () {
    final synced = _chapter('ch1', '共同基準');
    final local = _chapter('ch1', '本機修改');
    final remote = _chapter(
      'ch1',
      '另一裝置修改',
      updated: DateTime(2026, 12, 23, 12),
    );
    final check = decideCloudOverwrite(
      local: local,
      remote: remote,
      cloudReadable: true,
      lastSyncedHash: chapterFingerprint(synced),
      cloudBaseUpdatedAt: synced.lastUpdated,
    );
    expect(check.decision, CloudOverwriteDecision.conflict);
    expect(check.allowed, isFalse);
  });

  test('內容權重差不再單獨決定版本', () {
    final local = _chapter('ch1', '短');
    final remote = _chapter(
      'ch1',
      '這是一段明顯比較長、舊規則會因為權重差超過五十字而直接採用的雲端內容。'
      '後面再補一段足夠長的文字，確保權重差一定超過五十，但版本取捨仍看同步基準。',
    );
    expect(
      chapterContentWeight(remote) > chapterContentWeight(local) + 50,
      isTrue,
    );
    final pick = pickChapterVersion(
      chapterId: 'ch1',
      courseName: '測試課',
      local: local,
      remote: remote,
      lastSyncedHash: chapterFingerprint(local),
      localDirty: false,
    );
    expect(pick.kind, ChapterPickKind.remote);
    final localWins = pickChapterVersion(
      chapterId: 'ch1',
      courseName: '測試課',
      local: local,
      remote: remote,
      lastSyncedHash: chapterFingerprint(remote),
      localDirty: true,
    );
    expect(localWins.kind, ChapterPickKind.local);
  });

  test('FNV-1a 64 在 Web 可表示的實作下維持標準向量', () {
    expect(fnv1a64(''), 'cbf29ce484222325');
    expect(fnv1a64('a'), 'af63dc4c8601ec8c');
  });
}
