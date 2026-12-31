import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'modules.dart';

const categories = ['Food', 'Travel', 'Bills', 'Shopping', 'Health', 'Study', 'Other'];

String rupees(double v) => '${v < 0 ? '-' : ''}₹${v.abs().toStringAsFixed(v == v.roundToDouble() ? 0 : 2)}';

class FinancePage extends StatefulWidget {
  const FinancePage({super.key});
  @override
  State<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends State<FinancePage> {
  SharedPreferences? prefs;
  List<Map<String, dynamic>> entries = [];
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        prefs = p;
        entries = (jsonDecode(p.getString('money') ?? '[]') as List).cast<Map<String, dynamic>>();
      });
    });
  }

  void save() {
    entries.sort((a, b) => (a['d'] as String).compareTo(b['d'] as String));
    prefs!.setString('money', jsonEncode(entries));
    setState(() {});
  }

  double total(Iterable<Map<String, dynamic>> list, bool income) =>
      list.where((e) => (e['i'] == true) == income).fold(0.0, (s, e) => s + (e['v'] as num));

  Future<void> edit([Map<String, dynamic>? old]) async {
    var name = old?['t'] as String? ?? '';
    var amount = old == null ? '' : '${old['v']}';
    var income = old?['i'] == true;
    var category = old?['c'] as String? ?? 'Other';
    var date = old == null ? DateTime.now() : DateTime.parse(old['d'] as String);
    final action = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) => AlertDialog(
          title: Text(old == null ? 'Add money entry' : 'Edit entry'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SegmentedButton<bool>(
                segments: const [ButtonSegment(value: false, label: Text('Expense')), ButtonSegment(value: true, label: Text('Income'))],
                selected: {income},
                onSelectionChanged: (s) => refresh(() => income = s.first),
              ),
              TextFormField(initialValue: name, decoration: const InputDecoration(labelText: 'Name'), onChanged: (v) => name = v),
              TextFormField(
                initialValue: amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount (₹)'),
                onChanged: (v) => amount = v,
              ),
              const SizedBox(height: T.m),
              if (!income)
                Wrap(spacing: T.s, children: [
                  for (final k in categories)
                    ChoiceChip(label: Text(k), selected: category == k, onSelected: (_) => refresh(() => category = k)),
                ]),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.onSurface),
                icon: const Icon(Icons.event),
                label: Text(MaterialLocalizations.of(c).formatMediumDate(date)),
                onPressed: () async {
                  final d = await showDatePicker(context: c, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2100));
                  if (d != null && c.mounted) refresh(() => date = d);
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
                final n = double.tryParse(amount);
                if (name.trim().isNotEmpty && n != null && n.isFinite && n > 0) Navigator.pop(c, 'save');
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
      entries.add({'t': name.trim(), 'v': double.parse(amount), 'd': dayKey(date), 'i': income, if (!income) 'c': category});
      month = DateTime(date.year, date.month);
    }
    save();
  }

  Future<void> setBudget() async {
    var value = '';
    final n = await showDialog<double>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Monthly budget'),
        content: TextFormField(
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Amount (₹), 0 to remove'),
          onChanged: (v) => value = v,
        ),
        actions: [
          FilledButton(
            onPressed: () {
              final n = double.tryParse(value);
              if (n != null && n.isFinite && n >= 0) Navigator.pop(c, n);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (n == null || !mounted) return;
    await prefs!.setDouble('budget', n);
    if (mounted) setState(() {});
  }

  Widget bar(double value) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(value: value.clamp(0.0, 1.0), minHeight: 12, color: C.lime, backgroundColor: C.slate),
      );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final key = dayKey(month).substring(0, 7);
    final shown = entries.reversed.where((e) => (e['d'] as String).startsWith(key)).toList();
    final spent = total(shown, false);
    final budget = prefs?.getDouble('budget') ?? 0;
    final byCategory = {
      for (final k in categories) k: total(shown.where((e) => (e['c'] ?? 'Other') == k), false),
    };
    Widget card(List<Widget> children) => Container(
          margin: const EdgeInsets.only(bottom: T.m),
          padding: const EdgeInsets.all(T.l),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(T.radius),
            boxShadow: [BoxShadow(color: C.black.withAlpha(50), blurRadius: 20, offset: const Offset(0, 10))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        );

    return Scaffold(
      appBar: AppBar(title: Text('Finance', style: text.titleMedium)),
      floatingActionButton: FloatingActionButton(onPressed: prefs == null ? null : () => edit(), tooltip: 'Add', child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.l, T.m, T.l, 96), children: [
        card([
          Text('Balance', style: text.labelMedium),
          Text(rupees(total(entries, true) - total(entries, false)), style: text.headlineMedium),
        ]),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(tooltip: 'Previous month', icon: const Icon(Icons.chevron_left), onPressed: () => setState(() => month = DateTime(month.year, month.month - 1))),
          Text(MaterialLocalizations.of(context).formatMonthYear(month), style: text.titleMedium),
          IconButton(tooltip: 'Next month', icon: const Icon(Icons.chevron_right), onPressed: () => setState(() => month = DateTime(month.year, month.month + 1))),
        ]),
        card([
          Text('Income ${rupees(total(shown, true))}', style: text.titleMedium),
          Text('Spent ${rupees(spent)}', style: text.titleMedium),
          const SizedBox(height: T.m),
          if (budget > 0) ...[
            bar(spent / budget),
            Text(spent <= budget ? '${rupees(budget - spent)} left of ${rupees(budget)}' : '${rupees(spent - budget)} over budget'),
          ],
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface),
            onPressed: prefs == null ? null : setBudget,
            child: Text(budget > 0 ? 'Change monthly budget' : 'Set monthly budget'),
          ),
        ]),
        card([
          Text('Spending, last 6 months', style: text.titleMedium),
          const SizedBox(height: T.m),
          Bars(
            [for (var i = 5; i >= 0; i--) total(entries.where((e) => (e['d'] as String).startsWith(dayKey(DateTime(month.year, month.month - i)).substring(0, 7))), false)],
            labels: [for (var i = 5; i >= 0; i--) const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][DateTime(month.year, month.month - i).month - 1]],
          ),
        ]),
        if (spent > 0)
          card([
            Text('Where it went', style: text.titleMedium),
            for (final e in byCategory.entries.where((e) => e.value > 0)) ...[
              const SizedBox(height: T.m),
              Text('${e.key}: ${rupees(e.value)}'),
              bar(e.value / spent),
            ],
          ]),
        if (shown.isEmpty) const Text('No entries this month. Tap + to add.'),
        for (final e in shown)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(e['t'] as String),
            subtitle: Text('${e['i'] == true ? 'Income' : e['c'] ?? 'Other'}, ${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(e['d'] as String))}'),
            trailing: Text('${e['i'] == true ? '+' : '-'}${rupees((e['v'] as num).toDouble())}', style: text.titleMedium),
            onTap: () => edit(e),
          ),
      ]),
    );
  }
}
