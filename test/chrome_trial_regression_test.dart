import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/services/api_service.dart';
import 'package:intellect_archive_app/services/speech_recording_service.dart';
import 'package:intellect_archive_app/viewmodels/editor_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('same-millisecond speech segments keep distinct ids', () {
    final vm = EditorViewModel(apiService: ApiService());
    vm.startDraft();
    for (var i = 0; i < 8; i++) {
      vm.addSpeechSegment(
        '段落$i',
        '段落$i',
        sessionId: 'chrome-test',
        source: 'chrome',
        eventId: 'chrome-test:1:$i',
      );
    }
    final ids = vm.segments.map((segment) => segment.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
    vm.dispose();
  });

  test('chrome trial revisions stay one preview until pause', () {
    final vm = EditorViewModel(apiService: ApiService());
    vm.startDraft();
    final service = SpeechRecordingService(
      onTextUpdated: (_) {},
      onStatusChanged: (_) {},
      onSegmentCommitted: (
        content,
        fullContext, {
        replaceLast = false,
        dropBefore = 0,
        audioStart,
        audioEnd,
        sessionId,
        source,
        eventId,
        eventRevision,
        isFinal = true,
      }) {
        vm.addSpeechSegment(
          content,
          fullContext,
          sessionId: sessionId,
          source: source,
          eventId: eventId,
          eventRevision: eventRevision,
          isFinal: isFinal,
        );
      },
    );
    service.beginChromeSessionForTest();

    const results = [
      '今',
      '今天',
      '今天我',
      '今天我們',
      '今天我們先',
      '今天我們先看',
      '今天我們先看作',
      '今天我們先看作業',
      '今天我們先看作業系',
      '今天我們先看作業系統',
      '今天我們先看作業系統裡',
      '今天我們先看作業系統裡的',
      '今天我們先看作業系統裡的世',
      '今天我們先看作業系統裡的世界',
      '今天我們先看作業系統裡的世界時',
      '今天我們先看作業系統裡的時節時節',
      '今天我們先看作業系統裡的時節時節有',
      '今天我們先看作業系統裡的時節時節有4',
      '今天我們先看作業系統裡的時節時節有4個',
      '今天我們先看作業系統裡的時節時節有四個不',
      '今天我們先看作業系統裡的時節時節有4個標',
      '今天我們先看作業系統裡的時節時節有四個不要',
      '今天我們先看作業系統裡的時節時節有4個標',
      '今天我們先看作業系統裡的時節時節有四個不要條',
      '今天我們先看作業系統裡的時節時節有四個不要條件',
      '今天我們先看作業系統裡的世界時間有四個不要條件',
    ];
    for (final result in results) {
      service.handleChromeResultForTest(result);
      service.handleChromeResultForTest(result);
    }

    expect(vm.segments, isEmpty);
    service.flushChromePauseForTest();
    expect(vm.segments, hasLength(1));
    expect(vm.segments.single.content, '今天我們先看作業系統裡的世界時間有四個不要條件');

    service.dispose();
    vm.dispose();
  });

  test('paused chrome sentences that only change one word both stay', () {
    final vm = EditorViewModel(apiService: ApiService());
    vm.startDraft();
    final service = SpeechRecordingService(
      onTextUpdated: (_) {},
      onStatusChanged: (_) {},
      onSegmentCommitted: (
        content,
        fullContext, {
        replaceLast = false,
        dropBefore = 0,
        audioStart,
        audioEnd,
        sessionId,
        source,
        eventId,
        eventRevision,
        isFinal = true,
      }) {
        vm.addSpeechSegment(
          content,
          fullContext,
          sessionId: sessionId,
          source: source,
          eventId: eventId,
          eventRevision: eventRevision,
          isFinal: isFinal,
        );
      },
    );
    service.beginChromeSessionForTest();
    service.handleChromeResultForTest('我們先看第一個例子');
    service.flushChromePauseForTest();
    service.handleChromeResultForTest('我們先看第二個例子');
    service.flushChromePauseForTest();

    expect(
      vm.segments.map((segment) => segment.content).toList(),
      ['我們先看第一個例子', '我們先看第二個例子'],
    );

    service.dispose();
    vm.dispose();
  });
}
