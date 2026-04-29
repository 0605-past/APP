class Chapter {
  final String id;
  final String name;
  String content;

  Chapter({required this.id, required this.name, this.content = ""});
}

class Course {
  final String id;
  final String name;
  final String description;
  final List<Chapter> chapters;

  Course({
    required this.id,
    required this.name,
    required this.description,
    required this.chapters,
  });
}
