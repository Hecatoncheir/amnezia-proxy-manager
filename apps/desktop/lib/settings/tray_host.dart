import 'dart:io';

import 'package:dbus/dbus.dart';

/// В Linux нужна не только шина D-Bus, но и панель, отображающая значки.
Future<bool> trayHostAvailable({bool waitForHost = false}) async {
  if (!Platform.isLinux) return true;
  final client = DBusClient.session();
  try {
    final watcher = DBusRemoteObject(
      client,
      name: 'org.kde.StatusNotifierWatcher',
      path: DBusObjectPath('/StatusNotifierWatcher'),
    );
    return await _checkTrayHost(watcher, waitForHost: waitForHost);
  } finally {
    await client.close();
  }
}

Future<bool> _checkTrayHost(
  DBusRemoteObject watcher, {
  required bool waitForHost,
}) async {
  const timeout = Duration(seconds: 3);
  const interval = Duration(milliseconds: 200);
  final elapsed = Stopwatch()..start();
  var remaining = timeout;
  // При входе в систему панель может появиться позже приложения.
  while (remaining > Duration.zero) {
    if (await _isHostRegistered(watcher, remaining)) return true;
    if (!waitForHost) return false;
    await Future<void>.delayed(interval);
    remaining = timeout - elapsed.elapsed;
  }
  return false;
}

Future<bool> _isHostRegistered(
  DBusRemoteObject watcher,
  Duration timeout,
) async {
  try {
    final value = await watcher
        .getProperty(
          'org.kde.StatusNotifierWatcher',
          'IsStatusNotifierHostRegistered',
          signature: DBusSignature('b'),
        )
        .timeout(timeout);
    return value.asBoolean();
  } catch (_) {
    return false;
  }
}
