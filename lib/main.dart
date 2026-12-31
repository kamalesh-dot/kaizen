import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'modules.dart';
import 'planner.dart';
import 'routines.dart';
import 'steps.dart';
import 'reminders.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final p = await SharedPreferences.getInstance();
  themeMode.value = ThemeMode.values[p.getInt('theme') ?? 0];
  try {
    await initReminders();
    await syncReminders(p);
  } catch (e) {
    debugPrint('Reminders unavailable: $e');
  }
  runApp(ValueListenableBuilder(
    valueListenable: themeMode,
    builder: (_, mode, __) => MaterialApp(
      title: 'Orbit',
      debugShowCheckedModeBanner: false,
      theme: T.theme(Brightness.light),
      darkTheme: T.theme(Brightness.dark),
      themeMode: mode,
      home: const Shell(),
    ),
  ));
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: AnimatedSwitcher(
          duration: T.motion(context, T.fast * 2),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(a), child: child),
          ),
          child: KeyedSubtree(
            key: ValueKey(tab),
            child: const [Today(), PlanView(timeline: true), More(), More(key: ValueKey('profile'), profile: true)][tab],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          indicatorColor: C.lime,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.today), selectedIcon: Icon(Icons.today, color: C.black), label: 'Today'),
            NavigationDestination(icon: Icon(Icons.event), selectedIcon: Icon(Icons.event, color: C.black), label: 'Calendar'),
            NavigationDestination(icon: Icon(Icons.apps), selectedIcon: Icon(Icons.apps, color: C.black), label: 'Trackers'),
            NavigationDestination(icon: Icon(Icons.person), selectedIcon: Icon(Icons.person, color: C.black), label: 'Profile'),
          ],
        ),
      );
}

class Item {
  Item(this.name, this.habit, [this.done = false]);
  String name;
  final bool habit;
  bool done;
  int priority = 1;
  List<String> log = [];
  Map<String, dynamic> toJson() => {'n': name, 'h': habit, 'd': done, 'p': priority, 'l': log};
  static Item fromJson(dynamic j) => Item(j['n'] as String, j['h'] as bool, j['d'] as bool)
    ..priority = j['p'] as int? ?? 1
    ..log = List<String>.from(j['l'] as List? ?? const []);
}

class Today extends StatefulWidget {
  const Today({super.key});
  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> with WidgetsBindingObserver {
  final items = <Item>[];
  SharedPreferences? prefs;
  String day = '';
  List plans = [], care = [], sunday = [];
  List get sundayToday => DateTime.now().weekday == 7 ? sunday : const [];

  List get todayPlans => [for (final x in plans) if (occurs(x as Map, DateTime.now())) x];
  bool planDone(Map x) => (x['done'] as List).contains(today);
  bool careDone(Map x) => (x['log'] as List).contains(today);
  int get total => items.length + todayPlans.length + care.length + sundayToday.length;
  double get dayScore => total == 0
      ? 0
      : (items.where((i) => i.done).length + todayPlans.where((x) => planDone(x as Map)).length + care.where((x) => careDone(x as Map)).length + sundayToday.where((x) => careDone(x as Map)).length) / total;

  List<Map> read(String key) => (jsonDecode(prefs?.getString(key) ?? '[]') as List).cast<Map>();

  num todaySum(String key) => read(key).where((e) => e['d'] == today).fold<num>(0, (a, e) => a + (e['v'] as num));

  void toggle(List log, String key) {
    HapticFeedback.lightImpact();
    change(() {
      final was = log.remove(today);
      if (!was) log.add(today);
      prefs!.setInt('xp', max(0, xp + (was ? -10 : 10)));
    });
    prefs!.setString(key, jsonEncode(key == 'plans' ? plans : key == 'routine:sunday' ? sunday : care));
    syncReminders(prefs!);
  }

  String get today => DateTime.now().toIso8601String().substring(0, 10);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && prefs != null) setState(newDay);
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      plans = plansFrom(p);
      items.addAll((jsonDecode(p.getString('items') ?? '[]') as List).map(Item.fromJson));
      day = p.getString('day') ?? today;
      prefs = p;
      sunday = jsonDecode(p.getString('routine:sunday') ?? '[]') as List;
      care = jsonDecode(p.getString('routine:selfcare') ?? '[]') as List;
      newDay();
      save();
    });
  }

  /// Habits untick on a new day; finished tasks stay finished.
  void newDay() {
    if (day == today) return;
    for (final i in items.where((i) => i.habit)) {
      i.done = false;
    }
    day = today;
    save();
  }

  void save() {
    prefs?.setString('items', jsonEncode(items));
    prefs?.setString('day', day);
    prefs?.setString('widgetScore', '$day:${(dayScore * 100).round()}');
    if (total > 0) prefs?.setDouble('score:$day', dayScore);
  }

  int get xp => prefs?.getInt('xp') ?? 0;

  /// Days in a row with at least one tick; today may still be empty.
  int get streak {
    final now = DateTime.now();
    bool hit(int i) => (prefs?.getDouble('score:${dayKey(DateTime(now.year, now.month, now.day - i))}') ?? 0) > 0;
    var n = 0;
    while (hit(n + 1)) {
      n++;
    }
    return hit(0) ? n + 1 : n;
  }

  void change(VoidCallback f) => setState(() {
        newDay();
        f();
        save();
      });

  Future<void> edit(bool habit, [Item? item]) async {
    var name = item?.name ?? '';
    final kind = habit ? 'habit' : 'task';
    final result = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(item == null ? 'Add $kind' : 'Edit $kind'),
        content: TextFormField(
          initialValue: name,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (v) => name = v,
          onFieldSubmitted: (v) => Navigator.pop(c, v),
        ),
        actions: [
          if (item != null)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.onSurface),
              onPressed: () => Navigator.pop(c, ''),
              child: const Text('Delete'),
            ),
          FilledButton(
            onPressed: () {
              if (name.trim().isNotEmpty) Navigator.pop(c, name);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    // null means dismissed; empty means delete.
    if (result == null || !mounted) return;
    change(() {
      if (item == null) {
        if (result.trim().isNotEmpty) items.add(Item(result.trim(), habit));
      } else if (result.isEmpty) {
        items.remove(item);
      } else if (result.trim().isNotEmpty) {
        item.name = result.trim();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final score = dayScore;
    final now = DateTime.now();
    final hello = now.hour < 12 ? 'Good morning' : now.hour < 17 ? 'Good afternoon' : 'Good evening';

    Widget section(String title, bool habit) => Tilt(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: text.titleMedium),
            for (final i in items.where((i) => i.habit == habit))
              CheckRow(i, () {
                HapticFeedback.lightImpact();
                change(() {
                  i.done = !i.done;
                  i.log.remove(today);
                  if (i.done) i.log.add(today);
                  prefs?.setInt('xp', max(0, xp + (i.done ? 10 : -10)));
                });
              }, () => edit(habit, i)),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface),
              onPressed: prefs == null ? null : () => edit(habit),
              icon: const Icon(Icons.add),
              label: Text(habit ? 'Add habit' : 'Add task'),
            ),
          ]),
        );

    Widget box(String title, List<Widget> rows, String action, VoidCallback onAdd) => Tilt(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: text.titleMedium),
            ...rows,
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface),
              onPressed: prefs == null ? null : onAdd,
              icon: const Icon(Icons.add),
              label: Text(action),
            ),
          ]),
        );
    Future<void> schedule([Map? old]) async {
      await editPlan(context, prefs!, plans, old: old, day: DateTime.now());
      if (mounted) change(() {});
    }
    void star(Map x) {
      final picked = todayPlans.where((y) => y['top'] == today).length;
      if (x['top'] != today && picked >= 3) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You already have 3. Unstar one first.')));
        return;
      }
      change(() => x['top'] = x['top'] == today ? null : today);
      prefs!.setString('plans', jsonEncode(plans));
    }

    Widget row(Map x) => Row(children: [
          Expanded(child: CheckRow(Item(x['n'] as String, false, planDone(x)), () => toggle(x['done'] as List, 'plans'), () => schedule(x))),
          IconButton(tooltip: x['top'] == today ? 'Remove from Top 3' : 'Add to Top 3', icon: Icon(x['top'] == today ? Icons.star : Icons.star_border), onPressed: () => star(x)),
        ]);
    List<Widget> planRows(bool selfCare) => [
          for (final x in todayPlans)
            if (x['top'] != today && (x['k'] == 'Self-care') == selfCare) row(x as Map),
        ];
    final top = [for (final x in todayPlans) if (x['top'] == today) row(x as Map)];

    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(T.l), children: [
          Text(hello, style: text.headlineMedium),
          Text(MaterialLocalizations.of(context).formatFullDate(now), style: text.bodyMedium),
          const SizedBox(height: T.xl),
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: score),
              duration: T.motion(context, T.slow),
              curve: T.curve,
              builder: (context, v, _) => Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0015)
                  ..rotateX(score == 0 ? 0 : -0.5 * (1 - (v / score).clamp(0.0, 1.0))),
                child: RepaintBoundary(
                child: CustomPaint(
                  size: const Size.square(260),
                  painter: Ring(v),
                  child: SizedBox.square(
                    dimension: 260,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('${(v * 100).round()}', style: text.displayLarge),
                      Text('Today’s score', style: text.labelMedium),
                      AnimatedScale(
                        scale: score >= 1 ? 1 : 0,
                        duration: T.motion(context, T.slow),
                        curve: T.spring,
                        child: const Icon(Icons.emoji_events, size: 32, color: C.lime, shadows: [Shadow(color: C.black, blurRadius: 4)]),
                      ),
                    ]),
                  ),
                ),
              ),
              ),
            ),
          ),
          const SizedBox(height: T.l),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: xp.toDouble()),
            duration: T.motion(context, T.slow),
            curve: T.curve,
            builder: (context, v, _) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              TweenAnimationBuilder<double>(
                key: ValueKey(streak),
                tween: Tween(begin: 0.5, end: 1),
                duration: T.motion(context, T.slow),
                curve: T.spring,
                builder: (_, s, child) => Transform.scale(scale: s, child: child),
                child: const CircleAvatar(radius: 16, backgroundColor: C.lime, child: Icon(Icons.local_fire_department, size: 20, color: C.black)),
              ),
              Text('  $streak day streak, ${v.round()} XP', style: text.titleMedium),
            ]),
          ),
          Text(const [
            'Small steps, every day.',
            'Start before you feel ready.',
            'One finished thing beats five planned.',
            'Show up today. Improve tomorrow.',
            'Rest is part of the work.',
          ][now.day % 5], textAlign: TextAlign.center, style: text.bodyMedium),
          const SizedBox(height: T.xl),
          box('Top 3 today', top.isEmpty ? [const Text('Tap the star on up to three tasks below.')] : top, 'Schedule task', () => schedule()),
          const SizedBox(height: T.m),
          box('Today’s plan', planRows(false), 'Schedule task', () => schedule()),
          const SizedBox(height: T.m),
          section('Habits', true),
          const SizedBox(height: T.m),
          const SizedBox(height: T.s),
          Text('Press and hold a task or habit to edit or delete it.', style: text.labelMedium),
          const SizedBox(height: T.m),
          box('Self-care', planRows(true), 'Schedule', () => schedule()),
          const SizedBox(height: T.m),
          if (sundayToday.isNotEmpty) ...[
            Tilt(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Sunday routine', style: text.titleMedium),
                for (final x in sundayToday)
                  CheckRow(Item(x['n'] as String, false, careDone(x as Map)), () => toggle(x['log'] as List, 'routine:sunday'), () {}),
              ]),
            ),
            const SizedBox(height: T.m),
          ],
          const HealthBox(),
          const SizedBox(height: T.m),
          Tilt(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('At a glance', style: text.titleMedium),
              Text('Study: ${todaySum('study').round()} min'),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Layered ring: stacked offset arcs give it physical depth.
class Ring extends CustomPainter {
  Ring(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final arc = r.deflate(20);
    Paint p(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = 24
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arc.shift(const Offset(0, 10)), 0, 2 * pi, false, p(C.black.withAlpha(60)));
    canvas.drawArc(arc, 0, 2 * pi, false, p(C.silver));
    if (v <= 0) return;
    for (var d = 8; d >= 0; d -= 2) {
      canvas.drawArc(arc.shift(Offset(0, d.toDouble())), -pi / 2, 2 * pi * v, false,
          p(d == 0 ? C.lime : C.slate));
    }
  }

  @override
  bool shouldRepaint(Ring old) => old.v != v;
}

/// Floating card that leans back slightly while pressed.
class Tilt extends StatefulWidget {
  const Tilt({super.key, required this.child});
  final Widget child;
  @override
  State<Tilt> createState() => _TiltState();
}

class _TiltState extends State<Tilt> {
  bool down = false;
  @override
  Widget build(BuildContext context) => Rise(
        child: Listener(
        onPointerDown: (_) => setState(() => down = true),
        onPointerUp: (_) => setState(() => down = false),
        onPointerCancel: (_) => setState(() => down = false),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: down ? 1 : 0),
          duration: T.motion(context, T.fast),
          builder: (context, t, child) => Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateX(-0.025 * t),
            child: Container(
              padding: const EdgeInsets.all(T.l),
              decoration: BoxDecoration(
                gradient: cardGradient(context),
                border: Border.all(color: C.ivory.withAlpha(90)),
                borderRadius: BorderRadius.circular(T.radius),
                boxShadow: [
                  BoxShadow(color: C.black.withAlpha(50), blurRadius: 24 - 14 * t, offset: Offset(0, 12 - 8 * t)),
                ],
              ),
              child: child,
            ),
          ),
          child: widget.child,
        ),
      ));
}

class CheckRow extends StatelessWidget {
  const CheckRow(this.item, this.onTap, this.onEdit, {super.key});
  final Item item;
  final VoidCallback onTap, onEdit;
  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium!;
    return Semantics(
      checked: item.done,
      child: InkWell(
        onTap: onTap,
        onLongPress: onEdit,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: T.s + 4),
          child: Row(children: [
            AnimatedContainer(
              duration: T.motion(context, T.slow),
              curve: T.spring,
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: item.done ? C.lime : C.ivory,
                borderRadius: BorderRadius.circular(item.done ? 14 : 8),
                border: Border.all(color: C.black, width: 2),
              ),
              child: AnimatedScale(
                scale: item.done ? 1 : 0,
                duration: T.motion(context, T.slow),
                curve: T.spring,
                child: const Icon(Icons.check, size: 18, color: C.black),
              ),
            ),
            const SizedBox(width: T.m),
            Expanded(
              child: AnimatedDefaultTextStyle(
                duration: T.motion(context, T.slow),
                style: style.copyWith(
                  color: item.done ? style.color!.withAlpha(140) : style.color,
                  decoration: item.done ? TextDecoration.lineThrough : null,
                ),
                child: Text(item.name),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
