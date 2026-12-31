import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design.dart';
import 'finance.dart';
import 'modules.dart';

class PurchasesPage extends StatefulWidget {
  const PurchasesPage({super.key});
  @override
  State<PurchasesPage> createState() => _PurchasesPageState();
}

class _PurchasesPageState extends State<PurchasesPage> {
  SharedPreferences? prefs;
  List items = [];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        prefs = p;
        items = jsonDecode(p.getString('purchases') ?? '[]') as List;
      });
    });
  }

  Future<void> edit([Map? old]) async {
    var name = old?['n'] as String? ?? '';
    var price = old == null ? '' : '${old['p']}';
    var store = old?['s'] as String? ?? '';
    var date = old == null ? DateTime.now() : DateTime.parse(old['d'] as String);
    final action = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, refresh) => AlertDialog(
          title: Text(old == null ? 'Add purchase' : 'Edit purchase'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(initialValue: name, decoration: const InputDecoration(labelText: 'Product'), onChanged: (v) => name = v),
              TextFormField(initialValue: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price (₹)'), onChanged: (v) => price = v),
              TextFormField(initialValue: store, decoration: const InputDecoration(labelText: 'Purchased from'), onChanged: (v) => store = v),
              TextButton.icon(
                icon: const Icon(Icons.event),
                style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.onSurface),
                label: Text('Bought on ${MaterialLocalizations.of(c).formatMediumDate(date)}'),
                onPressed: () async {
                  final d = await showDatePicker(context: c, initialDate: date, firstDate: DateTime(2000), lastDate: DateTime.now());
                  if (d != null && c.mounted) refresh(() => date = d);
                },
              ),
            ]),
          ),
          actions: [
            if (old != null)
              TextButton(onPressed: () => Navigator.pop(c, 'delete'), child: Text('Delete', style: TextStyle(color: Theme.of(c).colorScheme.onSurface))),
            FilledButton(
              onPressed: () {
                final n = double.tryParse(price);
                if (name.trim().isNotEmpty && n != null && n.isFinite && n >= 0) Navigator.pop(c, 'save');
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    setState(() {
      items.remove(old);
      if (action == 'save') {
        items.add({'n': name.trim(), 'p': double.parse(price), 's': store.trim(), 'd': dayKey(date)});
      }
      items.sort((a, b) => (b['d'] as String).compareTo(a['d'] as String));
    });
    prefs!.setString('purchases', jsonEncode(items));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text('Purchases', style: text.titleMedium)),
      floatingActionButton: FloatingActionButton(tooltip: 'Add', onPressed: prefs == null ? null : () => edit(), child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.fromLTRB(T.l, T.m, T.l, 96), children: [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(rupees(items.fold(0.0, (s, e) => s + (e['p'] as num))), style: text.headlineMedium),
            Text('${items.length} purchases', style: text.labelMedium),
          ]),
        ),
        if (items.isEmpty) const Empty('No purchases yet. Tap + to add.'),
        for (final e in items)
          Panel(child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(e['n'] as String),
            subtitle: Text('${MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(e['d'] as String))}${e['s'] == '' ? '' : ', ${e['s']}'}'),
            trailing: Text(rupees((e['p'] as num).toDouble()), style: text.titleMedium),
            onTap: () => edit(e as Map),
          )),
      ]),
    );
  }
}
