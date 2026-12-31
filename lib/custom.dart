import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'modules.dart';

/// One dialog with several text boxes; returns null if dismissed.
Future<List<String>?> askFields(BuildContext context, String title, List<String> labels, [List<String>? initial]) {
  final values = initial ?? List.filled(labels.length, '', growable: true);
  return showDialog<List<String>>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var n = 0; n < labels.length; n++)
            TextFormField(initialValue: values[n], decoration: InputDecoration(labelText: labels[n]), onChanged: (v) => values[n] = v.trim()),
        ]),
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(c, values), child: const Text('Save'))],
    ),
  );
}

List<String> splitList(String s) => s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toSet().toList();

class CustomPage extends StatefulWidget {
  const CustomPage(this.name, {super.key});
  final String name;
  @override
  State<CustomPage> createState() => _CustomPageState();
}

class _CustomPageState extends State<CustomPage> {
  SharedPreferences? prefs;
  List entries = [], fields = [], checks = [];
  String note = '';
  int view = 0;
  String metric = 'Time';
  static const stages = ['To do', 'Doing', 'Done'];

  Widget chart() {
    final last = entries.take(8).toList().reversed.toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: T.s, children: [
        for (final n in ['Time', ...fields]) ChoiceChip(label: Text('$n'), selected: metric == n, onSelected: (_) => setState(() => metric = '$n')),
      ]),
      const SizedBox(height: T.m),
      Bars(
        [for (final e in last) double.tryParse('${e['f']?[metric] ?? ''}') ?? 0],
        labels: [for (final e in last) (e['d'] as String).substring(5)],
      ),
      const Text('Latest 8 entries. Text values show as 0.'),
    ]);
  }

  Widget board() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var s = 0; s < 3; s++) ...[
          Text(stages[s], style: Theme.of(context).textTheme.titleMedium),
          for (final e in entries.where((e) => (e['st'] ?? 0) == s))
            Card(
              child: ListTile(
                title: Text('${e['d']}, ${e['f']?['Time'] ?? ''} min'),
                subtitle: Text('${e['note'] ?? ''}'),
                onTap: () => edit(e as Map),
                trailing: PopupMenuButton<int>(
                  tooltip: 'Move',
                  onSelected: (v) => change(() => e['st'] = v),
                  itemBuilder: (_) => [for (var n = 0; n < 3; n++) PopupMenuItem(value: n, child: Text('Move to ${stages[n]}'))],
                ),
              ),
            ),
        ],
      ]);

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      List read(String k) => jsonDecode(p.getString(k) ?? '[]') as List;
      setState(() {
        prefs = p;
        entries = read('c:${widget.name}');
        fields = read('fields:${widget.name}');
        checks = read('check:${widget.name}');
        note = p.getString('note:${widget.name}') ?? '';
      });
    });
  }

  void change(VoidCallback f) {
    setState(f);
    prefs!.setString('c:${widget.name}', jsonEncode(entries));
    prefs!.setString('fields:${widget.name}', jsonEncode(fields));
    prefs!.setString('check:${widget.name}', jsonEncode(checks));
    prefs!.setString('note:${widget.name}', note);
  }

  /// One entry holds time, every field, the checklist ticks and a note.
  Future<void> edit([Map? old]) async {
    final values = Map<String, dynamic>.from(old?['f'] as Map? ?? {});
    final ticked = <String>{...?(old?['c'] as List?)?.cast<String>()};
    var date = old == null ? DateTime.now() : DateTime.parse(old['d'] as String);
    var memo = old?['note'] as String? ?? '';
    Widget box(String label, String key, {TextInputType? type}) => TextFormField(
          initialValue: '${values[key] ?? ''}',
          keyboardType: type,
          decoration: InputDecoration(labelText: label),
          onChanged: (v) => values[key] = v.trim(),
        );
    String? error;
    final action = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) => AlertDialog(
          title: Text(old == null ? 'New entry' : 'Edit entry'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.onSurface),
                icon: const Icon(Icons.event),
                label: Text(MaterialLocalizations.of(c).formatMediumDate(date)),
                onPressed: () async {
                  final d = await showDatePicker(context: c, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2100));
                  if (d != null && c.mounted) refresh(() => date = d);
                },
              ),
              box('Time (minutes)', 'Time', type: const TextInputType.numberWithOptions(decimal: true)),
              for (final n in fields) box(n as String, n),
              for (final x in checks)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(x['n'] as String),
                  value: ticked.contains(x['n']),
                  onChanged: (v) => refresh(() => v == true ? ticked.add(x['n'] as String) : ticked.remove(x['n'])),
                ),
              TextFormField(initialValue: memo, decoration: const InputDecoration(labelText: 'Note'), onChanged: (v) => memo = v.trim()),
              if (error != null) Text(error!),
            ]),
          ),
          actions: [
            if (old != null)
              TextButton(onPressed: () => Navigator.pop(c, 'delete'), child: Text('Delete', style: TextStyle(color: Theme.of(c).colorScheme.onSurface))),
            FilledButton(
              onPressed: () {
                if (double.tryParse('${values['Time'] ?? ''}') == null) {
                  refresh(() => error = 'Enter the time in minutes');
                } else {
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
    // Pace (min per km) is worked out when there are Pace and KM or Distance fields.
    String? find(List<String> names) {
      for (final f in fields) {
        if (names.contains('$f'.toLowerCase())) return '$f';
      }
      return null;
    }
    final pace = find(['pace']), km = find(['km', 'distance']);
    if (pace != null && km != null) {
      final d = double.tryParse('${values[km] ?? ''}') ?? 0;
      final t = double.tryParse('${values['Time'] ?? ''}') ?? 0;
      if (d > 0 && t > 0) {
        final sec = (t * 60 / d).round();
        values[pace] = '${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')} /km';
      }
    }
    change(() {
      entries.remove(old);
      if (action == 'save') {
        entries.add({'t': widget.name, 'v': 0, 'd': dayKey(date), 'f': values, 'c': ticked.toList(), 'note': memo, 'st': old?['st'] ?? 0});
      }
      entries.sort((a, b) => (b['d'] as String).compareTo(a['d'] as String));
    });
  }

  Future<void> add(String title, void Function(String) apply) async {
    final r = await askFields(context, title, [title]);
    if (r != null && r[0].isNotEmpty && mounted) change(() => apply(r[0]));
  }

  Widget button(String label, VoidCallback onPressed) => TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface),
        onPressed: prefs == null ? null : onPressed,
        icon: const Icon(Icons.add),
        label: Text(label),
      );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.name, style: text.titleMedium)),
      floatingActionButton: FloatingActionButton(tooltip: 'New entry', onPressed: prefs == null ? null : () => edit(), child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.l, T.m, T.l, 96), children: [
        if (note.isNotEmpty) Text(note, style: text.bodyMedium),
        const SizedBox(height: T.m),
        SegmentedButton<int>(
          segments: const [ButtonSegment(value: 0, label: Text('Table')), ButtonSegment(value: 1, label: Text('Chart')), ButtonSegment(value: 2, label: Text('Board'))],
          selected: {view},
          onSelectionChanged: (s) => setState(() => view = s.first),
        ),
        const SizedBox(height: T.m),
        if (entries.isEmpty)
          const Empty('No entries yet. Tap + to add.')
        else if (view == 1)
          chart()
        else if (view == 2)
          board()
        else
          Panel(child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              showCheckboxColumn: false,
              columnSpacing: T.l,
              columns: [for (final h in ['Date', 'Time', ...fields, if (checks.isNotEmpty) 'Checklist', 'Note']) DataColumn(label: Text('$h'))],
              rows: [
                for (final e in entries)
                  DataRow(
                    onSelectChanged: (_) => edit(e as Map),
                    cells: [
                      DataCell(Text(e['d'] as String)),
                      DataCell(Text('${e['f']?['Time'] ?? ''}')),
                      for (final n in fields) DataCell(Text('${e['f']?[n] ?? ''}')),
                      if (checks.isNotEmpty) DataCell(Text('${checks.where((x) => (e['c'] as List?)?.contains(x['n']) ?? false).length} of ${checks.length}')),
                      DataCell(Text('${e['note'] ?? ''}')),
                    ],
                  ),
              ],
            ),
          )),
        const SizedBox(height: T.l),
        Text('Tracker setup', style: text.titleMedium),
        Wrap(spacing: T.s, children: [
          for (final f in fields) InputChip(label: Text(f as String), onDeleted: () => change(() => fields.remove(f))),
          for (final x in checks) InputChip(avatar: const Icon(Icons.check_box_outlined), label: Text(x['n'] as String), onDeleted: () => change(() => checks.remove(x))),
        ]),
        button('Add field', () => add('Field name', (v) {
              if (!fields.contains(v) && v != 'Time') fields.add(v);
            })),
        button('Add checklist item', () => add('Checklist item', (v) {
              if (!checks.any((x) => x['n'] == v)) checks.add({'n': v, 'done': false});
            })),
      ]),
    );
  }
}
