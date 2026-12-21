import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/widgets/note_camera_capture_dialog.dart';

void main() {
  testWidgets('拍攝視窗會顯示標題與取消', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showNoteCameraCaptureDialog(context),
              child: const Text('開啟拍攝'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('開啟拍攝'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('拍攝投影片或白板'), findsOneWidget);
    expect(find.text('取消'), findsOneWidget);
    expect(find.text('拍攝'), findsOneWidget);
    expect(find.textContaining('這個平台請使用系統相機'), findsOneWidget);
  });
}
