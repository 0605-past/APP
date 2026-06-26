import 'package:flutter/material.dart';
import '../models/chat_message.dart';
import 'chat_bubble.dart';

/// 精煉區域 Widget - 用於 AI 修正和問答
class RefinementZone extends StatelessWidget {
  final List<ChatMessage> chatHistory;
  final bool isProcessing;
  final bool canApplyCorrection;
  final TextEditingController controller;
  final ScrollController scrollController;
  final VoidCallback onApplyCorrection;
  final VoidCallback onAskQuestion;

  const RefinementZone({
    super.key,
    required this.chatHistory,
    required this.isProcessing,
    required this.canApplyCorrection,
    required this.controller,
    required this.scrollController,
    required this.onApplyCorrection,
    required this.onAskQuestion,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: 4,
      child: Container(
        padding: const EdgeInsets.all(16),
        color: const Color(0xFFFBF9FA),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 標題區域
            Row(
              children: const [
                Icon(Icons.psychology, color: Colors.indigo),
                SizedBox(width: 8),
                Text(
                  "知識精煉與智慧問答",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // 聊天記錄區域
            Expanded(
              child: chatHistory.isEmpty
                  ? Center(
                      child: Text(
                        "尚未開始對話\n請在下方輸入指令或提問",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.grey.shade400,
                          height: 1.5,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: scrollController,
                      itemCount: chatHistory.length,
                      itemBuilder: (context, index) {
                        final message = chatHistory[index];
                        return ChatBubble(
                          content: message.content,
                          isUser: message.isUserMessage,
                        );
                      },
                    ),
            ),
            const SizedBox(height: 12),
            // 輸入框與按鈕區域
            Stack(
              children: [
                TextField(
                  controller: controller,
                  maxLines: 4,
                  minLines: 2,
                  enabled: !isProcessing,
                  decoration: InputDecoration(
                    hintText: "輸入修正指令（點左鈕修正）或向課堂提問（點右鈕對話）...",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    fillColor: Colors.white,
                    filled: true,
                    contentPadding: const EdgeInsets.fromLTRB(15, 15, 15, 65),
                  ),
                  style: const TextStyle(fontSize: 15, height: 1.5),
                ),
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filled(
                        onPressed: (isProcessing || !canApplyCorrection)
                            ? null
                            : onApplyCorrection,
                        icon: const Icon(Icons.auto_fix_high, size: 20),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.indigo,
                          foregroundColor: Colors.white,
                        ),
                        tooltip: "一鍵知識精煉(重寫)",
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 40,
                        height: 40,
                        child: FloatingActionButton(
                          onPressed: isProcessing ? null : onAskQuestion,
                          backgroundColor: Colors.teal,
                          elevation: 2,
                          heroTag: "qa_btn",
                          child: isProcessing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.send,
                                  color: Colors.white,
                                  size: 18,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    // Note: 呼叫方負責 dispose
  }
}
