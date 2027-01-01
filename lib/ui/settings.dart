import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/prefs.dart';
import '../db/json.dart';
import '../db/repo.dart';
import '../ui/edit.dart';
import '../util/util.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.reload});

  final void Function() reload;

  @override
  State<StatefulWidget> createState() => SettingsPageState();
}

class SettingsPageState extends State<SettingsPage> {
  late final Repository repo = context.read();
  late final Prefs prefs = context.read();

  @override
  Widget build(BuildContext context) {
    Widget header(String text) => Container(
      padding: .only(left: 16, top: 16),
      child: Text(
        text,
        style: context.textTheme.titleMedium?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
        textAlign: .start,
      ),
    );

    Widget actionButton({
      required IconData icon,
      required String label,
      required void Function()? onPressed,
    }) => FilledButton.tonalIcon(
      icon: Icon(icon),
      label: Text(label),
      onPressed: onPressed,
    );

    return Column(
      crossAxisAlignment: .stretch,
      children: [
        header("Reviewing"),
        SwitchListTile(
          title: Text("Hide treble line"),
          subtitle: Text("Treble line will only be shown when nearby"),
          value: prefs.hideTreble,
          onChanged: (v) => setState(() => prefs.hideTreble = v),
        ),
        SwitchListTile(
          title: Text("Manually finish reviews"),
          subtitle: Text('Tests that you know where each place bell ends'),
          value: prefs.manualFinish,
          onChanged: (v) => setState(() => prefs.manualFinish = v),
        ),
        SwitchListTile(
          title: Text("Test place bell order"),
          subtitle: Text('Asks what the next place bell is before each review'),
          value: prefs.testOrder,
          onChanged: (v) => setState(() => prefs.testOrder = v),
        ),

        // Actions
        header("Actions"),
        Container(
          padding: .all(16),
          child: Wrap(
            alignment: .start,
            spacing: 16,
            runSpacing: 16,
            children: [
              actionButton(
                icon: Icons.download,
                label: "Import",
                onPressed: () async {
                  try {
                    final file = await FilePicker.pickFile(
                      dialogTitle: "Import methods.json...",
                    );
                    if (file == null) return;
                    await repo.udb.importJson(
                      await utf8.decodeStream(file.readAsByteStream()),
                    );
                  } catch (e) {
                    if (!context.mounted) return;
                    error(context, e);
                  }
                },
              ),
              actionButton(
                icon: Icons.upload,
                label: "Export",
                onPressed: () async {
                  try {
                    await FilePicker.saveFile(
                      fileName: 'methods.json',
                      bytes: utf8.encode(await repo.udb.exportJson()),
                    );
                  } catch (e) {
                    if (!context.mounted) return;
                    error(context, e);
                  }
                },
              ),
              actionButton(
                icon: Icons.delete_forever,
                label: "Delete all data",
                onPressed: () async {
                  if (await yesNoDialog(
                    context,
                    "Reset Database?",
                    Text("This will delete all of your saved progress."),
                  )) {
                    repo.udb.reset();
                  }
                },
              ),
              if (kDebugMode)
                actionButton(
                  icon: Icons.add,
                  label: "Add custom method",
                  onPressed: () async {
                    final b = await context.push((_) => EditPage());
                    if (b == true) widget.reload();
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}
