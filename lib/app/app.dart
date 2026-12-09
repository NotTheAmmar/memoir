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

  Route<dynamic> _onGenerateRoute(RouteSettings settings) {
    final Widget page = switch (settings.name) {
      Routes.splashScreen => const SplashScreen(),
      Routes.setup => const SetupPage(),
      Routes.passwordSetup => const PasswordSetupPage(),
      Routes.authentication => const AuthenticationPage(),
      Routes.vault => const SecureAppSwitcherPage(child: VaultPage()),
      Routes.settings => const Settings(),
      Routes.appearanceSettings => const AppearanceSettings(),
      Routes.passwordGenerationSettings => const PasswordGenerationSettings(),
      Routes.securitySettings => const SecureAppSwitcherPage(
        child: SecuritySettings(),
      ),
      Routes.backupRestoreSettings => const BackupRestoreSettings(),
      Routes.developerSettings => const DeveloperSettings(),
      Routes.autofillSettings => const AutofillSettings(),
      Routes.qrScanner => const QRScannerPage(),
      _ => const SplashScreen(),
    };

    final bool fadeOnly =
        settings.name == Routes.authentication ||
        settings.name == Routes.setup ||
        settings.name == Routes.vault;

    return PageRouteBuilder(
      settings: settings,
      transitionDuration: Duration(milliseconds: fadeOnly ? 320 : 220),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, animation, _, child) {
        final CurvedAnimation curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        final Widget faded = FadeTransition(opacity: curved, child: child);
        if (fadeOnly) return faded;

        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.04, 0),
            end: Offset.zero,
          ).animate(curved),
          child: faded,
        );
      },
    );
  }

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
          onGenerateRoute: _onGenerateRoute,
        );
      },
    );
  }
}
