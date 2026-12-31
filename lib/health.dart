import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'modules.dart';

const metrics = [
  Module('water', 'Water', 'ml', Icons.water_drop),
  Module('sleep', 'Sleep', 'h', Icons.bedtime),
  Module('weight', 'Weight', 'kg', Icons.monitor_weight),
  Module('health', 'Steps', 'steps', Icons.directions_walk),
];

class HealthPage extends StatefulWidget {
  const HealthPage({super.key});
  @override
  State<HealthPage> createState() => _HealthPageState();
}

class _HealthPageState extends State<HealthPage> {
  SharedPreferences? prefs;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => prefs = p);
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: Text('Health', style: text.titleMedium)),
      body: ListView(padding: const EdgeInsets.all(T.l), children: [
        for (final m in metrics)
          Builder(builder: (context) {
            final list = (jsonDecode(prefs?.getString(m.name) ?? '[]') as List).cast<Map<String, dynamic>>();
            final week = [
              for (var i = 6; i >= 0; i--)
                daily(list, m, dayKey(DateTime(now.year, now.month, now.day - i)))
            ];
            final latest = list.isEmpty ? 0.0 : (list.last['v'] as num).toDouble();
            return Card(
              margin: const EdgeInsets.only(bottom: T.m),
              color: Theme.of(context).colorScheme.surfaceContainer,
              child: InkWell(
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => ModulePage(m)));
                  if (mounted) setState(() {});
                },
                child: Padding(
                  padding: const EdgeInsets.all(T.l),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [Icon(m.icon), const SizedBox(width: T.s), Text(m.title, style: text.titleMedium)]),
                    Text(m.name == 'weight' ? 'Latest ${short(latest)} kg' : 'Today ${short(week.last)} ${m.unit}', style: text.headlineMedium),
                    const SizedBox(height: T.m),
                    Bars(week, labels: [for (var i = 6; i >= 0; i--) const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][DateTime(now.year, now.month, now.day - i).weekday - 1]]),
                  ]),
                ),
              ),
            );
          }),
        const Text('Tap a card to add or edit entries.'),
      ]),
    );
  }
}

/// Weight takes the day's last reading; everything else adds up.
double daily(List<Map<String, dynamic>> list, Module m, String day) {
  final values = [for (final e in list) if (e['d'] == day) (e['v'] as num).toDouble()];
  if (values.isEmpty) return 0;
  return m.name == 'weight' ? values.last : values.fold(0.0, (a, b) => a + b);
}
