import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'main.dart';
import 'modules.dart';

const levels = ['Low', 'Medium', 'High'];

class ItemsPage extends StatefulWidget {
  const ItemsPage({super.key, required this.habits});
  final bool habits;
  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  SharedPreferences? prefs;
  List<Item> all = [];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        prefs = p;
        all = (jsonDecode(p.getString('items') ?? '[]') as List).map(Item.fromJson).toList();
      });
    });
  }

  void change(VoidCallback f) {
    setState(f);
    prefs!.setString('items', jsonEncode(all));
  }

  int streak(Item i) {
    final now = DateTime.now();
    bool hit(int d) => i.log.contains(dayKey(DateTime(now.year, now.month, now.day - d)));
    var n = 0;
    while (hit(n + 1)) {
      n++;
    }
    return hit(0) ? n + 1 : n;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final list = all.where((i) => i.habit == widget.habits).toList();
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: Text(widget.habits ? 'Habits' : 'Tasks', style: text.titleMedium)),
      body: list.isEmpty
          ? const Center(child: Empty('Add your first one from Today.'))
          : widget.habits
              ? ListView(padding: const EdgeInsets.all(T.l), children: [
                  for (final i in list) ...[
                    Text(i.name, style: text.titleMedium),
                    Row(children: [
                      if (streak(i) >= 3)
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: T.motion(context, T.slow),
                          curve: T.spring,
                          builder: (_, v, child) => Transform.scale(scale: v, child: child),
                          child: const CircleAvatar(radius: 14, backgroundColor: C.lime, child: Icon(Icons.local_fire_department, size: 18, color: C.black)),
                        ),
                      Text(' ${streak(i)} day streak, ${[for (var d = 0; d < 7; d++) dayKey(DateTime(now.year, now.month, now.day - d))].where(i.log.contains).length} of the last 7 days', style: text.labelMedium),
                    ]),
                    const SizedBox(height: T.s),
                    Wrap(spacing: 4, runSpacing: 4, children: [
                      for (var d = 27; d >= 0; d--)
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: i.log.contains(dayKey(DateTime(now.year, now.month, now.day - d))) ? C.lime : C.silver,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                    ]),
                    const SizedBox(height: T.l),
                  ],
                ])
              : ReorderableListView(
                  padding: const EdgeInsets.all(T.m),
                  buildDefaultDragHandles: false,
                  onReorder: (from, to) => change(() {
                    if (to > from) to--;
                    final moved = list.removeAt(from);
                    list.insert(to, moved);
                    all = [...all.where((i) => i.habit), ...list];
                  }),
                  children: [
                    for (var n = 0; n < list.length; n++)
                      Dismissible(
                        key: ObjectKey(list[n]),
                        background: Container(color: C.slate, child: const Icon(Icons.delete, color: C.ivory)),
                        onDismissed: (_) {
                          final gone = list[n];
                          final at = all.indexOf(gone);
                          change(() => all.remove(gone));
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text('Deleted ${gone.name}'),
                            action: SnackBarAction(
                              label: 'Undo',
                              onPressed: () {
                                if (mounted) change(() => all.insert(at.clamp(0, all.length), gone));
                              },
                            ),
                          ));
                        },
                        child: CheckboxListTile(
                          controlAffinity: ListTileControlAffinity.leading,
                          value: list[n].done,
                          onChanged: (v) => change(() => list[n].done = v!),
                          title: Text(list[n].name),
                          subtitle: Align(
                            alignment: Alignment.centerLeft,
                            child: ActionChip(
                              label: Text('${levels[list[n].priority]} priority'),
                              onPressed: () => change(() => list[n].priority = (list[n].priority + 1) % 3),
                            ),
                          ),
                          secondary: ReorderableDragStartListener(index: n, child: const Icon(Icons.drag_handle)),
                        ),
                      ),
                  ],
                ),
    );
  }
}
