import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'modules.dart';
import 'reminders.dart';

const kinds = ['Task', 'Self-care', 'Daily', 'Other'];
const ranks = ['Low', 'Medium', 'High'];
const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Loads plans, moving old calendar events across once.
List plansFrom(SharedPreferences p) {
  final plans = jsonDecode(p.getString('plans') ?? '[]') as List;
  if (p.getBool('moved') != true) {
    for (final e in jsonDecode(p.getString('calendar') ?? '[]') as List) {
      plans.add({'n': e['t'], 'k': 'Other', 'p': 1, 's': e['d'], 'u': null, 'r': 'Once', 'w': [], 'h': e['h'], 'done': []});
    }
    p.setString('plans', jsonEncode(plans));
    p.setBool('moved', true);
  }
  // Once: fold Important tasks and the self-care checklist into this list.
  if (p.getBool('merged') != true) {
    final now = DateTime.now();
    final today = dayKey(now), yesterday = dayKey(DateTime(now.year, now.month, now.day - 1));
    final items = jsonDecode(p.getString('items') ?? '[]') as List;
    for (final i in items.where((i) => i['h'] != true)) {
      final done = i['d'] == true;
      plans.add({'n': i['n'], 'k': 'Task', 'p': i['p'] ?? 1, 's': done ? yesterday : today, 'u': null, 'r': 'Once', 'w': [], 'h': null, 'done': done ? [yesterday] : []});
    }
    for (final i in jsonDecode(p.getString('routine:selfcare') ?? '[]') as List) {
      final log = i['log'] as List;
      plans.add({'n': i['n'], 'k': 'Self-care', 'p': 1, 's': log.isEmpty ? today : log.first, 'u': null, 'r': 'Daily', 'w': [], 'h': null, 'done': log});
    }
    p.setString('plans', jsonEncode(plans));
    p.setString('items', jsonEncode(items.where((i) => i['h'] == true).toList()));
    p.remove('routine:selfcare');
    p.setBool('merged', true);
  }
  return plans;
}

bool occurs(Map x, DateTime d) {
  final key = dayKey(d);
  if (x['r'] == 'Once') {
    // Finished: only on the day it was done. Unfinished: carries over to today.
    final done = x['done'] as List;
    if (done.isNotEmpty) return done.contains(key);
    final today = dayKey(DateTime.now()), start = x['s'] as String;
    return key == (start.compareTo(today) < 0 ? today : start);
  }
  if (key.compareTo(x['s'] as String) < 0) return false;
  if (x['u'] != null && key.compareTo(x['u'] as String) > 0) return false;
  return x['r'] == 'Daily' || (x['w'] as List).contains(d.weekday);
}

Future<void> editPlan(BuildContext context, SharedPreferences p, List plans, {Map? old, required DateTime day, String? time}) async {
  var name = old?['n'] as String? ?? '';
  var kind = old?['k'] as String? ?? 'Task';
  var rank = old?['p'] as int? ?? 1;
  var repeat = old?['r'] as String? ?? 'Once';
  var start = old == null ? day : DateTime.parse(old['s'] as String);
  DateTime? until = old?['u'] == null ? null : DateTime.parse(old!['u'] as String);
  final days = <int>{...?(old?['w'] as List?)?.cast<int>()};
  var at = old == null ? time : old['h'] as String?;
  var end = old?['e'] as String?;
  final action = await showDialog<String>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, refresh) {
      Widget chips<V>(List<V> values, String Function(V) label, bool Function(V) on, void Function(V) tap) => Wrap(spacing: T.s, children: [
            for (final v in values) FilterChip(label: Text(label(v)), selected: on(v), onSelected: (_) => refresh(() => tap(v))),
          ]);
      Widget pick(String label, DateTime initial, void Function(DateTime) set) => TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.onSurface),
            onPressed: () async {
              final d = await showDatePicker(context: c, initialDate: initial, firstDate: DateTime(2020), lastDate: DateTime(2100));
              if (d != null && c.mounted) refresh(() => set(d));
            },
            child: Text(label),
          );
      final format = MaterialLocalizations.of(c).formatMediumDate;
      return AlertDialog(
        title: Text(old == null ? 'Schedule' : 'Edit'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(initialValue: name, decoration: const InputDecoration(labelText: 'Name'), onChanged: (v) => name = v),
            chips<String>(kinds, (v) => v, (v) => v == kind, (v) => kind = v),
            const Text('Priority'),
            chips<int>([0, 1, 2], (v) => ranks[v], (v) => v == rank, (v) => rank = v),
            const Text('Repeat'),
            chips<String>(['Once', 'Daily', 'Weekly'], (v) => v, (v) => v == repeat, (v) => repeat = v),
            if (repeat == 'Weekly') chips<int>([1, 2, 3, 4, 5, 6, 7], (v) => weekdays[v - 1], days.contains, (v) => days.contains(v) ? days.remove(v) : days.add(v)),
            pick('${repeat == 'Once' ? 'Date' : 'Starts'}: ${format(start)}', start, (d) => start = d),
            if (repeat != 'Once') pick(until == null ? 'Set end date (optional)' : 'Ends: ${format(until!)}', until ?? start, (d) => until = d),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.onSurface),
              onPressed: () async {
                final t = await showTimePicker(context: c, initialTime: TimeOfDay.now());
                if (t != null && c.mounted) refresh(() => at = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
              },
              child: Text(at ?? 'Set start time (optional)'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.onSurface),
              onPressed: () async {
                final t = await showTimePicker(context: c, initialTime: TimeOfDay.now());
                if (t != null && c.mounted) refresh(() => end = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
              },
              child: Text(end == null ? 'Set end time (optional)' : 'Ends $end'),
            ),
          ]),
        ),
        actions: [
          if (old != null) TextButton(onPressed: () => Navigator.pop(c, 'delete'), child: Text('Delete', style: TextStyle(color: Theme.of(c).colorScheme.onSurface))),
          FilledButton(
            onPressed: () {
              if (name.trim().isNotEmpty && (repeat != 'Weekly' || days.isNotEmpty)) Navigator.pop(c, 'save');
            },
            child: const Text('Save'),
          ),
        ],
      );
    }),
  );
  if (action == null) return;
  final done = old?['done'] ?? [];
  plans.remove(old);
  if (action == 'save') {
    plans.add({'n': name.trim(), 'k': kind, 'p': rank, 's': dayKey(start), 'u': until == null ? null : dayKey(until!), 'r': repeat, 'w': days.toList(), 'top': old?['top'], 'h': at, 'e': at != null && end != null && end!.compareTo(at!) > 0 ? end : null, 'done': done});
  }
  await p.setString('plans', jsonEncode(plans));
  await askPermission();
  await syncReminders(p);
}

/// Day view. [timeline] adds the week strip and hour grid.
class PlanView extends StatefulWidget {
  const PlanView({super.key, this.timeline = false});
  final bool timeline;
  @override
  State<PlanView> createState() => _PlanViewState();
}

class _PlanViewState extends State<PlanView> {
  SharedPreferences? prefs;
  List plans = [];
  DateTime day = DateTime.now();
  bool month = false;

  int minutes(String t) => int.parse(t.substring(0, 2)) * 60 + int.parse(t.substring(3));

  /// Moves a task to another hour, keeping its length. Repeats move together.
  void drop(Map x, int h) {
    String clock(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
    final old = minutes(x['h'] as String);
    final next = h * 60 + old % 60;
    setState(() {
      if (x['e'] != null) {
        final end = next + minutes(x['e'] as String) - old;
        x['e'] = clock(end > 1439 ? 1439 : end);
      }
      x['h'] = clock(next);
    });
    prefs!.setString('plans', jsonEncode(plans));
    syncReminders(prefs!);
  }

  Widget grid() {
    final first = DateTime(day.year, day.month);
    final count = DateTime(day.year, day.month + 1, 0).day;
    return GridView.count(crossAxisCount: 7, padding: const EdgeInsets.all(T.s), children: [
      for (final w in weekdays) Center(child: Text(w)),
      for (var n = 1; n < first.weekday; n++) const SizedBox(),
      for (var n = 1; n <= count; n++)
        InkWell(
          onTap: () => setState(() {
            day = DateTime(day.year, day.month, n);
            month = false;
          }),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$n'),
            if (plans.any((x) => x['h'] != null && occurs(x as Map, DateTime(day.year, day.month, n)))) const Icon(Icons.circle, size: 10, color: C.lime),
          ]),
        ),
    ]);
  }

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) {
        setState(() {
          prefs = p;
          plans = plansFrom(p);
        });
      }
    });
  }

  Future<void> edit({Map? old, String? time}) async {
    if (prefs == null) return;
    await editPlan(context, prefs!, plans, old: old, day: day, time: time);
    if (mounted) setState(() {});
  }

  Widget tile(Map x) {
    final key = dayKey(day);
    final done = x['done'] as List;
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: done.contains(key),
      onChanged: (v) {
        setState(() => v == true ? done.add(key) : done.remove(key));
        prefs!.setString('plans', jsonEncode(plans));
        syncReminders(prefs!);
      },
      title: Text(x['n'] as String),
      subtitle: Text('${x['k']}, ${ranks[x['p'] as int]} priority${x['h'] == null ? '' : ', ${x['h']}${x['e'] == null ? '' : ' to ${x['e']}'}'}'),
      secondary: IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit), onPressed: () => edit(old: x)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final list = [for (final x in plans) if (occurs(x as Map, day) && (!widget.timeline || x['h'] != null)) x]..sort((a, b) => (b['p'] as int).compareTo(a['p'] as int));
    if (!widget.timeline) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Today’s plan', style: text.titleMedium),
        for (final x in list) tile(x),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface),
          onPressed: () => edit(),
          icon: const Icon(Icons.add),
          label: const Text('Schedule task'),
        ),
      ]);
    }
    final monday = DateTime(day.year, day.month, day.day - day.weekday + 1);
    int? hour(Map x) => x['h'] == null ? null : int.parse((x['h'] as String).split(':').first);
    void move(int by) => setState(() => day = DateTime(day.year, day.month, day.day + by));
    void page(int by) => month ? setState(() => day = DateTime(day.year, day.month + by)) : move(7 * by);
    return Scaffold(
      appBar: AppBar(title: Text(month ? MaterialLocalizations.of(context).formatMonthYear(day) : MaterialLocalizations.of(context).formatMediumDate(day), style: text.titleMedium), actions: [
        IconButton(tooltip: month ? 'Day view' : 'Month view', icon: Icon(month ? Icons.view_day : Icons.calendar_month), onPressed: () => setState(() => month = !month)),
        IconButton(tooltip: 'Previous week', icon: const Icon(Icons.chevron_left), onPressed: () => page(-1)),
        IconButton(tooltip: 'Next week', icon: const Icon(Icons.chevron_right), onPressed: () => page(1)),
      ]),
      floatingActionButton: FloatingActionButton(tooltip: 'Add', onPressed: () => edit(time: '09:00'), child: const Icon(Icons.add)),
      body: month ? grid() : Column(children: [
        Row(children: [
          for (var n = 0; n < 7; n++)
            Expanded(
              child: InkWell(
                onTap: () => move(n + 1 - day.weekday),
                child: Container(
                  margin: const EdgeInsets.all(2),
                  padding: const EdgeInsets.symmetric(vertical: T.s),
                  decoration: BoxDecoration(color: n + 1 == day.weekday ? C.lime : null, borderRadius: BorderRadius.circular(16)),
                  child: Text('${weekdays[n]}\n${DateTime(monday.year, monday.month, monday.day + n).day}',
                      textAlign: TextAlign.center, style: TextStyle(color: n + 1 == day.weekday ? C.black : null)),
                ),
              ),
            ),
        ]),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(T.m, T.s, T.m, 96), children: [
            for (var h = 0; h < 24; h++)
              DragTarget<Map>(
                onAcceptWithDetails: (d) => drop(d.data, h),
                builder: (_, hovering, __) => InkWell(
                onTap: () => edit(time: '${h.toString().padLeft(2, '0')}:00'),
                child: Container(
                  color: hovering.isEmpty ? null : C.lime.withAlpha(60),
                  constraints: const BoxConstraints(minHeight: 56),
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.slate))),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 52, child: Text('${h.toString().padLeft(2, '0')}:00', style: text.labelMedium)),
                    Expanded(
                      child: Column(children: [
                        for (final x in list.where((x) => hour(x) == h))
                          LongPressDraggable<Map>(
                            data: x as Map,
                            feedback: Material(color: C.lime, child: Padding(padding: const EdgeInsets.all(T.m), child: Text(x['n'] as String, style: const TextStyle(color: C.black)))),
                            child: Container(
                            constraints: BoxConstraints(minHeight: x['e'] == null ? 56 : (minutes(x['e'] as String) - minutes(x['h'] as String)) * 56 / 60),
                            margin: const EdgeInsets.symmetric(vertical: 3),
                            padding: const EdgeInsets.only(left: 6),
                            decoration: BoxDecoration(
                              color: C.lime,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [BoxShadow(color: C.black.withAlpha(60), blurRadius: 10, offset: const Offset(0, 5))],
                            ),
                            child: Material(
                              color: Theme.of(context).colorScheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(12),
                              child: tile(x),
                            ),
                          )),
                      ]),
                    ),
                  ]),
                ),
              ),
              ),
          ]),
        ),
      ]),
    );
  }
}
