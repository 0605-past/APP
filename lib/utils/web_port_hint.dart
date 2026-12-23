import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Chrome 版筆記存在「網址 port」專用快取；開發時應固定 8080
const int kPreferredWebPort = 8080;

bool get shouldWarnWebPort => kIsWeb && Uri.base.port != kPreferredWebPort;

void showWebPortHintIfNeeded(BuildContext context) {
  if (!shouldWarnWebPort) return;

  final port = Uri.base.port;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '目前為 localhost:$port，筆記快取與其他 port 不共用。'
          '請用 VS Code F5 啟動（固定 :$kPreferredWebPort）以免內容讀不到。',
        ),
        duration: const Duration(seconds: 10),
      ),
    );
  });
}
