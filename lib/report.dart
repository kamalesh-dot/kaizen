import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'modules.dart';

/// This week (Monday to today) against the same days of last week.
class ReportPage extends StatelessWidget {
  const ReportPage({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text('Weekly report', style: text.titleMedium)),
      body: FutureBuilder(
        future: SharedPreferences.getInstance(),
        builder: (context, snap) {
          final p = snap.data;
          if (p == null) return const SizedBox();
          final now = DateTime.now();
          Set<String> week(int back) => {for (var i = 0; i < now.weekday; i++) dayKey(DateTime(now.year, now.month, now.day - i - back))};
          final current = week(0), previous = week(7);
          List<Map> read(String k) => (jsonDecode(p.getString(k) ?? '[]') as List).cast<Map>();
          List<Map> within(String k, Set<String> days) => read(k).where((e) => days.contains(e['d'])).toList();
          num sum(Iterable<Map> l, [String k = 'v']) => l.fold<num>(0, (a, e) => a + ((e[k] ?? 0) as num));
          String average(String k, Set<String> days) {
            final list = within(k, days);
            final logged = {for (final e in list) e['d']}.length;
            return logged == 0 ? '-' : short(sum(list) / logged);
          }

          String accuracy(Set<String> days) {
            final list = within('study', days);
            final q = sum(list, 'q');
            return q == 0 ? '-' : '${(sum(list, 'r') * 100 / q).round()}%';
          }

          final habits = read('items').where((i) => i['h'] == true).toList();
          String habitRate(Set<String> days) {
            if (habits.isEmpty) return '-';
            final ticks = habits.fold<int>(0, (a, h) => a + ((h['l'] as List?) ?? const []).where(days.contains).length);
            return '${(ticks * 100 / (habits.length * days.length)).round()}%';
          }

          String money(Set<String> days, bool income) => '₹${short(sum(within('money', days).where((e) => (e['i'] == true) == income)))}';
          final byCategory = <String, num>{};
          for (final e in within('money', current).where((e) => e['i'] != true)) {
            final c = e['c'] as String? ?? 'Other';
            byCategory[c] = (byCategory[c] ?? 0) + (e['v'] as num);
          }
          final categories = byCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

          Widget card(String title, List<(String, String, String)> rows, [List<Widget> extra = const []]) => Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(title, style: text.titleMedium),
                  for (final (label, a, b) in rows) ...[const SizedBox(height: T.s), Text(label, style: text.labelMedium), Text('$a  (last week $b)')],
                  ...extra,
                ]),
              );

          return ListView(padding: const EdgeInsets.all(T.l), children: [
            Text('Monday to today, compared with the same days last week.', style: text.bodyMedium),
            const SizedBox(height: T.m),
            card('Study', [
              ('Minutes', short(sum(within('study', current))), short(sum(within('study', previous)))),
              ('Accuracy', accuracy(current), accuracy(previous)),
            ]),
            card('Habits', [('Completion', habitRate(current), habitRate(previous))]),
            card('Health, average per logged day', [
              ('Steps', average('health', current), average('health', previous)),
              ('Sleep hours', average('sleep', current), average('sleep', previous)),
              ('Water glasses', average('glasses', current), average('glasses', previous)),
            ]),
            card('Finance', [
              ('Spent', money(current, false), money(previous, false)),
              ('Income', money(current, true), money(previous, true)),
            ], [
              for (final c in categories) Text('${c.key}: ₹${short(c.value)}'),
            ]),
          ]);
        },
      ),
    );
  }
}
