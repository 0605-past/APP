/// 帳號相關本機鍵。舊版共用鍵只用於隔離，不得直接當成目前登入者的資料。
class AccountStorageKeys {
  static const legacyCourses = 'courses_v2';
  static const legacyChapters = 'chapter_contents_v1';
  static const legacyRecent = 'recent_session_v1';

  static const quarantineCourses = 'quarantine_unscoped_courses_v2';
  static const quarantineChapters = 'quarantine_unscoped_chapter_contents_v1';
  static const quarantineRecent = 'quarantine_unscoped_recent_session_v1';

  static String courses(String userId) => 'courses_v3_$userId';
  static String chapters(String userId) => 'chapter_contents_v2_$userId';
  static String recent(String userId) => 'recent_session_v2_$userId';
  static String syncState(String userId) => 'chapter_sync_v1_$userId';
  static String closedEvents(String userId) => 'closed_events_v1_$userId';
}
