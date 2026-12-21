import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/main.dart';

void main() {
  testWidgets('啟動後顯示登入畫面', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(find.text('智慧課堂筆記'), findsOneWidget);
    expect(find.text('登入你的帳戶'), findsOneWidget);
  });
}
