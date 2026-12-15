import 'package:amnezia_proxy_manager/settings/window_placement.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late WindowPlacement placement;
  late _WindowCalls calls;
  const channel = MethodChannel('window_manager');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    calls = _WindowCalls();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, calls.handle);
    WindowPlacement.beforeClose = calls.stop;
    WindowPlacement.tryHideToTray = calls.hide;
    WindowPlacement.tryCloseToTray = calls.hide;
    placement = WindowPlacement(
      await SharedPreferences.getInstance(),
      const Rect.fromLTWH(0, 0, 540, 540),
      'test-window',
    );
  });

  tearDown(() {
    WindowPlacement.beforeClose = null;
    WindowPlacement.afterClose = null;
    WindowPlacement.tryHideToTray = null;
    WindowPlacement.tryCloseToTray = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'Закрытие в трей сохраняет соединение; явный выход завершает его',
    () async {
      await placement.requestClose();
      expect(calls.hidden, 1);
      expect(calls.stopped, 0);
      expect(calls.destroyed, 0);
      placement.onWindowMinimize();
      await Future<void>.delayed(Duration.zero);
      expect(calls.hidden, 2);
      await placement.close();
      expect(calls.stopped, 1);
      expect(calls.destroyed, 1);
    },
  );

  test('Закрытие без сворачивания в трей завершает приложение', () async {
    WindowPlacement.tryCloseToTray = () async => false;
    await placement.requestClose();
    expect(calls.hidden, 0);
    expect(calls.stopped, 1);
    expect(calls.destroyed, 1);
  });
}

class _WindowCalls {
  var stopped = 0, hidden = 0, destroyed = 0;

  Future<void> stop() async {
    stopped++;
  }

  Future<bool> hide() async {
    hidden++;
    return true;
  }

  Future<Object?> handle(MethodCall call) async {
    if (call.method == 'isVisible') return false;
    if (call.method == 'destroy') destroyed++;
    return null;
  }
}
