import 'dart:convert';

import 'package:flutter/services.dart';

import 'alarm.dart';
import 'dose.dart';

/// Talks to MainActivity.kt.
class Native {
  static const _channel = MethodChannel('note_alarm/native');

  static Future<List<Alarm>> list() async {
    final json = await _channel.invokeMethod<String>('list');
    return (jsonDecode(json!) as List)
        .map((e) => Alarm.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<Alarm> save(Alarm alarm) async {
    final json = await _channel.invokeMethod<String>('save', jsonEncode(alarm.toJson()));
    return Alarm.fromJson(jsonDecode(json!) as Map<String, dynamic>);
  }

  static Future<void> delete(int id) => _channel.invokeMethod('delete', id);

  static Future<Alarm?> setEnabled(int id, bool enabled) async {
    final json = await _channel.invokeMethod<String>('setEnabled', {'id': id, 'enabled': enabled});
    return json == null ? null : Alarm.fromJson(jsonDecode(json) as Map<String, dynamic>);
  }

  /// Every taken or skipped dose, oldest first.
  static Future<List<Dose>> doses() async {
    final json = await _channel.invokeMethod<String>('doses');
    return (jsonDecode(json!) as List).map((e) => Dose.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Records the dose of [medId] due at [dueAt] as taken (or skipped). Stops its reminder if it went off.
  static Future<void> logDose(int medId, DateTime? dueAt, {bool skipped = false}) => _channel.invokeMethod(
    'logDose',
    {'medId': medId, 'dueAt': dueAt?.millisecondsSinceEpoch, 'skipped': skipped},
  );

  static Future<void> unlogDose(Dose dose) => _channel.invokeMethod('unlogDose', {
    'medId': dose.medId,
    'dueAt': dose.dueAt?.millisecondsSinceEpoch,
    'at': dose.at.millisecondsSinceEpoch,
  });

  /// Rings a sample alarm in [seconds] seconds, to check that it shows up properly on this phone.
  static Future<void> test(int seconds) => _channel.invokeMethod('test', seconds);

  static Future<Map<String, dynamic>> status() async =>
      Map<String, dynamic>.from(await _channel.invokeMethod<Map>('status') ?? const {});

  static Future<bool> requestNotifications() async =>
      await _channel.invokeMethod<bool>('requestNotifications') ?? false;

  /// Default snooze length, used by the Snooze button on the ring screen and in the notification.
  static Future<int> getSnoozeMinutes() async => await _channel.invokeMethod<int>('getSnoozeMinutes') ?? 60;

  static Future<void> setSnoozeMinutes(int minutes) => _channel.invokeMethod('setSnoozeMinutes', minutes);

  /// The app's own language ('en', 'tr'), '' when it follows the phone. Android 13+ only.
  static Future<String> getLanguage() async =>
      (await _channel.invokeMethod<String>('getLanguage') ?? '').split('-').first;

  /// '' to follow the phone again. The app (and the ring screen) switch language right away.
  static Future<void> setLanguage(String language) => _channel.invokeMethod('setLanguage', language);

  /// Opens a settings screen: notifications, fullScreen, overlay, battery, exactAlarm, sound,
  /// xiaomiAutostart, xiaomiPermissions or appInfo.
  static Future<void> open(String screen) => _channel.invokeMethod('open', screen);
}
