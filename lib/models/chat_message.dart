import 'chat_source.dart';

/// 表示一個聊天訊息
class ChatMessage {
  final String role; // "user" 或 "ai"
  final String content;
  final DateTime timestamp;
  final List<ChatSource> sources;
  final bool chapterQa;

  ChatMessage({
    required this.role,
    required this.content,
    required this.timestamp,
    this.sources = const [],
    this.chapterQa = false,
  });

  /// 檢查是否為使用者訊息
  bool get isUserMessage => role == "user";

  /// 檢查是否為 AI 訊息
  bool get isAiMessage => role == "ai";

  /// 從 Map 轉換為 ChatMessage 物件
  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final rawSources = json['sources'] as List<dynamic>?;
    return ChatMessage(
      role: json['role'] as String,
      content: json['content'] as String,
      timestamp: DateTime.parse(
        json['timestamp'] as String? ?? DateTime.now().toIso8601String(),
      ),
      sources: rawSources
              ?.whereType<Map<String, dynamic>>()
              .map(ChatSource.fromJson)
              .where((s) => s.isValid)
              .toList() ??
          const [],
    );
  }

  /// 轉換為 Map (用於存儲或 API 請求)
  Map<String, dynamic> toJson() {
    return {
      'role': role,
      'content': content,
      'timestamp': timestamp.toIso8601String(),
      if (sources.isNotEmpty)
        'sources': sources
            .map(
              (s) => {
                'type': s.type,
                'label': s.label,
                if (s.snippet != null) 'snippet': s.snippet,
              },
            )
            .toList(),
    };
  }

  @override
  String toString() =>
      'ChatMessage(role: $role, content: $content, timestamp: $timestamp)';
}
