import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'modules.dart';
import 'reminders.dart';

enum Kind {
  sunday('Sunday routine', Icons.wb_sunny, ['Laundry', 'Plan the week', 'Clean room']),
  selfcare('Self-care', Icons.spa, ['Skincare', 'Meditate', 'Sleep on time']),
  home('Home maintenance', Icons.home_repair_service, ['Clean fans', 'Water filter service', 'Deep clean kitchen']),
  bike('Bike maintenance', Icons.two_wheeler, ['Chain lube', 'Tyre pressure', 'Engine oil change']),
  hobbies('Hobbies', Icons.palette, ['Reading', 'Music', 'Drawing']),
  bucket('Bucket list', Icons.star, ['Visit a new place', 'Learn to swim']);

  const Kind(this.title, this.icon, this.ideas);
  final String title;
  final IconData icon;
  final List<String> ideas;
  bool get maintenance => this == home || this == bike;
}

class RoutinePage extends StatefulWidget {
  const RoutinePage(this.kind, {super.key});
  final Kind kind;
  @override
  State<RoutinePage> createState() => _RoutinePageState();
}

class _RoutinePageState extends State<RoutinePage> {
  SharedPreferences? prefs;
  List items = [];
  Kind get kind => widget.kind;
  String get key => 'routine:${kind.name}';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        prefs = p;
        items = jsonDecode(p.getString(key) ?? '[]') as List;
      });
      if (kind.maintenance || kind == Kind.selfcare || kind == Kind.sunday) askPermission();
    });
  }

  void change(VoidCallback f) {
    setState(f);
    prefs!.setString(key, jsonEncode(items));
    if (kind.maintenance || kind == Kind.selfcare || kind == Kind.sunday) syncReminders(prefs!);
  }

  /// Whether the item counts as done for its current period.
  bool done(Map i) {
    final log = i['log'] as List;
    if (log.isEmpty) return false;
    final last = log.last as String;
    final now = DateTime.now();
    if (kind == Kind.bucket) return true;
    if (kind == Kind.sunday) {
      return last.compareTo(dayKey(DateTime(now.year, now.month, now.day - now.weekday % 7))) >= 0;
    }
    if (kind.maintenance) {
      final d = DateTime.parse(last);
      return dayKey(DateTime(d.year, d.month, d.day + (i['every'] as int))).compareTo(dayKey(now)) > 0;
    }
    return last == dayKey(now);
  }

  String status(Map i) {
    final log = i['log'] as List;
    final last = log.isEmpty ? 'not done yet' : 'last done ${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(log.last as String))}';
    if (kind.maintenance) {
      if (log.isEmpty) return 'Due now, every ${i['every']} days';
      final d = DateTime.parse(log.last as String);
      final due = DateTime(d.year, d.month, d.day + (i['every'] as int));
      return '${done(i) ? 'Next due' : 'Due since'} ${MaterialLocalizations.of(context).formatMediumDate(due)}, $last';
    }
    if (kind == Kind.hobbies) return '${log.length} days logged, $last';
    return last;
  }

  Future<void> add([String initial = '']) async {
    var name = initial;
    var every = '7';
    DateTime? lastDone;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, refresh) => AlertDialog(
        title: Text('Add to ${kind.title}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(initialValue: name, decoration: const InputDecoration(labelText: 'Name'), onChanged: (v) => name = v),
          if (kind.maintenance)
            TextFormField(initialValue: every, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Repeat every (days)'), onChanged: (v) => every = v),
          if (kind.maintenance)
            TextButton.icon(
              icon: const Icon(Icons.event),
              style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.onSurface),
              label: Text(lastDone == null ? 'Last done date' : 'Last done ${MaterialLocalizations.of(c).formatMediumDate(lastDone!)}'),
              onPressed: () async {
                final d = await showDatePicker(context: c, initialDate: lastDone ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
                if (d != null && c.mounted) refresh(() => lastDone = d);
              },
            ),
        ]),
        actions: [FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save'))],
      )),
    );
    final days = int.tryParse(every) ?? 7;
    if (ok != true || !mounted || name.trim().isEmpty) return;
    change(() => items.add({'n': name.trim(), 'every': days < 1 ? 7 : days, 'log': [if (lastDone != null) dayKey(lastDone!)]}));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final count = items.where((i) => done(i as Map)).length;
    return Scaffold(
      appBar: AppBar(title: Text(kind.title, style: text.titleMedium)),
      floatingActionButton: FloatingActionButton(tooltip: 'Add', onPressed: prefs == null ? null : () => add(), child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.l, T.m, T.l, 96), children: [
        Text('$count of ${items.length}', style: text.headlineMedium),
        if (kind == Kind.hobbies)
          Text(items.any((i) => (i['log'] as List).any((d) {
                final now = DateTime.now();
                return (d as String).compareTo(dayKey(DateTime(now.year, now.month, now.day - now.weekday + 1))) >= 0;
              }))
              ? 'Weekly goal done: one hobby this week'
              : 'Weekly goal: do one hobby before Sunday ends', style: text.titleMedium),
        const SizedBox(height: T.s),
        LinearProgressIndicator(value: items.isEmpty ? 0 : count / items.length, minHeight: 12, backgroundColor: C.silver),
        const SizedBox(height: T.m),
        for (final i in items)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(i['n'] as String),
            subtitle: Text(status(i as Map)),
            value: done(i),
            onChanged: (v) => change(() {
              final log = i['log'] as List;
              final today = dayKey(DateTime.now());
              log.remove(today);
              if (v == true) {
                log.add(today);
              } else if (done(i)) {
                log.removeLast();
              }
            }),
            secondary: IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.close),
              onPressed: () {
                final at = items.indexOf(i);
                change(() => items.removeAt(at));
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: const Text('Deleted'),
                  action: SnackBarAction(label: 'Undo', onPressed: () {
                    if (mounted) change(() => items.insert(at.clamp(0, items.length), i));
                  }),
                ));
              },
            ),
          ),
        if (prefs != null && items.isEmpty)
          Wrap(spacing: T.s, children: [for (final idea in kind.ideas) ActionChip(label: Text(idea), onPressed: () => add(idea))]),
      ]),
    );
  }
}
