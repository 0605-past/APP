import 'package:flutter/material.dart';
import '../models/course.dart';
import 'course_detail_page.dart';

class HomePage extends StatelessWidget {
  // 模擬一些預設課程數據
  final List<Course> courses = [
    Course(
      id: "1777416181884",
      name: "作業系統",
      description: "探討核心、進程與記憶體管理",
      chapters: [
        Chapter(id: "ch1", name: "第一章：緒論"),
        Chapter(id: "ch2", name: "第二章：系統結構"),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("我的課程")),
      body: GridView.builder(
        padding: EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        itemCount: courses.length,
        itemBuilder: (context, index) {
          final course = courses[index];
          return Card(
            elevation: 4,
            child: InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => CourseDetailPage(course: course),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.book, size: 50, color: Colors.blue),
                  SizedBox(height: 10),
                  Text(
                    course.name,
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
