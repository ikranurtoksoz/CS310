import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class TransportReminderService {
  TransportReminderService._();

  static final TransportReminderService instance = TransportReminderService._();

  static final messengerKey = GlobalKey<ScaffoldMessengerState>();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  final Map<int, Timer> _webTimers = {};

  bool _initialized = false;

  late tz.Location _location;

  Future<void> initialize() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    _location = tz.getLocation('Europe/Istanbul');

    if (kIsWeb) {
      _initialized = true;
      return;
    }

    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      throw UnsupportedError('Reminders are not supported on this platform.');
    }

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );

    final result = await _plugin.initialize(settings: settings);

    if (result != true) {
      throw StateError('Notification initialization failed.');
    }

    _initialized = true;
  }

  Future<bool> requestPermission() async {
    await initialize();

    if (kIsWeb) {
      return true;
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      final notifications = await android?.requestNotificationsPermission();

      if (notifications != true) return false;

      final exact = await android?.requestExactAlarmsPermission();

      return exact == true;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();

      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }

    return false;
  }

  static int reminderId({
    required String userId,
    required String routeKey,
    required String origin,
    required String departureTime,
    required String date,
  }) {
    final key = '$userId|$routeKey|$origin|$departureTime|$date';

    int hash = 0;

    for (final unit in key.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }

    return hash;
  }

  Future<String> todayDate() async {
    await initialize();

    final now = tz.TZDateTime.now(_location);

    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<tz.TZDateTime> reminderTime({
    required String departureTime,
    required int minutesBefore,
  }) async {
    await initialize();

    return calculateReminderTime(
      departureTime: departureTime,
      minutesBefore: minutesBefore,
      now: tz.TZDateTime.now(_location),
    );
  }

  static tz.TZDateTime calculateReminderTime({
    required String departureTime,
    required int minutesBefore,
    required tz.TZDateTime now,
  }) {
    if (![5, 10, 15].contains(minutesBefore)) {
      throw ArgumentError('Invalid reminder interval.');
    }

    final parts = departureTime.split(':');

    if (parts.length != 2) {
      throw const FormatException('Invalid departure time.');
    }

    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1]);

    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      throw const FormatException('Invalid departure time.');
    }

    final departure = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    final scheduled = departure.subtract(Duration(minutes: minutesBefore));

    if (!scheduled.isAfter(now)) {
      throw StateError('The selected reminder time has already passed.');
    }

    return scheduled;
  }

  Future<void> schedule({
    required int id,
    required String routeName,
    required String origin,
    required String departureTime,
    required int minutesBefore,
  }) async {
    final scheduled = await reminderTime(
      departureTime: departureTime,
      minutesBefore: minutesBefore,
    );

    if (!await requestPermission()) {
      throw StateError('Required notification permissions were not granted.');
    }

    final now = tz.TZDateTime.now(_location);

    if (!scheduled.isAfter(now)) {
      throw StateError('The selected reminder time has already passed.');
    }

    final title = '$routeName departure reminder';
    final body = '$routeName from $origin departs at $departureTime.';

    if (kIsWeb) {
      if (messengerKey.currentState == null) {
        throw StateError('Reminder display is not available.');
      }

      _webTimers.remove(id)?.cancel();

      _webTimers[id] = Timer(scheduled.difference(now), () {
        _webTimers.remove(id);

        final departure = scheduled.add(Duration(minutes: minutesBefore));

        if (!tz.TZDateTime.now(_location).isBefore(departure)) {
          return;
        }

        messengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text('$title\n$body'),
            duration: const Duration(seconds: 15),
          ),
        );
      });

      return;
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'transport_reminders',
        'Transport Reminders',
        channelDescription: 'Shuttle and KM18 departure reminders',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduled,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  Future<void> cancel(int id) async {
    await initialize();

    if (kIsWeb) {
      _webTimers.remove(id)?.cancel();
      return;
    }

    await _plugin.cancel(id: id);
  }

  Future<bool> isScheduled(int id) async {
    await initialize();

    if (kIsWeb) {
      return _webTimers[id]?.isActive ?? false;
    }

    final pending = await _plugin.pendingNotificationRequests();

    return pending.any((notification) => notification.id == id);
  }

  Future<void> cancelAllReminders() async {
    for (final timer in _webTimers.values) {
      timer.cancel();
    }

    _webTimers.clear();

    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      await initialize();
      await _plugin.cancelAllPendingNotifications();
    }
  }
}
