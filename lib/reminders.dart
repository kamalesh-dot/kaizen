import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as data;
import 'package:timezone/timezone.dart' as tz;
import 'modules.dart';
import 'planner.dart';

final _plugin = FlutterLocalNotificationsPlugin();

Future<void> initReminders() async {
  data.initializeTimeZones();
  await _plugin.initialize(const InitializationSettings(android: AndroidInitializationSettings('kaizen_k')));
}

Future<void> askPermission() async {
  await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
}

Future<void> _queue = Future.value();

/// Rebuilds every reminder, one rebuild at a time.
Future<void> syncReminders(SharedPreferences p) =>
    _queue = _queue.then((_) => _sync(p)).catchError((Object e) => debugPrint('Reminders: $e'));

Future<void> _add(int id, String title, String body, DateTime when) async {
  if (!when.isAfter(DateTime.now())) return;
  await _plugin.zonedSchedule(
    id,
    title,
    body,
    tz.TZDateTime.from(when, tz.UTC),
    const NotificationDetails(android: AndroidNotificationDetails('reminders', 'Reminders', importance: Importance.high, priority: Priority.high)),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
  );
}

Future<void> _sync(SharedPreferences p) async {
  await _plugin.cancelAll();
  var id = 0;
  for (final key in ['routine:home', 'routine:bike']) {
    for (final i in jsonDecode(p.getString(key) ?? '[]') as List) {
      final log = i['log'] as List;
      if (log.isEmpty) continue;
      final last = DateTime.parse(log.last as String);
      final when = DateTime(last.year, last.month, last.day + (i['every'] as int) - 1, 9);
      await _add(id++, 'Due tomorrow', i['n'] as String, when);
    }
  }

  // Next 7 days: scheduled tasks at their time (9 AM if none), self-care checklist at 8 PM.
  final plans = plansFrom(p);
  final care = jsonDecode(p.getString('routine:selfcare') ?? '[]') as List;
  final sunday = jsonDecode(p.getString('routine:sunday') ?? '[]') as List;
  final now = DateTime.now();
  for (var d = 0; d < 7; d++) {
    final day = DateTime(now.year, now.month, now.day + d);
    final key = dayKey(day);
    for (final x in plans) {
      if (!occurs(x as Map, day) || (x['done'] as List).contains(key)) continue;
      final time = (x['h'] as String? ?? '09:00').split(':');
      await _add(id++, x['k'] as String, x['n'] as String, DateTime(day.year, day.month, day.day, int.parse(time[0]), int.parse(time[1])));
    }
    if (day.weekday == 7 && sunday.any((i) => !(i['log'] as List).contains(key))) {
      await _add(id++, 'Sunday routine', 'Your Sunday tasks are ready', DateTime(day.year, day.month, day.day, 9));
    }
    final left = care.where((i) => !(i['log'] as List).contains(key)).length;
    if (left > 0) await _add(id++, 'Self-care', '$left to do today', DateTime(day.year, day.month, day.day, 20));
  }
}
