import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'modules.dart';

/// Home health box: automatic steps, sleep and 8 glasses of water. Not scored.
class HealthBox extends StatefulWidget {
  const HealthBox({super.key});
  @override
  State<HealthBox> createState() => _HealthBoxState();
}

class _HealthBoxState extends State<HealthBox> {
  SharedPreferences? prefs;
  StreamSubscription<StepCount>? sub;
  String status = '';

  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => prefs = p);
    try {
      if (!(await Permission.activityRecognition.request()).isGranted) {
        if (mounted) setState(() => status = 'Allow physical activity access to count steps');
        return;
      }
      if (!mounted) return;
      sub = Pedometer.stepCountStream.listen(
        (e) => record(e.steps),
        onError: (_) {
          if (mounted) setState(() => status = 'Step sensor not available');
        },
      );
    } catch (_) {
      if (mounted) setState(() => status = 'Step counting unavailable');
    }
  }

  /// The sensor counts since the phone restarted, so only the difference is added.
  void record(int total) {
    final last = prefs!.getInt('stepSensor');
    prefs!.setInt('stepSensor', total);
    if (last == null) return;
    add('health', total >= last ? total - last : total);
  }

  List read(String key) => jsonDecode(prefs?.getString(key) ?? '[]') as List;
  num today(String key) => read(key).where((e) => e['d'] == dayKey(DateTime.now())).fold<num>(0, (a, e) => a + (e['v'] as num));

  /// Keeps one automatic entry per day.
  void add(String key, num by) {
    final list = read(key);
    final d = dayKey(DateTime.now());
    var i = list.indexWhere((e) => e['d'] == d && e['auto'] == true);
    if (i < 0) {
      list.add({'t': key == 'glasses' ? 'Water' : 'Steps', 'v': 0, 'd': d, 'auto': true});
      i = list.length - 1;
    }
    final next = (list[i]['v'] as num) + by;
    list[i]['v'] = next < 0 ? 0 : next;
    prefs!.setString(key, jsonEncode(list));
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final glasses = today('glasses').round();
    return Container(
      padding: const EdgeInsets.all(T.l),
      decoration: BoxDecoration(
        gradient: cardGradient(context),
        borderRadius: BorderRadius.circular(T.radius),
        boxShadow: [BoxShadow(color: C.black.withAlpha(50), blurRadius: 24, offset: const Offset(0, 12))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Health', style: text.titleMedium),
        Text('Steps today: ${today('health').round()}'),
        if (status.isNotEmpty) Text(status, style: text.labelMedium),
        Text('Sleep: ${short(today('sleep'))} h'),
        const SizedBox(height: T.s),
        Text('Water: $glasses of 8 glasses'),
        Wrap(children: [for (var n = 0; n < 8; n++) Icon(n < glasses ? Icons.local_drink : Icons.local_drink_outlined, size: 30)]),
        Row(children: [
          IconButton(tooltip: 'Remove a glass', onPressed: prefs == null || glasses == 0 ? null : () => add('glasses', -1), icon: const Icon(Icons.remove_circle_outline)),
          IconButton(tooltip: 'Add a glass', onPressed: prefs == null ? null : () => add('glasses', 1), icon: const Icon(Icons.add_circle)),
        ]),
      ]),
    );
  }
}
