import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:memoir/models/routes.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/extensions.dart';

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
      context.messenger.showSnackBar(const SnackBar(
        content: Text("You are now a Developer!"),
        duration: Duration(seconds: 2),
        showCloseIcon: true,
      ));
    } else if (_tapsToGo < 4) {
      context.messenger.showSnackBar(SnackBar(
        content: Text("You are $_tapsToGo taps away from being a Developer"),
        duration: const Duration(milliseconds: 200),
        showCloseIcon: true,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          // if didImport is true causes vault to refresh
          onPressed: () => context.navigator.pop(_didImport),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text("Settings"),
      ),
      body: ListView(
        children: [
          ListTile(
            onTap: () => context.navigator.pushNamed(Routes.appearanceSettings),
            leading: const FaIcon(FontAwesomeIcons.palette),
            title: const Text("Appearance"),
            subtitle: const Text("Theme mode and visual preferences"),
          ),
          ListTile(
            onTap: () => context.navigator.pushNamed(
              Routes.passwordGenerationSettings,
            ),
            leading: const FaIcon(FontAwesomeIcons.dice),
            title: const Text("Password Generation"),
            subtitle: const Text("Default length and character sets"),
          ),
          ListTile(
            onTap: () => context.navigator.pushNamed(Routes.securitySettings),
            leading: const FaIcon(FontAwesomeIcons.shield),
            title: const Text("Security"),
            subtitle: const Text("App lock and biometric authentication"),
          ),
          ListTile(
            onTap: () {
              final Future result = context.navigator.pushNamed(
                Routes.backupRestoreSettings,
              );

              result.then((value) => _didImport = value ?? false);
            },
            leading: const FaIcon(FontAwesomeIcons.boxArchive),
            title: const Text("Backup & Restore"),
            subtitle: const Text("Export or import encrypted vault backups"),
          ),
          if (UserPreferences.isDeveloper)
            ListTile(
              onTap: () => context.navigator.pushNamed(
                Routes.developerSettings,
              ),
              leading: const FaIcon(FontAwesomeIcons.code),
              title: const Text("Developer Options"),
              subtitle: const Text("Diagnostics and developer tools"),
            ),
          ListTile(
            onTap: () => context.navigator.pushNamed(Routes.autofillSettings),
            leading: const FaIcon(FontAwesomeIcons.key),
            title: const Text("Autofill"),
            subtitle: const Text("Configure Android autofill service"),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Author",
                  style: context.textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
                Text(
                  'Ammar Rangwala',
                  style: context.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _onVersionTap,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Version",
                    style: context.textTheme.bodyMedium?.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const Text("3.0.0"),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
