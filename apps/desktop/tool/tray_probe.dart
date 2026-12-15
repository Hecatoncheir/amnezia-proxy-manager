// Нативная проверка трея без профилей и пользовательских настроек.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';
import 'package:amnezia_proxy_manager/settings/tray_cubit.dart';
import 'package:amnezia_proxy_manager/settings/window_placement.dart';
import 'package:amnezia_proxy_manager/settings/window_geometry.dart';

Future<void> main(List<String> arguments) async {
  WidgetsFlutterBinding.ensureInitialized();
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({
    'tray-probe': WindowGeometry(
      const Rect.fromLTWH(40, 40, 540, 540),
      maximized: true,
    ).encode(),
  });
  await WindowPlacement.initialize(
    preferenceKey: 'tray-probe',
    showWindow: false,
  );
  runApp(const SizedBox());
  final tray = TrayCubit();
  final report = <String, Object?>{};
  try {
    await tray.start(hidden: true);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    report['trayReady'] = tray.state.ready;
    report['hiddenAtStart'] = !await windowManager.isVisible();
    await tray.open();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    report['opened'] = await windowManager.isVisible();
    report['maximizedRestored'] = await windowManager.isMaximized();
    await tray.hide();
    report['hiddenAgain'] = !await windowManager.isVisible();
    final preferences = await SharedPreferences.getInstance();
    report['maximizedSaved'] =
        WindowGeometry.decode(preferences.getString('tray-probe'))?.maximized ==
        true;
    await _checkNativeClose(tray, report, arguments);
    await _checkExit(tray, report, arguments);
  } catch (error) {
    await File(arguments.first)
        .writeAsString(jsonEncode({'error': error.runtimeType.toString()}));
    exit(1);
  }
}

Future<void> _checkNativeClose(
  TrayCubit tray,
  Map<String, Object?> report,
  List<String> arguments,
) async {
  var cleanupCalled = false;
  WindowPlacement.beforeClose = () async {
    cleanupCalled = true;
  };
  WindowPlacement.tryCloseToTray = () => tray.minimizeIfEnabled(true);
  await tray.open();
  if (arguments.contains('--native-button')) {
    await _waitForCloseButton(tray, arguments.first);
  } else {
    await windowManager.close();
  }
  await Future<void>.delayed(const Duration(milliseconds: 400));
  report['nativeCloseHidesWindow'] = !await windowManager.isVisible();
  report['nativeCloseKeepsTray'] = tray.state.ready && tray.state.hidden;
  report['nativeCloseKeepsConnection'] = !cleanupCalled;
  await tray.open();
  report['openedAfterNativeClose'] = await windowManager.isVisible();
}

Future<void> _checkExit(
  TrayCubit tray,
  Map<String, Object?> report,
  List<String> arguments,
) async {
  var cleanupCalls = 0;
  WindowPlacement.beforeClose = () async {
    cleanupCalls++;
  };
  WindowPlacement.afterClose = () async {
    await tray.close();
    report['exitCleansUpOnce'] = cleanupCalls == 1;
    report['success'] = report.values.every((value) => value == true);
    await File(arguments.first).writeAsString(jsonEncode(report));
  };
  if (arguments.contains('--close-disabled')) {
    WindowPlacement.tryCloseToTray = () async => false;
    await windowManager.close();
    return;
  }
  await tray.exitApplication();
}

Future<void> _waitForCloseButton(TrayCubit tray, String report) async {
  await windowManager.setTitle('Проверка закрытия в трей');
  await File('$report.ready').writeAsString('ready');
  final deadline = DateTime.now().add(const Duration(seconds: 90));
  while (!tray.state.hidden) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('Не получено событие закрытия окна');
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}
