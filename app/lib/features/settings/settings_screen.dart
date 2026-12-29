import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/providers.dart';
import '../steps/step_providers.dart';
import '../training/audio/tone_picker.dart';
import '../world/world_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: TonePicker(),
          ),
          Builder(
            builder: (context) => ListTile(
              leading: const Icon(Icons.upload_outlined),
              title: const Text('Spielstand sichern'),
              subtitle: const Text('Als Datei speichern oder verschicken'),
              onTap: () => _guard(context, () => _export(context, ref)),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Spielstand wiederherstellen'),
            subtitle: const Text('Ersetzt den aktuellen Spielstand'),
            onTap: () => _guard(context, () => _import(context, ref)),
          ),
        ],
      ),
    );
  }

  static Future<void> _guard(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on FormatException catch (error) {
      if (context.mounted) _say(context, error.message);
    } on Exception {
      if (context.mounted) _say(context, 'Das hat nicht geklappt.');
    }
  }

  static void _say(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  static Future<void> _export(BuildContext context, WidgetRef ref) async {
    // Das iPad verlangt eine Stelle, an der das Teilen-Menü aufgeht.
    final box = context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    final text = await ref.read(backupProvider).export();
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(utf8.encode(text), mimeType: 'application/json'),
        ],
        fileNameOverrides: const ['fitness-rpg-spielstand.json'],
        sharePositionOrigin: origin,
      ),
    );
  }

  static Future<void> _import(BuildContext context, WidgetRef ref) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (file == null) return;
    final text = utf8.decode(await file.readAsBytes());
    if (!context.mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Spielstand ersetzen?'),
        content: const Text(
          'Dein aktueller Fortschritt wird durch die Sicherung ersetzt.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ersetzen'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(backupProvider).restore(text);
    ref.invalidate(worldProvider);
    await ref.read(stepsProvider.notifier).refresh();
    if (context.mounted) _say(context, 'Spielstand wiederhergestellt.');
  }
}
