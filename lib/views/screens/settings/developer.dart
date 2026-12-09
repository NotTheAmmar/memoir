import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:android_path_provider/android_path_provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/main.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Developer Options Settings
class DeveloperSettings extends StatefulWidget {
  const DeveloperSettings({super.key});

  @override
  State<DeveloperSettings> createState() => _DeveloperSettingsState();
}

class _DeveloperSettingsState extends State<DeveloperSettings> {
  /// Exports the device private and public RSA Keys into a json file
  Future<void> _exportKeys() async {
    final bool granted = await checkPermissions();
    if (!mounted) return;
    if (!granted) {
      context.messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 3),
          showCloseIcon: true,
          content: Text("Need Storage Permission"),
        ),
      );
      return;
    }

    final String documentsDir = await AndroidPathProvider.documentsPath;
    File file = await File(
      "$documentsDir/Memoir/Keys.json",
    ).create(recursive: true);

    Map<String, String> data = {
      "Private Key": UserPreferences.privateKey,
      "Public Key": UserPreferences.publicKey,
    };
    String jsonData = jsonEncode(data);
    Uint8List bytes = utf8.encode(jsonData);

    await file.writeAsBytes(bytes);
    if (!mounted) return;
    context.messenger.showSnackBar(
      const SnackBar(
        content: Text("Keys Exported"),
        duration: Duration(seconds: 2),
        showCloseIcon: true,
      ),
    );
  }

  /// Updates [UserPreferences.promptPrivateKey]
  void _onPromptPrivatekeyChange(bool value) {
    setState(() => UserPreferences.promptPrivateKey = value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Developer Options")),
      body: RetroBackdrop(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            const RetroSectionHeader("Diagnostics & Keys"),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    onTap: _exportKeys,
                    leading: FaIcon(
                      FontAwesomeIcons.fileExport,
                      size: 18,
                      color: context.colorScheme.onSurfaceVariant,
                    ),
                    title: const Text("Export Keys"),
                    subtitle: const Text(
                      "Write legacy RSA keypair to Documents/Memoir/Keys.json",
                    ),
                  ),
                  const Divider(),
                  SwitchListTile(
                    value: UserPreferences.promptPrivateKey,
                    onChanged: _onPromptPrivatekeyChange,
                    title: const Text("Prompt Private Key"),
                    subtitle: const Text(
                      "Asks for private key while restoring legacy RSA containers",
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
