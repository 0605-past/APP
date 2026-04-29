import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:http/http.dart' as http;
import 'screens/home_page.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.blue),
      home: HomePage(),
    );
  }
}

class SpeechEditorScreen extends StatefulWidget {
  const SpeechEditorScreen({super.key});
  @override
  State<SpeechEditorScreen> createState() => _SpeechEditorScreenState();
}

class _SpeechEditorScreenState extends State<SpeechEditorScreen> {
  // 核心狀態
  final SpeechToText _speechToText = SpeechToText();
  final TextEditingController _controller = TextEditingController();
  bool _isRecording = false;
  WebSocketChannel? _channel;

  // 假設目前的課程 ID (對應你之前 React 的 currentFile.id)
  final String _currentSessionId = "1777416181884";

  @override
  void initState() {
    super.initState();
    _initWebSocket();
  }

  // 💡 初始化 WebSocket 連線 (對應 React 的 useEffect)
  void _initWebSocket() {
    _channel = WebSocketChannel.connect(Uri.parse('ws://127.0.0.1:8000/ws'));
    _channel!.stream.listen((data) {
      // 只有在錄製狀態時才接收並填入
      if (!_isRecording) return;

      final parts = data.toString().split(':');
      if (parts.length >= 2 && parts[0] == _currentSessionId) {
        setState(() {
          _controller.text += "${parts.sublist(1).join(':')}\n";
        });
      }
    });
  }

  // 💡 啟動/停止錄音邏輯 (對應 React 的 toggleRecording)
  void _toggleRecording() async {
    if (!_isRecording) {
      bool available = await _speechToText.initialize();
      if (available) {
        setState(() => _isRecording = true);
        _speechToText.listen(
          localeId: 'zh_TW',
          onResult: (result) {
            if (result.finalResult) {
              _sendToBackend(result.recognizedWords);
            }
          },
        );
      }
    } else {
      setState(() => _isRecording = false);
      _speechToText.stop();
    }
  }

  // 💡 發送辨識文字到後端 (對應 React 的 sendToBackend)
  Future<void> _sendToBackend(String text) async {
    try {
      final url = Uri.parse('http://127.0.0.1:8000/upload_draft');
      final request = http.MultipartRequest('POST', url)
        ..fields['text'] = text
        ..fields['session_id'] = _currentSessionId
        ..fields['timestamp'] = (DateTime.now().millisecondsSinceEpoch / 1000)
            .toString();

      await request.send();
    } catch (e) {
      print("發送失敗: $e");
    }
  }

  @override
  void dispose() {
    _channel?.sink.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("作業系統"),
        actions: [
          // 💡 錄入開關按鈕
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: ElevatedButton.icon(
              onPressed: _toggleRecording,
              icon: Icon(_isRecording ? Icons.stop : Icons.mic),
              label: Text(_isRecording ? "停止錄入" : "開始錄入"),
              style: ElevatedButton.styleFrom(
                backgroundColor: _isRecording ? Colors.red : Colors.green,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: TextField(
          controller: _controller,
          maxLines: null, // 自動換行
          decoration: InputDecoration(
            hintText: _isRecording ? "錄入中...請說話" : "等待語音辨識或開始輸入...",
            border: InputBorder.none,
          ),
          style: const TextStyle(fontSize: 18),
        ),
      ),
    );
  }
}
