import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/category.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/models/routes.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/sheets/confirm_action.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Settings Page
class Settings extends StatefulWidget {
  const Settings({super.key});

  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
  /// Whether the user imported container or not
  bool _didImport = false;

  /// Number of taps required to unlock [DeveloperSettings]
  int _tapsToGo = 7;

  /// Unlocks [DeveloperSettings] after `7` taps on version
  void _onVersionTap() {
    if (UserPreferences.isDeveloper) return;

    _tapsToGo--;
    if (_tapsToGo == 0) {
      setState(() => UserPreferences.isDeveloper = true);
      context.messenger.showSnackBar(
        const SnackBar(
          content: Text("You are now a Developer!"),
          duration: Duration(seconds: 2),
          showCloseIcon: true,
        ),
      );
    } else if (_tapsToGo < 4) {
      context.messenger.showSnackBar(
        SnackBar(
          content: Text("You are $_tapsToGo taps away from being a Developer"),
          duration: const Duration(milliseconds: 200),
          showCloseIcon: true,
        ),
      );
    }
  }

  /// Auto-assigns suggested categories to existing uncategorized containers
  /// without modifying entries that already have categories.
  Future<void> _autoCategorizeEntries() async {
    final List<my.Container> containers = await SQLite.getContainers();
    if (!mounted) return;

    final List<my.Container> uncategorized =
        containers.where((c) => c.categories.isEmpty).toList();
    if (uncategorized.isEmpty) {
      context.messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          showCloseIcon: true,
          content: Text("All entries already have categories"),
        ),
      );
      return;
    }

    final List<(my.Container, List<String>)> matches = [];
    for (final my.Container c in uncategorized) {
      final List<String> suggested = ContainerCategories.suggestList(
        name: c.name,
        url: c.url,
        linkedSites: c.linkedSites,
        allowedCategories: UserPreferences.allActiveCategories,
      );
      if (suggested.isNotEmpty) {
        matches.add((c, suggested));
      }
    }

    if (matches.isEmpty) {
      context.messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          showCloseIcon: true,
          content: Text("No automatic categories matched remaining entries"),
        ),
      );
      return;
    }

    final bool? confirmed = await showModalBottomSheet<bool>(
      elevation: 0,
      enableDrag: false,
      isDismissible: false,
      context: context,
      builder:
          (_) => ConfirmActionSheet(
            title: "Auto-Categorize ${matches.length} Entries?",
            content:
                "Found suggestions for ${matches.length} of ${uncategorized.length} uncategorized entries. Existing categories will not be changed.",
            declineText: "Cancel",
            acceptText: "Apply",
          ),
    );
    if (confirmed != true || !mounted) return;

    for (final (my.Container c, List<String> suggested) in matches) {
      await SQLite.updateContainer(
        my.Container(
          id: c.id,
          name: c.name,
          username: c.username,
          email: c.email,
          phone: c.phone,
          password: c.password,
          url: c.url,
          notes: c.notes,
          faviconUrl: c.faviconUrl,
          linkedSites: c.linkedSites,
          categories: suggested,
        ),
      );
    }

    _didImport = true;
    if (!mounted) return;
    context.messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        showCloseIcon: true,
        content: Text("Categorized ${matches.length} entries"),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color iconColor = context.colorScheme.onSurfaceVariant;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.navigator.pop(_didImport);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            // if didImport is true causes vault to refresh
            onPressed: () => context.navigator.pop(_didImport),
            icon: const Icon(Icons.arrow_back),
          ),
          title: const Text("Settings"),
        ),
        body: RetroBackdrop(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              const RetroSectionHeader("Vault & Security"),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      onTap:
                          () => context.navigator.pushNamed(
                            Routes.securitySettings,
                          ),
                      leading: FaIcon(
                        FontAwesomeIcons.shieldHalved,
                        size: 18,
                        color: iconColor,
                      ),
                      title: const Text("Security"),
                      subtitle: const Text(
                        "App lock and biometric authentication",
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 20),
                    ),
                    const Divider(),
                    ListTile(
                      onTap: () {
                        final Future result = context.navigator.pushNamed(
                          Routes.backupRestoreSettings,
                        );
                        result.then((value) {
                          if (value == true) _didImport = true;
                        });
                      },
                      leading: FaIcon(
                        FontAwesomeIcons.boxArchive,
                        size: 18,
                        color: iconColor,
                      ),
                      title: const Text("Backup & Restore"),
                      subtitle: const Text(
                        "Export or import encrypted vault backups",
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 20),
                    ),
                    const Divider(),
                    ListTile(
                      onTap: _autoCategorizeEntries,
                      leading: FaIcon(
                        FontAwesomeIcons.tags,
                        size: 18,
                        color: iconColor,
                      ),
                      title: const Text("Auto-Categorize Entries"),
                      subtitle: const Text(
                        "Assign categories to existing uncategorized passwords",
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 20),
                    ),
                  ],
                ),
              ),
              const Gap(20),
              const RetroSectionHeader("Customization"),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      onTap:
                          () => context.navigator.pushNamed(
                            Routes.appearanceSettings,
                          ),
                      leading: FaIcon(
                        FontAwesomeIcons.palette,
                        size: 18,
                        color: iconColor,
                      ),
                      title: const Text("Appearance"),
                      subtitle: const Text(
                        "Theme, accent color, texture, and layout density",
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 20),
                    ),
                    const Divider(),
                    ListTile(
                      onTap:
                          () => context.navigator.pushNamed(
                            Routes.passwordGenerationSettings,
                          ),
                      leading: FaIcon(
                        FontAwesomeIcons.dice,
                        size: 18,
                        color: iconColor,
                      ),
                      title: const Text("Password Generation"),
                      subtitle: const Text("Default length and character sets"),
                      trailing: const Icon(Icons.chevron_right, size: 20),
                    ),
                  ],
                ),
              ),
              const Gap(20),
              const RetroSectionHeader("Autofill"),
              Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  onTap:
                      () =>
                          context.navigator.pushNamed(Routes.autofillSettings),
                  leading: FaIcon(
                    FontAwesomeIcons.key,
                    size: 18,
                    color: iconColor,
                  ),
                  title: const Text("Autofill"),
                  subtitle: const Text(
                    "Android service status and excluded sites/apps",
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                ),
              ),
              if (UserPreferences.isDeveloper) ...[
                const Gap(20),
                const RetroSectionHeader("Developer"),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    onTap:
                        () => context.navigator.pushNamed(
                          Routes.developerSettings,
                        ),
                    leading: FaIcon(
                      FontAwesomeIcons.code,
                      size: 18,
                      color: iconColor,
                    ),
                    title: const Text("Developer Options"),
                    subtitle: const Text("Diagnostics and developer tools"),
                    trailing: const Icon(Icons.chevron_right, size: 20),
                  ),
                ),
              ],
              const Gap(20),
              const RetroSectionHeader("About"),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Author",
                            style: context.textTheme.bodyMedium?.copyWith(
                              color: context.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const Text("Ammar Rangwala"),
                        ],
                      ),
                    ),
                    const Divider(),
                    InkWell(
                      onTap: _onVersionTap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Version",
                              style: context.textTheme.bodyMedium?.copyWith(
                                color: context.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              "3.5.0",
                              style: context.textTheme.labelMedium?.copyWith(
                                fontFamily: MemoirTokens.monoFont,
                                color: context.colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
