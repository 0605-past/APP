import 'package:flutter/material.dart';
import '../models/speech_segment.dart';
import 'notebook_line.dart';

/// 文稿區域 Widget - 用於顯示語音片段列表
class TranscriptZone extends StatelessWidget {
  final List<SpeechSegment> segments;
  final bool isRecording;
  final String liveText;
  final ScrollController scrollController;

  const TranscriptZone({
    super.key,
    required this.segments,
    required this.isRecording,
    required this.liveText,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    final int totalItems = segments.length + (isRecording ? 1 : 0);

    return Expanded(
      flex: 6,
      child: Container(
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: ListView.builder(
            controller: scrollController,
            itemCount: totalItems,
            itemBuilder: (context, index) {
              if (index < segments.length) {
                final segment = segments[index];
                return NotebookLine(
                  content: segment.content,
                  isLive: false,
                  status: segment.status,
                  isFirst: index == 0,
                );
              }

              return NotebookLine(
                content: liveText.isEmpty ? '正在聽取…' : liveText,
                isLive: true,
                isFirst: segments.isEmpty,
              );
            },
          ),
        ),
      ),
    );
  }
}
