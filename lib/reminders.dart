import 'dart:convert';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as data;
import 'package:timezone/timezone.dart' as tz;

final _plugin = FlutterLocalNotificationsPlugin();

Future<void> initReminders() async {
  data.initializeTimeZones();
  await _plugin.initialize(const InitializationSettings(android: AndroidInitializationSettings('kaizen_k')));
}

Future<void> askPermission() async {
  await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
}

/// Rebuilds every reminder: 9 AM on the day before each maintenance item is due.
Future<void> syncReminders(SharedPreferences p) async {
  await _plugin.cancelAll();
  var id = 0;
  for (final key in ['routine:home', 'routine:bike']) {
    for (final i in jsonDecode(p.getString(key) ?? '[]') as List) {
      final log = i['log'] as List;
      if (log.isEmpty) continue;
      final last = DateTime.parse(log.last as String);
      final when = DateTime(last.year, last.month, last.day + (i['every'] as int) - 1, 9);
      if (!when.isAfter(DateTime.now())) continue;
      await _plugin.zonedSchedule(
        id++,
        'Due tomorrow',
        i['n'] as String,
        tz.TZDateTime.from(when, tz.UTC),
        const NotificationDetails(android: AndroidNotificationDetails('maintenance', 'Maintenance reminders', importance: Importance.high, priority: Priority.high)),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
