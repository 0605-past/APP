import 'package:flutter/material.dart';

/// 錄音頭部 Widget - 顯示錄音狀態和控制按鈕
class RecordingHeader extends StatelessWidget {
  final bool isRecording;
  final bool isProcessing;
  final bool hasSegments;
  final VoidCallback onToggleRecording;
  final VoidCallback onSave;

  const RecordingHeader({
    super.key,
    required this.isRecording,
    required this.isProcessing,
    required this.hasSegments,
    required this.onToggleRecording,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      color: Colors.white,
      child: Row(
        children: [
          Icon(
            Icons.circle,
            color: isRecording ? Colors.red : Colors.grey,
            size: 12,
          ),
          const SizedBox(width: 8),
          Text(isRecording ? "錄音進行中" : "錄音已停止"),
          const Spacer(),
          if (!isRecording && hasSegments)
            Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: IconButton(
                onPressed: isProcessing ? null : onSave,
                icon: const Icon(Icons.cloud_upload, color: Colors.indigo),
                tooltip: "儲存到雲端",
              ),
            ),
          ElevatedButton.icon(
            onPressed: onToggleRecording,
            icon: Icon(isRecording ? Icons.stop : Icons.mic),
            label: Text(isRecording ? "停止錄音" : "開始錄音"),
            style: ElevatedButton.styleFrom(
              backgroundColor: isRecording ? Colors.redAccent : Colors.indigo,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
