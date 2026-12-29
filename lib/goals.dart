import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'main.dart';
import 'modules.dart';

class GoalsPage extends StatefulWidget {
  const GoalsPage({super.key});
  @override
  State<GoalsPage> createState() => _GoalsPageState();
}

class _GoalsPageState extends State<GoalsPage> {
  SharedPreferences? prefs;
  List goals = [];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        prefs = p;
        goals = jsonDecode(p.getString('goals') ?? '[]') as List;
      });
    });
  }

  void change(VoidCallback f) {
    setState(f);
    prefs!.setString('goals', jsonEncode(goals));
  }

  double progress(Map g) {
    final steps = (g['s'] as List?) ?? const [];
    if (steps.isEmpty) return (g['v'] as num) / 100;
    return steps.where((s) => s['done'] == true).length / steps.length;
  }

  Future<String?> ask(String title) async {
    var value = '';
    final result = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: TextFormField(autofocus: true, onChanged: (v) => value = v),
        actions: [FilledButton(onPressed: () => Navigator.pop(c, value.trim()), child: const Text('Save'))],
      ),
    );
    return mounted && result != null && result.isNotEmpty ? result : null;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final average = goals.isEmpty ? 0.0 : goals.fold(0.0, (a, g) => a + progress(g as Map)) / goals.length;
    return Scaffold(
      appBar: AppBar(title: Text('Goals', style: text.titleMedium)),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add goal',
        onPressed: prefs == null
            ? null
            : () async {
                final name = await ask('New goal');
                if (name != null) change(() => goals.add({'t': name, 'v': 0, 'd': dayKey(DateTime.now()), 's': []}));
              },
        child: const Icon(Icons.add),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.l, T.m, T.l, 96), children: [
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: average),
            duration: T.motion(context, T.slow),
            curve: T.curve,
            builder: (_, v, __) => CustomPaint(
              painter: Ring(v),
              child: SizedBox.square(dimension: 220, child: Center(child: Text('${(v * 100).round()}%', style: text.headlineMedium))),
            ),
          ),
        ),
        for (final g in goals)
          ExpansionTile(
            key: ObjectKey(g),
            title: Text(g['t'] as String, style: text.titleMedium),
            subtitle: LinearProgressIndicator(value: progress(g as Map), minHeight: 10, backgroundColor: C.silver),
            children: [
              for (final s in (g['s'] as List?) ?? const [])
                CheckboxListTile(title: Text(s['n'] as String), value: s['done'] == true, onChanged: (v) => change(() => s['done'] = v)),
              OverflowBar(children: [
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface),
                  onPressed: () async {
                    final name = await ask('New milestone');
                    if (name != null) change(() => g['s'] = [...?(g['s'] as List?), {'n': name, 'done': false}]);
                  },
                  child: const Text('Add milestone'),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface),
                  onLongPress: () => change(() => goals.remove(g)),
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Press and hold to delete this goal'))),
                  child: const Text('Delete goal'),
                ),
              ]),
            ],
          ),
      ]),
    );
  }
}
