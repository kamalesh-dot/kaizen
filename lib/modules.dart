import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'backup.dart';
import 'custom.dart';
import 'design.dart';
import 'finance.dart';
import 'goals.dart';
import 'health.dart';
import 'pages.dart';
import 'purchases.dart';
import 'routines.dart';
import 'report.dart';
import 'study.dart';
import 'tasks.dart';

final themeMode = ValueNotifier(ThemeMode.system);
String dayKey(DateTime d) => d.toIso8601String().substring(0, 10);

class Module {
  const Module(this.name, this.title, this.unit, this.icon);
  final String name, title, unit;
  final IconData icon;
  static const calendar = Module('calendar', 'Calendar', '', Icons.event);
  static const study = Module('study', 'Study', 'min', Icons.school);
  static const health = Module('health', 'Health', 'steps', Icons.directions_walk);
  static const money = Module('money', 'Finance', '₹', Icons.wallet);
  static const goals = Module('goals', 'Goals', '%', Icons.flag);
  static const values = [calendar, study, health, money, goals];
}

String short(num v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

/// Seven-day (or any length) bar chart in the app palette.
class Bars extends StatelessWidget {
  const Bars(this.values, {super.key, this.labels});
  final List<double> values;
  final List<String>? labels;
  @override
  Widget build(BuildContext context) {
    final top = values.fold(1.0, max);
    final chart = SizedBox(
      height: 120,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final v in values)
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: v / top),
              duration: T.motion(context, T.slow),
              curve: T.curve,
              builder: (_, h, __) => Container(
                height: 4 + 116 * h,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(color: C.lime, border: Border.all(color: C.black), borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
      ]),
    );
    if (labels == null) return chart;
    Widget row(List<String> words) => Row(children: [
          for (final w in words) Expanded(child: Text(w, textAlign: TextAlign.center, maxLines: 1, style: Theme.of(context).textTheme.labelSmall)),
        ]);
    return Column(children: [row([for (final v in values) short(v)]), chart, row(labels!)]);
  }
}

class ModulePage extends StatefulWidget {
  const ModulePage(this.module, {super.key});
  final Module module;
  @override
  State<ModulePage> createState() => _ModulePageState();
}

class _ModulePageState extends State<ModulePage> {
  SharedPreferences? prefs;
  List<Map<String, dynamic>> entries = [];
  Module get m => widget.module;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        prefs = p;
        entries = (jsonDecode(p.getString(m.name) ?? '[]') as List).cast<Map<String, dynamic>>();
      });
    });
  }

  void save() {
    String at(Map e) => '${e['d']} ${e['h'] ?? ''}';
    entries.sort((a, b) => at(a).compareTo(at(b)));
    prefs!.setString(m.name, jsonEncode(entries));
    setState(() {});
  }

  Future<void> edit([Map<String, dynamic>? old]) async {
    var title = old?['t'] as String? ?? (const ['glasses', 'h', 'steps'].contains(m.unit) ? m.title : '');
    var value = old == null ? '' : '${old['v']}';
    var date = old == null ? DateTime.now() : DateTime.parse(old['d'] as String);
    var time = old?['h'] as String?;
    final needsValue = m != Module.calendar;
    final action = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) => AlertDialog(
          title: Text('${old == null ? 'Add to' : 'Edit'} ${m.title}'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(initialValue: title, decoration: const InputDecoration(labelText: 'Name'), onChanged: (v) => title = v),
              if (needsValue)
                TextFormField(
                  initialValue: value,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: m == Module.goals ? 'Progress (0 to 100)' : 'Amount (${m.unit})'),
                  onChanged: (v) => value = v,
                ),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.onSurface),
                icon: const Icon(Icons.event),
                label: Text(MaterialLocalizations.of(c).formatMediumDate(date)),
                onPressed: () async {
                  final d = await showDatePicker(context: c, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2100));
                  if (d != null && c.mounted) refresh(() => date = d);
                },
              ),
              if (m == Module.calendar)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.onSurface),
                  icon: const Icon(Icons.schedule),
                  label: Text(time ?? 'Add time'),
                  onPressed: () async {
                    final t = await showTimePicker(context: c, initialTime: TimeOfDay.now());
                    if (t != null && c.mounted) {
                      refresh(() => time = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                    }
                  },
                ),
            ]),
          ),
          actions: [
            if (old != null)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.onSurface),
                onPressed: () => Navigator.pop(c, 'delete'),
                child: const Text('Delete'),
              ),
            FilledButton(
              onPressed: () {
                final n = double.tryParse(value);
                if (title.trim().isNotEmpty && (!needsValue || (n != null && n.isFinite && n >= 0))) {
                  Navigator.pop(c, 'save');
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (old != null) entries.remove(old);
    if (action == 'save') {
      var v = double.tryParse(value) ?? 0;
      if (m == Module.goals) v = min(v, 100);
      entries.add({'t': title.trim(), 'v': v, 'd': dayKey(date), if (time != null) 'h': time});
    }
    save();
  }

  double sumOn(String d) => entries.where((e) => e['d'] == d).fold(0.0, (s, e) => s + (e['v'] as num));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final week = [for (var i = 6; i >= 0; i--) sumOn(dayKey(DateTime(now.year, now.month, now.day - i)))];
    final chart = m != Module.calendar && m != Module.goals;
    final shown = m == Module.calendar
        ? entries.where((e) => (e['d'] as String).compareTo(dayKey(now)) >= 0).toList()
        : entries.reversed.toList();
    return Scaffold(
      appBar: AppBar(title: Text(m.title, style: text.titleMedium)),
      floatingActionButton: FloatingActionButton(
        heroTag: m.name,
        tooltip: 'Add',
        onPressed: prefs == null ? null : () => edit(),
        child: const Icon(Icons.add),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.l, T.m, T.l, 96), children: [
        if (chart) ...[
          Text(m.unit == 'kg' ? '${entries.isEmpty ? 0 : short(entries.last['v'] as num)} kg' : '${short(week.fold(0.0, (a, b) => a + b))} ${m.unit}', style: text.headlineMedium),
          Text(m.unit == 'kg' ? 'Latest reading' : 'Last 7 days', style: text.labelMedium),
          const SizedBox(height: T.m),
          Bars(week),
          const SizedBox(height: T.l),
        ],
        if (m == Module.study)
          for (final s in {for (final e in entries) e['t'] as String})
            Text('$s: ${entries.where((e) => e['t'] == s).fold(0.0, (a, e) => a + (e['v'] as num)).round()} min in total', style: text.titleMedium),
        if (shown.isEmpty) const Empty('Nothing here yet. Tap + to add.'),
        for (final (n, e) in shown.indexed) ...[
          if (m == Module.calendar && (n == 0 || shown[n - 1]['d'] != e['d']))
            Padding(
              padding: const EdgeInsets.only(top: T.l),
              child: Text(MaterialLocalizations.of(context).formatFullDate(DateTime.parse(e['d'] as String)), style: text.titleMedium),
            ),
          ListTile(
            leading: m == Module.calendar ? const Icon(Icons.circle, size: 14, color: C.lime) : null,
            contentPadding: EdgeInsets.zero,
            title: Text(e['t'] as String),
            subtitle: m == Module.goals
                ? LinearProgressIndicator(value: (e['v'] as num) / 100, minHeight: 10, backgroundColor: C.silver)
                : Text('${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(e['d'] as String))} ${e['h'] ?? ''}'),
            trailing: m == Module.calendar ? null : Text('${short(e['v'] as num)} ${m.unit}', style: text.titleMedium),
            onTap: () => edit(e),
          ),
        ],
      ]),
    );
  }
}

class More extends StatefulWidget {
  const More({super.key, this.profile = false});
  final bool profile;
  @override
  State<More> createState() => _MoreState();
}

class _MoreState extends State<More> {
  SharedPreferences? prefs;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => prefs = p);
    });
  }

  Future<void> deleteTracker(String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete $name?'),
        content: const Text('All its entries will be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel', style: TextStyle(color: Theme.of(c).colorScheme.onSurface))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await prefs!.setStringList('custom', (prefs!.getStringList('custom') ?? []).where((n) => n != name).toList());
    for (final k in ['c', 'fields', 'check', 'note']) {
      await prefs!.remove('$k:$name');
    }
    if (mounted) setState(() {});
  }

  Widget tile(IconData icon, String title, Widget page, {String? custom}) => Rise(
        child: Material(
          color: Theme.of(context).colorScheme.surfaceContainer,
          elevation: 6,
          shadowColor: C.black,
          borderRadius: BorderRadius.circular(T.radius),
          child: InkWell(
            borderRadius: BorderRadius.circular(T.radius),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
            child: Padding(
              padding: const EdgeInsets.all(T.m),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CircleAvatar(backgroundColor: C.lime, child: Icon(icon, color: C.black)),
                  const Spacer(),
                  if (custom != null) IconButton(tooltip: 'Delete tracker', icon: const Icon(Icons.delete_outline), onPressed: () => deleteTracker(custom)),
                ]),
                const Spacer(),
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
              ]),
            ),
          ),
        ),
      );

  Future<void> addTracker() async {
    final r = await askFields(context, 'New tracker (time is always included)', ['Name', 'Fields, comma separated', 'Checklist, comma separated', 'Note']);
    final list = prefs!.getStringList('custom') ?? [];
    if (r == null || !mounted || r[0].isEmpty || list.contains(r[0])) return;
    await prefs!.setStringList('custom', [...list, r[0]]);
    await prefs!.setString('fields:${r[0]}', jsonEncode(splitList(r[1]).where((f) => f.toLowerCase() != 'time').toList()));
    await prefs!.setString('check:${r[0]}', jsonEncode([for (final n in splitList(r[2])) {'n': n, 'done': false}]));
    await prefs!.setString('note:${r[0]}', r[3]);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: ListView(padding: const EdgeInsets.all(T.l), children: [
        if (!widget.profile) ...[
        Text('Trackers', style: text.headlineMedium),
        const SizedBox(height: T.m),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: T.m,
          crossAxisSpacing: T.m,
          childAspectRatio: 1.15,
          children: [
            tile(Icons.check_circle_outline, 'Tasks', const TasksPage()),
            tile(Icons.repeat, 'Habits', const ItemsPage(habits: true)),
            tile(Icons.shopping_bag, 'Purchases', const PurchasesPage()),
            for (final k in Kind.values) if (k != Kind.selfcare) tile(k.icon, k.title, RoutinePage(k)),
            tile(Module.study.icon, 'Study', const StudyPage()),
            tile(Module.health.icon, 'Health', const HealthPage()),
            tile(Module.money.icon, 'Finance', const FinancePage()),
            tile(Module.goals.icon, 'Goals', const GoalsPage()),
            for (final n in prefs?.getStringList('custom') ?? <String>[]) tile(Icons.dashboard, n, CustomPage(n), custom: n),
          ],
        ),
        const SizedBox(height: T.m),
        FilledButton.icon(onPressed: prefs == null ? null : addTracker, icon: const Icon(Icons.add), label: const Text('New tracker')),
        ],
        if (widget.profile) ...[
        Text('Profile', style: text.headlineMedium),
        const SizedBox(height: T.m),
        Panel(
          child: Column(children: [
            const CircleAvatar(radius: 32, backgroundColor: C.lime, child: Icon(Icons.local_fire_department, size: 36, color: C.black)),
            Text('${streakFrom(prefs)}', style: text.displayLarge),
            Text('day streak', style: text.labelMedium),
            const SizedBox(height: T.s),
            Text('${prefs?.getInt('xp') ?? 0} XP', style: text.titleMedium),
          ]),
        ),
        ListTile(
          leading: const Icon(Icons.summarize),
          title: const Text('Weekly report'),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportPage())),
        ),
        ListTile(
          leading: const Icon(Icons.bar_chart),
          title: const Text('Insights'),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(), body: const Insights()))),
        ),
        const SizedBox(height: T.xl),
        Text('Your data', style: text.titleMedium),
        ListTile(leading: const Icon(Icons.upload_file), title: const Text('Export backup'), onTap: () => exportBackup(context)),
        ListTile(
          leading: const Icon(Icons.restore),
          title: const Text('Restore backup'),
          onTap: () async {
            if (await restoreBackup(context) && mounted) setState(() {});
          },
        ),
        const SizedBox(height: T.xl),
        Text('Appearance', style: text.titleMedium),
        const SizedBox(height: T.s),
        ValueListenableBuilder(
          valueListenable: themeMode,
          builder: (_, mode, __) => SegmentedButton<ThemeMode>(
            segments: [for (final t in ThemeMode.values) ButtonSegment(value: t, label: Text(t.name))],
            selected: {mode},
            onSelectionChanged: (s) {
              themeMode.value = s.first;
              SharedPreferences.getInstance().then((p) => p.setInt('theme', s.first.index));
            },
          ),
        ),
        ],
      ]),
    );
  }
}

int streakFrom(SharedPreferences? p) {
  final now = DateTime.now();
  bool hit(int i) => (p?.getDouble('score:${dayKey(DateTime(now.year, now.month, now.day - i))}') ?? 0) > 0;
  var n = 0;
  while (hit(n + 1)) {
    n++;
  }
  return hit(0) ? n + 1 : n;
}

List<String> monthSummary(SharedPreferences? p) {
  final month = dayKey(DateTime.now()).substring(0, 7);
  List<Map> read(String k) => (jsonDecode(p?.getString(k) ?? '[]') as List).cast<Map>().where((e) => (e['d'] as String).startsWith(month)).toList();
  num sum(Iterable<Map> l, String k) => l.fold<num>(0, (a, e) => a + ((e[k] ?? 0) as num));
  final study = read('study'), money = read('money');
  final q = sum(study, 'q');
  return [
    'Study: ${short(sum(study, 'v'))} minutes, ${q == 0 ? 'no questions yet' : '${(sum(study, 'r') * 100 / q).round()}% accuracy'}',
    'Income: ₹${short(sum(money.where((e) => e['i'] == true), 'v'))}',
    'Spent: ₹${short(sum(money.where((e) => e['i'] != true), 'v'))}',
  ];
}

class Insights extends StatelessWidget {
  const Insights({super.key});
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: FutureBuilder(
        future: SharedPreferences.getInstance(),
        builder: (context, snap) {
          final now = DateTime.now();
          final scores = [
            for (var i = 13; i >= 0; i--)
              snap.data?.getDouble('score:${dayKey(DateTime(now.year, now.month, now.day - i))}') ?? 0.0
          ];
          return ListView(padding: const EdgeInsets.all(T.l), children: [
            Text('Insights', style: text.headlineMedium),
            Text('Daily score, last 14 days', style: text.labelMedium),
            const SizedBox(height: T.l),
            Bars(scores),
            const SizedBox(height: T.xl),
            Text('This month', style: text.titleMedium),
            for (final line in monthSummary(snap.data)) Text(line),
            const SizedBox(height: T.xl),
            Text('Last 35 days', style: text.titleMedium),
            const SizedBox(height: T.s),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              children: [
                for (var i = 34; i >= 0; i--)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color.lerp(C.silver, C.lime, snap.data?.getDouble('score:${dayKey(DateTime(now.year, now.month, now.day - i))}') ?? 0),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
              ],
            ),
          ]);
        },
      ),
    );
  }
}
