import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/services/account_session.dart';
import 'package:intellect_archive_app/services/closed_event_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AccountSession.instance.bind('user-a');
    await ClosedEventStore.instance.bindUser('user-a');
  });

  tearDown(() async {
    await ClosedEventStore.instance.clearForLogout();
    AccountSession.instance.bind(null);
  });

  test('關閉事件鍵在重新綁定後仍在，且不跨帳號', () async {
    await ClosedEventStore.instance.replace('ch1', {'s1|chrome|e1'});
    await ClosedEventStore.instance.bindUser('user-a');
    expect(ClosedEventStore.instance.keysFor('ch1'), {'s1|chrome|e1'});

    await ClosedEventStore.instance.bindUser('user-b');
    expect(ClosedEventStore.instance.keysFor('ch1'), isEmpty);

    await ClosedEventStore.instance.bindUser('user-a');
    expect(ClosedEventStore.instance.keysFor('ch1'), {'s1|chrome|e1'});
  });

  test('登出只清目前帳號的關閉事件鍵', () async {
    await ClosedEventStore.instance.replace('ch1', {'s1|chrome|e1'});
    await ClosedEventStore.instance.clearForLogout();
    await ClosedEventStore.instance.bindUser('user-a');
    expect(ClosedEventStore.instance.keysFor('ch1'), isEmpty);
  });
}
