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

  /// Asks for a name (new goals only) and a deadline.
  Future<void> deadline([Map? goal]) async {
    var name = goal?['t'] as String? ?? '';
    var period = goal?['period'] as String? ?? 'Weekly';
    DateTime? picked;
    final now = DateTime.now();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) => AlertDialog(
          title: Text(goal == null ? 'New goal' : 'Set deadline'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            if (goal == null) TextFormField(decoration: const InputDecoration(labelText: 'Goal'), onChanged: (v) => name = v),
            const Text('Deadline type'),
            Wrap(spacing: T.s, children: [
              for (final p in ['Weekly', 'Monthly', 'Custom'])
                ChoiceChip(
                  label: Text(p),
                  selected: period == p,
                  onSelected: (_) async {
                    refresh(() => period = p);
                    if (p == 'Custom') {
                      final d = await showDatePicker(context: c, initialDate: now, firstDate: now, lastDate: DateTime(2100));
                      if (c.mounted) refresh(() => picked = d);
                    }
                  },
                ),
            ]),
            if (picked != null && period == 'Custom') Text(MaterialLocalizations.of(c).formatMediumDate(picked!)),
          ]),
          actions: [
            FilledButton(
              onPressed: () {
                if (name.trim().isNotEmpty && (period != 'Custom' || picked != null)) Navigator.pop(c, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final due = period == 'Weekly'
        ? DateTime(now.year, now.month, now.day + 7)
        : period == 'Monthly'
            ? DateTime(now.year, now.month + 1, now.day)
            : picked!;
    change(() {
      if (goal == null) {
        goals.add({'t': name.trim(), 'v': 0, 'd': dayKey(now), 's': [], 'period': period, 'due': dayKey(due)});
      } else {
        goal['period'] = period;
        goal['due'] = dayKey(due);
      }
    });
  }

  String dueText(Map g) {
    if (g['due'] == null) return 'No deadline';
    final now = DateTime.now();
    final left = DateTime.parse(g['due'] as String).difference(DateTime(now.year, now.month, now.day)).inDays;
    return '${g['period']}, due ${g['due']}, ${progress(g) >= 1 ? 'completed' : left < 0 ? 'overdue' : '$left days left'}';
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
            : () => deadline(),
        child: const Icon(Icons.add),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.l, T.m, T.l, 96), children: [
        if (goals.isEmpty) const Empty('No goals yet. Tap + to add.'),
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
          Panel(key: ObjectKey(g), child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(g['t'] as String, style: text.titleMedium),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(dueText(g as Map)),
              LinearProgressIndicator(value: progress(g), minHeight: 10, backgroundColor: C.silver),
            ]),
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
                  onPressed: () => deadline(g),
                  child: const Text('Set deadline'),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface),
                  onLongPress: () => change(() => goals.remove(g)),
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Press and hold to delete this goal'))),
                  child: const Text('Delete goal'),
                ),
              ]),
            ],
          )),
      ]),
    );
  }
}
