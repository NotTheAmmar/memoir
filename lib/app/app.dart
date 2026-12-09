import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/models/routes.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/screens/qr_scanner.dart';
import 'package:memoir/views/screens/settings/appearance.dart';
import 'package:memoir/views/screens/settings/autofill_settings.dart';
import 'package:memoir/views/screens/settings/backup_restore.dart';
import 'package:memoir/views/screens/settings/developer.dart';
import 'package:memoir/views/screens/settings/password_generation.dart';
import 'package:memoir/views/screens/settings/security.dart';
import 'package:memoir/views/screens/vault/vault.dart';
import 'package:memoir/views/screens/authentication.dart';
import 'package:memoir/views/screens/settings/settings.dart';
import 'package:memoir/views/screens/password_setup.dart';
import 'package:memoir/views/screens/setup.dart';
import 'package:memoir/views/screens/splash_screen.dart';
import 'package:secure_app_switcher/secure_app_switcher.dart';

/// Base [MaterialApp] Class
///
/// Handles the [ThemeMode] changes
class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: UserPreferences.themeNotifier,
      builder: (_, _) {
        final MemoirAccent accent = UserPreferences.accentColor;
        return MaterialApp(
          title: 'Memoir',
          theme: lightThemeFor(accent),
          darkTheme: darkThemeFor(accent),
          themeMode: UserPreferences.themeMode,
          navigatorObservers: [secureAppSwitcherRouteObserver],
          initialRoute: Routes.splashScreen,
          routes: {
            Routes.splashScreen: (_) => const SplashScreen(),
            Routes.setup: (_) => const SetupPage(),
            Routes.passwordSetup: (_) => const PasswordSetupPage(),
            Routes.authentication: (_) => const AuthenticationPage(),
            Routes.vault: (_) {
              return const SecureAppSwitcherPage(child: VaultPage());
            },
            Routes.settings: (_) => const Settings(),
            Routes.appearanceSettings: (_) => const AppearanceSettings(),
            Routes.passwordGenerationSettings: (_) {
              return const PasswordGenerationSettings();
            },
            Routes.securitySettings: (_) {
              return const SecureAppSwitcherPage(child: SecuritySettings());
            },
            Routes.backupRestoreSettings: (_) => const BackupRestoreSettings(),
            Routes.developerSettings: (_) => const DeveloperSettings(),
            Routes.autofillSettings: (_) => const AutofillSettings(),
            Routes.qrScanner: (_) => const QRScannerPage(),
          },
        );
      },
    );
  }
}
