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

  /// Date is set automatically (editable) and time in minutes is mandatory.
  Future<void> edit([Map? old]) async {
    final names = [for (final f in fields) f as String];
    final values = old?['f'] as Map? ?? {};
    final r = await askFields(context, old == null ? 'New entry' : 'Edit entry', ['Date (YYYY-MM-DD)', 'Time (minutes)', ...names], [
      old?['d'] as String? ?? dayKey(DateTime.now()),
      '${values['Time'] ?? ''}',
      for (final f in names) '${values[f] ?? ''}',
    ]);
    if (r == null || !mounted) return;
    if (DateTime.tryParse(r[0]) == null || double.tryParse(r[1]) == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Not saved: enter a valid date and time in minutes')));
      return;
    }
    change(() {
      entries.remove(old);
      entries.add({'t': widget.name, 'v': 0, 'd': dayKey(DateTime.parse(r[0])), 'f': {...values, 'Time': r[1], for (var n = 0; n < names.length; n++) names[n]: r[n + 2]}});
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
        Wrap(spacing: T.s, children: [for (final f in fields) InputChip(label: Text(f as String), onDeleted: () => change(() => fields.remove(f)))]),
        button('Add field', () => add('Field name', (v) {
              if (!fields.contains(v) && v != 'Time') fields.add(v);
            })),
        Text('Checklist', style: text.titleMedium),
        for (final x in checks)
          CheckboxListTile(
            title: Text(x['n'] as String),
            value: x['done'] == true,
            onChanged: (v) => change(() => x['done'] = v),
            secondary: IconButton(tooltip: 'Delete', icon: const Icon(Icons.close), onPressed: () => change(() => checks.remove(x))),
          ),
        button('Add checklist item', () => add('Checklist item', (v) => checks.add({'n': v, 'done': false}))),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Notes', style: text.titleMedium),
          subtitle: Text(note.isEmpty ? 'Tap to write a note' : note),
          onTap: prefs == null
              ? null
              : () async {
                  final r = await askFields(context, 'Notes', ['Note'], [note]);
                  if (r != null && mounted) change(() => note = r[0]);
                },
        ),
        Text('Entries', style: text.titleMedium),
        for (final e in entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(e['d'] as String),
            subtitle: Text(e['f'] == null ? '${e['t']}: ${e['v']}' : (e['f'] as Map).entries.map((x) => '${x.key}: ${x.value}').join(', ')),
            onTap: () => edit(e as Map),
            trailing: IconButton(tooltip: 'Delete', icon: const Icon(Icons.close), onPressed: () => change(() => entries.remove(e))),
          ),
      ]),
    );
  }
}
