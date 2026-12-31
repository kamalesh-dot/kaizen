import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'modules.dart';
import 'custom.dart';

class StudyPage extends StatefulWidget {
  const StudyPage({super.key, this.subject});
  final String? subject;
  @override
  State<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends State<StudyPage> {
  SharedPreferences? prefs;
  List<Map<String, dynamic>> entries = [];
  int days = 7;
  List subjectList = [];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        prefs = p;
        subjectList = jsonDecode(p.getString('subjects') ?? '[]') as List;
        entries = (jsonDecode(p.getString('study') ?? '[]') as List).cast<Map<String, dynamic>>();
      });
    });
  }

  void save() {
    entries.sort((a, b) => (a['d'] as String).compareTo(b['d'] as String));
    prefs!.setString('study', jsonEncode(entries));
    setState(() {});
  }

  int sum(Iterable<Map<String, dynamic>> list, String k) => list.fold(0.0, (s, e) => s + ((e[k] ?? 0) as num)).round();
  String accuracy(Iterable<Map<String, dynamic>> list) {
    final q = sum(list, 'q');
    return q == 0 ? '-' : '${(sum(list, 'r') * 100 / q).round()}%';
  }

  Future<void> edit([Map<String, dynamic>? old]) async {
    var subject = old?['t'] as String? ?? widget.subject ?? '';
    var note = old?['note'] as String? ?? '';
    var minutes = old == null ? '' : '${(old['v'] as num).round()}';
    var asked = '${old?['q'] ?? ''}';
    var right = '${old?['r'] ?? ''}';
    var date = old == null ? DateTime.now() : DateTime.parse(old['d'] as String);
    String? error;
    Widget number(String label, String initial, ValueChanged<String> onChanged) => TextFormField(
          initialValue: initial,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: label),
          onChanged: onChanged,
        );
    final action = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) => AlertDialog(
          title: Text(old == null ? 'Add study session' : 'Edit session'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(initialValue: subject, decoration: const InputDecoration(labelText: 'Subject'), onChanged: (v) => subject = v),
              TextFormField(initialValue: note, decoration: const InputDecoration(labelText: 'What did you study?'), onChanged: (v) => note = v),
              number('Minutes', minutes, (v) => minutes = v),
              number('Questions attempted (optional)', asked, (v) => asked = v),
              number('Correct answers', right, (v) => right = v),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.onSurface),
                icon: const Icon(Icons.event),
                label: Text(MaterialLocalizations.of(c).formatMediumDate(date)),
                onPressed: () async {
                  final d = await showDatePicker(context: c, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2100));
                  if (d != null && c.mounted) refresh(() => date = d);
                },
              ),
              if (error != null) Text(error!),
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
                final m = int.tryParse(minutes);
                final q = asked.isEmpty ? 0 : int.tryParse(asked);
                final r = right.isEmpty ? 0 : int.tryParse(right);
                if (subject.trim().isEmpty || m == null || m < 0 || q == null || r == null || r < 0 || r > q) {
                  refresh(() => error = 'Enter a subject and minutes. Correct can’t exceed attempted.');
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
    if (old != null) entries.remove(old);
    if (action == 'save') {
      entries.add({
        't': subject.trim(),
        'note': note.trim(),
        'v': int.parse(minutes),
        'q': int.tryParse(asked) ?? 0,
        'r': int.tryParse(right) ?? 0,
        'd': dayKey(date),
      });
    }
    save();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final from = days == 0 ? '' : dayKey(DateTime(now.year, now.month, now.day - days + 1));
    final shown = entries.reversed.where((e) => (e['d'] as String).compareTo(from) >= 0 && (widget.subject == null || e['t'] == widget.subject)).toList();
    final subjects = {for (final e in shown) e['t'] as String};
    final week = [
      for (var i = 6; i >= 0; i--)
        sum(entries.where((e) => (widget.subject == null || e['t'] == widget.subject) && e['d'] == dayKey(DateTime(now.year, now.month, now.day - i))), 'v').toDouble()
    ];
    return Scaffold(
      appBar: AppBar(title: Text(widget.subject ?? 'Study', style: text.titleMedium)),
      floatingActionButton: FloatingActionButton(onPressed: prefs == null ? null : () => edit(), tooltip: 'Add', child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.l, T.m, T.l, 96), children: [
        if (widget.subject == null) ...[
          Text('Subjects', style: text.titleMedium),
          for (final n in {for (final s in subjectList) s['n'] as String, for (final e in entries) e['t'] as String})
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(n),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => StudyPage(subject: n)));
                if (mounted) {
                  setState(() {
                    entries = (jsonDecode(prefs!.getString('study') ?? '[]') as List).cast<Map<String, dynamic>>();
                    subjectList = jsonDecode(prefs!.getString('subjects') ?? '[]') as List;
                  });
                }
              },
            ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface),
            icon: const Icon(Icons.add),
            label: const Text('Add subject'),
            onPressed: prefs == null ? null : () async {
              final r = await askFields(context, 'New subject', ['Subject']);
              if (r == null || r[0].isEmpty || !mounted || subjectList.any((s) => s['n'] == r[0])) return;
              setState(() => subjectList.add({'n': r[0], 'topics': []}));
              prefs!.setString('subjects', jsonEncode(subjectList));
            },
          ),
        ] else ...[
          Text('Topics', style: text.titleMedium),
          for (final s in subjectList.where((s) => s['n'] == widget.subject))
            for (final t in s['topics'] as List)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t['n'] as String),
                value: t['done'] == true,
                onChanged: (v) {
                  setState(() => t['done'] = v);
                  prefs!.setString('subjects', jsonEncode(subjectList));
                },
              ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface),
            icon: const Icon(Icons.add),
            label: const Text('Add topic'),
            onPressed: prefs == null ? null : () async {
              final r = await askFields(context, 'New topic', ['Topic']);
              if (r == null || r[0].isEmpty || !mounted) return;
              setState(() {
                var found = subjectList.where((s) => s['n'] == widget.subject).firstOrNull;
                if (found == null) subjectList.add(found = {'n': widget.subject, 'topics': []});
                (found['topics'] as List).add({'n': r[0], 'done': false});
              });
              prefs!.setString('subjects', jsonEncode(subjectList));
            },
          ),
        ],
        SegmentedButton<int>(
          segments: const [ButtonSegment(value: 7, label: Text('7 days')), ButtonSegment(value: 30, label: Text('30 days')), ButtonSegment(value: 0, label: Text('All'))],
          selected: {days},
          onSelectionChanged: (s) => setState(() => days = s.first),
        ),
        const SizedBox(height: T.l),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${sum(shown, 'v')} min', style: text.headlineMedium),
            Text('${sum(shown, 'q')} questions, ${accuracy(shown)} accuracy', style: text.titleMedium),
          ]),
        ),
        const SizedBox(height: T.l),
        Text('Minutes, last 7 days', style: text.labelMedium),
        Bars(week),
        const SizedBox(height: T.l),
        if (subjects.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: T.l,
              columns: [for (final h in ['Subject', 'Min', 'Questions', 'Accuracy']) DataColumn(label: Text(h))],
              rows: [
                for (final s in subjects)
                  DataRow(cells: [
                    DataCell(Text(s)),
                    DataCell(Text('${sum(shown.where((e) => e['t'] == s), 'v')}')),
                    DataCell(Text('${sum(shown.where((e) => e['t'] == s), 'q')}')),
                    DataCell(Text(accuracy(shown.where((e) => e['t'] == s)))),
                  ]),
              ],
            ),
          ),
        if (shown.isEmpty) const Empty('No sessions yet. Tap + to add.'),
        for (final e in shown)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(e['t'] as String),
            subtitle: Text('${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(e['d'] as String))} ${e['note'] ?? ''}'),
            trailing: Text('${(e['v'] as num).round()} min', style: text.titleMedium),
            onTap: () => edit(e),
          ),
      ]),
    );
  }
}
