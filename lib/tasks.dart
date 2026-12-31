import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'modules.dart';
import 'planner.dart';
import 'reminders.dart';

/// Every task and self-care item in one list.
class TasksPage extends StatefulWidget {
  const TasksPage({super.key});
  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  SharedPreferences? prefs;
  List plans = [];
  String filter = 'All';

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

  Future<void> edit([Map? old]) async {
    await editPlan(context, prefs!, plans, old: old, day: DateTime.now());
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final today = dayKey(DateTime.now());
    final list = [for (final x in plans) if (filter == 'All' || x['k'] == filter) x as Map]..sort((a, b) => (b['p'] as int).compareTo(a['p'] as int));
    return Scaffold(
      appBar: AppBar(title: Text('Tasks', style: text.titleMedium)),
      floatingActionButton: FloatingActionButton(tooltip: 'Add', onPressed: prefs == null ? null : () => edit(), child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.l, T.m, T.l, 96), children: [
        Wrap(spacing: T.s, children: [
          for (final k in ['All', ...kinds]) ChoiceChip(label: Text(k), selected: filter == k, onSelected: (_) => setState(() => filter = k)),
        ]),
        if (list.isEmpty) const Empty('No tasks here. Tap + to add.'),
        for (final x in list)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(x['n'] as String),
            subtitle: Text('${x['k']}, ${x['r']}, ${ranks[x['p'] as int]} priority, from ${x['s']}'),
            value: x['r'] == 'Once' ? (x['done'] as List).isNotEmpty : (x['done'] as List).contains(today),
            onChanged: (v) {
              setState(() {
                final done = x['done'] as List;
                if (v == true) {
                  done.add(today);
                } else if (x['r'] == 'Once') {
                  done.clear();
                } else {
                  done.remove(today);
                }
              });
              prefs!.setString('plans', jsonEncode(plans));
              syncReminders(prefs!);
            },
            secondary: IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit), onPressed: () => edit(x)),
          ),
      ]),
    );
  }
}
