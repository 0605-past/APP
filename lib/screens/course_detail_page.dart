import 'package:flutter/material.dart';
import '../models/course.dart';
import '../main.dart'; // 暫時指向你的編輯器頁面

class CourseDetailPage extends StatelessWidget {
  final Course course;
  CourseDetailPage({required this.course});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(course.name)),
      body: Column(
        children: [
          ListTile(
            title: Text("課程描述", style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(course.description),
          ),
          Divider(),
          Expanded(
            child: ListView.builder(
              itemCount: course.chapters.length,
              itemBuilder: (context, index) {
                final chapter = course.chapters[index];
                return ListTile(
                  leading: Icon(Icons.description),
                  title: Text(chapter.name),
                  trailing: Icon(Icons.chevron_right),
                  onTap: () {
                    // 點擊後進入編輯器 (SpeechEditorScreen)
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => SpeechEditorScreen(),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: ElevatedButton(
              onPressed: () {
                /* 實作新增章節邏輯 */
              },
              child: Text("新增章節檔案"),
            ),
          ),
        ],
      ),
    );
  }
}
