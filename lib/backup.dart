import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'modules.dart';
import 'reminders.dart';

void _say(BuildContext c, String message) {
  if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(message)));
}

Future<void> exportBackup(BuildContext context) async {
  try {
    final p = await SharedPreferences.getInstance();
    final text = jsonEncode({'app': 'kaizen', 'data': {for (final k in p.getKeys()) k: p.get(k)}});
    final saved = await FilePicker.saveFile(
      fileName: 'kaizen-backup-${dayKey(DateTime.now())}.json',
      bytes: Uint8List.fromList(utf8.encode(text)),
    );
    if (saved != null && context.mounted) _say(context, 'Backup saved');
  } catch (e) {
    if (context.mounted) _say(context, 'Backup failed: $e');
  }
}

/// Returns true when data was replaced.
Future<bool> restoreBackup(BuildContext context) async {
  try {
    final file = await FilePicker.pickFile();
    if (file == null) return false;
    final root = jsonDecode(utf8.decode(await file.readAsBytes()));
    if (root is! Map || root['app'] != 'kaizen') throw const FormatException('Not a Kaizen backup');
    // Check every value before touching the current data.
    final data = <String, Object>{};
    for (final e in (root['data'] as Map).entries) {
      final v = e.value;
      data[e.key as String] = switch (v) {
        String() || int() || double() || bool() => v as Object,
        List() => List<String>.from(v),
        _ => throw const FormatException('Damaged backup'),
      };
    }
    if (!context.mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Restore backup?'),
        content: const Text('This replaces everything currently in Kaizen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel', style: TextStyle(color: Theme.of(c).colorScheme.onSurface))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Restore')),
        ],
      ),
    );
    if (ok != true) return false;
    final p = await SharedPreferences.getInstance();
    await p.clear();
    for (final e in data.entries) {
      final v = e.value;
      if (v is String) await p.setString(e.key, v);
      if (v is int) await p.setInt(e.key, v);
      if (v is double) await p.setDouble(e.key, v);
      if (v is bool) await p.setBool(e.key, v);
      if (v is List<String>) await p.setStringList(e.key, v);
    }
    await syncReminders(p);
    themeMode.value = ThemeMode.values[p.getInt('theme') ?? 0];
    if (context.mounted) _say(context, 'Backup restored');
    return true;
  } catch (e) {
    if (context.mounted) _say(context, 'Restore failed: $e');
    return false;
  }
}
