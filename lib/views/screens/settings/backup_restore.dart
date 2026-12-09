import 'dart:convert';
import 'dart:io';

import 'package:android_path_provider/android_path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/controllers/encryptor.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/main.dart';
import 'package:memoir/models/category.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/screens/settings/widgets/expansion_list_tile.dart';
import 'package:memoir/views/sheets/backup_passphrase.dart';
import 'package:memoir/views/sheets/confirm_action.dart';
import 'package:memoir/views/sheets/private_key.dart';
import 'package:memoir/views/sheets/public_key_scanner.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Backup & Restore Settings
class BackupRestoreSettings extends StatefulWidget {
  const BackupRestoreSettings({super.key});

  @override
  State<BackupRestoreSettings> createState() => _BackupRestoreSettingsState();
}

class _BackupRestoreSettingsState extends State<BackupRestoreSettings> {
  /// Whether the user restored [my.Container]s from a file
  bool _didImport = false;

  /// Whether an export or import crypto task is running
  bool _busy = false;

  /// Group Value aka current selected value for radio button
  late (bool, bool) _radioGroupValue;

  @override
  void initState() {
    super.initState();

    _radioGroupValue = (
      UserPreferences.showOverrideChoice,
      UserPreferences.keepNewPassword,
    );
  }

  Future<void> _writeBackupFile(String encryptedData) async {
    final List<int> dataBytes = utf8.encode(encryptedData);
    final String documentsDir = await AndroidPathProvider.documentsPath;
    final String date = DateTime.now().toString().substring(0, 10);
    final File exportFile = await File(
      "$documentsDir/Memoir/Backup $date.bin",
    ).create(recursive: true);

    await exportFile.writeAsBytes(dataBytes);
  }

  /// Exports all containers encrypted with Argon2id + AES-256-GCM using [passphrase].
  Future<void> _exportWithPassphrase(String? passphrase) async {
    if (passphrase == null || passphrase.isEmpty) return;

    setState(() => _busy = true);
    try {
      final List<my.Container> containers = await SQLite.getContainers();
      final String jsonData = jsonEncode(containers);
      final String encryptedData = await Encryptor.encryptBackupWithPassphrase(
        jsonData,
        passphrase,
      );
      await _writeBackupFile(encryptedData);

      if (!mounted) return;
      context.messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          showCloseIcon: true,
          content: Text(
            "Exported Containers to \"Internal Storage/Documents/Memoir\"",
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      context.messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          showCloseIcon: true,
          content: Text("Failed to Export Backup"),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Encodes the containers in json then encrypts using the legacy RSA public key,
  /// and exports to a `.bin` file
  Future<void> _exportWithLegacyRsa(String? publicKey) async {
    if (publicKey == null) return;

    setState(() => _busy = true);
    try {
      final List<my.Container> containers = await SQLite.getContainers();
      final String jsonData = jsonEncode(containers);
      final String encryptedData = Encryptor.encryptFile(jsonData, publicKey);
      await _writeBackupFile(encryptedData);

      if (!mounted) return;
      context.messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          showCloseIcon: true,
          content: Text(
            "Exported Containers to \"Internal Storage/Documents/Memoir\"",
          ),
        ),
      );
    } catch (exception) {
      if (!mounted) return;
      context.messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          showCloseIcon: true,
          content: Text("Invalid Public Key"),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _ensureStoragePermission() async {
    final bool granted = await checkPermissions();
    if (!mounted) return false;

    if (!granted) {
      context.messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 3),
          showCloseIcon: true,
          content: Text("Need Storage Permission"),
        ),
      );
    }
    return granted;
  }

  /// Prompts for Master Password or custom passphrase and exports a v2 `.bin` backup.
  Future<void> _onBackupTapped() async {
    if (_busy) return;
    if (!await _ensureStoragePermission() || !mounted) return;

    final String? passphrase = await showModalBottomSheet<String>(
      elevation: 10,
      enableDrag: false,
      isDismissible: false,
      isScrollControlled: true,
      context: context,
      builder: (_) => const BackupPassphraseSheet(isExport: true),
    );
    await _exportWithPassphrase(passphrase);
  }

  /// Transitional legacy RSA export (scheduled for removal in v4.0.0).
  Future<void> _onLegacyRsaBackupTapped() async {
    if (_busy) return;
    if (!await _ensureStoragePermission() || !mounted) return;

    final String? publicKey = await showModalBottomSheet<String>(
      elevation: 10,
      enableDrag: false,
      isDismissible: false,
      context: context,
      builder: (_) => const PublicKeyScannerSheet(),
    );
    await _exportWithLegacyRsa(publicKey);
  }

  /// Based on UserPreference, asks the user whether to override an already
  /// existing password
  Future<bool> _shouldOverridePassword(String container) async {
    if (UserPreferences.showOverrideChoice) {
      if (!mounted) return false;
      final bool? choiceResult = await showModalBottomSheet<bool>(
        elevation: 10,
        enableDrag: false,
        isDismissible: false,
        context: context,
        builder:
            (_) => ConfirmActionSheet(
              title: 'Override $container Password',
              content:
                  "Doing so will replace the current Password with new Password",
              declineText: "Keep Old",
              acceptText: "Keep New",
            ),
      );

      return choiceResult ?? false;
    }

    return UserPreferences.keepNewPassword;
  }

  /// Imports decrypted container JSON payload into SQLite, handling duplicates
  /// and auto-categorization for older backups.
  Future<void> _importDecryptedJson(String jsonData) async {
    // Do not annotate the list, cannot be typecasted
    List data = jsonDecode(jsonData);

    // Implicitly Looping over every container
    await Future.forEach(data, (container) async {
      final bool doesNameExists = await SQLite.doesNameExists(
        container['name'],
      );

      if (doesNameExists) {
        final bool overridePassword = await _shouldOverridePassword(
          container["name"],
        );

        if (overridePassword) {
          return SQLite.overridePassword(
            container['name'],
            container['password'],
            username: container['username'] ?? '',
            email: container['email'] ?? '',
            phone: container['phone'] ?? '',
          );
        }
      } else {
        final List<String> linkedSites =
            (container['linked_sites'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [];
        final bool hasCategoryKey =
            container is Map &&
            (container.containsKey('categories') ||
                container.containsKey('category'));
        final List<String> categories =
            hasCategoryKey
                ? ContainerCategories.decode(
                  container['categories'] ?? container['category'],
                )
                : ContainerCategories.suggestList(
                  name: (container['name'] as String?) ?? '',
                  url: (container['url'] as String?) ?? '',
                  linkedSites: linkedSites,
                  allowedCategories: UserPreferences.allActiveCategories,
                );
        for (final String category in categories) {
          UserPreferences.addCustomCategory(category);
        }

        return SQLite.addContainer(
          container['name'],
          container['password'],
          username: container['username'] ?? '',
          email: container['email'] ?? '',
          phone: container['phone'] ?? '',
          url: container['url'] ?? '',
          notes: container['notes'] ?? '',
          faviconUrl: container['favicon_url'] ?? '',
          linkedSites: linkedSites,
          categories: categories,
        );
      }
    });

    _didImport = true;

    if (!mounted) return;
    context.messenger.showSnackBar(
      const SnackBar(content: Text("Imported Containers")),
    );
  }

  /// Checks for storage permissions, picks a `.bin` file, detects v2 passphrase
  /// vs. legacy RSA v1 format, prompts accordingly, and restores containers.
  Future<void> _onRestoreTapped() async {
    if (_busy) return;
    if (!await _ensureStoragePermission() || !mounted) return;

    final String directory = await AndroidPathProvider.documentsPath;
    final PlatformFile? file = await FilePicker.pickFile(
      dialogTitle: "Pick Backup File",
      allowedExtensions: ['bin'],
      initialDirectory: directory,
      type: FileType.custom,
    );
    final String? filePath = file?.path;
    if (filePath == null || !mounted) return;

    try {
      final List<int> rawBytes = await File(filePath).readAsBytes();
      final String encryptedData = utf8.decode(rawBytes);
      final BackupFormat format = Encryptor.detectBackupFormat(encryptedData);
      if (!mounted) return;

      switch (format) {
        case BackupFormat.passphraseV2:
          final String? passphrase = await showModalBottomSheet<String>(
            elevation: 10,
            enableDrag: false,
            isDismissible: false,
            isScrollControlled: true,
            context: context,
            builder: (_) => const BackupPassphraseSheet(isExport: false),
          );
          if (passphrase == null || passphrase.isEmpty || !mounted) return;

          setState(() => _busy = true);
          final String jsonData = await Encryptor.decryptBackupWithPassphrase(
            encryptedData,
            passphrase,
          );
          await _importDecryptedJson(jsonData);
        case BackupFormat.legacyRsaV1:
          String? privateKey;
          if (UserPreferences.promptPrivateKey) {
            privateKey = await showModalBottomSheet<String>(
              elevation: 10,
              enableDrag: false,
              isDismissible: false,
              context: context,
              builder: (_) => const PrivateKeySheet(),
            );
            if (!mounted) return;
          }

          setState(() => _busy = true);
          final String jsonData = Encryptor.decryptFile(
            encryptedData,
            privateKey,
          );
          await _importDecryptedJson(jsonData);
      }
    } catch (_) {
      if (!mounted) return;
      context.messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          showCloseIcon: true,
          content: Text("Failed to Decrypt the Backup"),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// To update the import (override) settings radio button value when changed
  void _onRadioButtonSelected((bool, bool)? selected) {
    (bool, bool) value = selected ?? (false, false);

    UserPreferences.showOverrideChoice = value.$1;
    UserPreferences.keepNewPassword = value.$2;

    setState(() {
      _radioGroupValue = (
        UserPreferences.showOverrideChoice,
        UserPreferences.keepNewPassword,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final Color iconColor = context.colorScheme.onSurfaceVariant;
    final Color mutedColor = context.colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(
        // Overriding the default back arrow with custom pop logic
        leading: IconButton(
          onPressed: () => context.navigator.pop(_didImport),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text("Backup & Restore"),
      ),
      body: RetroBackdrop(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            if (_busy) ...[const LinearProgressIndicator(), const Gap(12)],
            const RetroSectionHeader("Passphrase Backup"),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    enabled: !_busy,
                    onTap: _onBackupTapped,
                    leading: FaIcon(
                      FontAwesomeIcons.upload,
                      size: 18,
                      color: iconColor,
                    ),
                    title: const Text("Backup Containers"),
                    subtitle: const Text(
                      "Encrypt with your Master Password or a custom passphrase",
                    ),
                  ),
                  const Divider(),
                  ExpansionListTile(
                    onTap: _busy ? null : _onRestoreTapped,
                    leading: FaIcon(
                      FontAwesomeIcons.download,
                      size: 18,
                      color: iconColor,
                    ),
                    title: "Restore Containers",
                    subtitle:
                        "Supports passphrase backups and legacy RSA .bin files",
                    children: [
                      const Divider(),
                      const Gap(4),
                      RadioGroup<(bool, bool)>(
                        groupValue: _radioGroupValue,
                        onChanged: _onRadioButtonSelected,
                        child: Column(
                          children: [
                            RadioListTile<(bool, bool)>(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              controlAffinity: ListTileControlAffinity.trailing,
                              enableFeedback: true,
                              value: (false, false),
                              title: Text(
                                "Keep existing Passwords",
                                style: context.textTheme.bodyLarge,
                              ),
                              subtitle: Text(
                                "Keep already existing passwords for duplicate containers",
                                style: context.textTheme.bodySmall?.copyWith(
                                  color: mutedColor,
                                ),
                              ),
                            ),
                            RadioListTile<(bool, bool)>(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              controlAffinity: ListTileControlAffinity.trailing,
                              enableFeedback: true,
                              value: (false, true),
                              title: Text(
                                "Keep New Password",
                                style: context.textTheme.bodyLarge,
                              ),
                              subtitle: Text(
                                "Override the existing passwords with the new passwords for duplicate containers",
                                style: context.textTheme.bodySmall?.copyWith(
                                  color: mutedColor,
                                ),
                              ),
                            ),
                            RadioListTile<(bool, bool)>(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              controlAffinity: ListTileControlAffinity.trailing,
                              enableFeedback: true,
                              value: (true, false),
                              title: Text(
                                "Always Ask",
                                style: context.textTheme.bodyLarge,
                              ),
                              subtitle: Text(
                                "Always ask whether to keep the existing or new password for each duplicate container",
                                style: context.textTheme.bodySmall?.copyWith(
                                  color: mutedColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Gap(20),
            const RetroSectionHeader("Legacy Compatibility"),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                enabled: !_busy,
                onTap: _onLegacyRsaBackupTapped,
                leading: FaIcon(
                  FontAwesomeIcons.qrcode,
                  size: 18,
                  color: iconColor,
                ),
                title: const Text("Legacy RSA Backup (Deprecated)"),
                subtitle: const Text(
                  "Encrypt with a recipient RSA public key (removed in v4.0)",
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
