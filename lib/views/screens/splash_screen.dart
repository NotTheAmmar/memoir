import 'package:flutter_exit_app/flutter_exit_app.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/routes.dart';
import 'package:memoir/services/local_authenticator.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/sheets/confirm_action.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// SplashScreen Page
///
/// Redirects to either [AuthenticationPage] or [SetupPage]
/// depending on whether the vault has been configured.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _introCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  late final Animation<double> _fadeAnim = CurvedAnimation(
    parent: _introCtrl,
    curve: Curves.easeOutCubic,
  );
  late final Animation<double> _scaleAnim = Tween<double>(
    begin: 0.92,
    end: 1.0,
  ).animate(_fadeAnim);

  @override
  void initState() {
    super.initState();
    _introCtrl.forward();

    Future.delayed(const Duration(seconds: 1, milliseconds: 200), () {
      if (!mounted) return;
      if (LocalAuthenticator.canAuthenticate && UserPreferences.appLock) {
        _authenticate();
      } else {
        _navigateToNextPage();
      }
    });
  }

  @override
  void dispose() {
    _introCtrl.dispose();
    super.dispose();
  }

  /// Authenticates user with device biometrics before entering the vault.
  void _authenticate() {
    LocalAuthenticator.authenticate().then((value) {
      if (!mounted) return;
      if (value) {
        _navigateToNextPage();
      } else {
        showModalBottomSheet<bool>(
          elevation: 0,
          enableDrag: false,
          isDismissible: false,
          context: context,
          builder: (_) {
            final String content =
                UserPreferences.fingerprintOnly
                    ? "Unlock with Fingerprint"
                    : "Unlock with PIN, Pattern, or Fingerprint";

            return ConfirmActionSheet(
              title: "App Locked",
              content: content,
              declineText: "Exit",
              acceptText: "Unlock",
            );
          },
        ).then((tryAgain) {
          if (tryAgain ?? false) {
            _authenticate();
          } else {
            FlutterExitApp.exitApp();
          }
        });
      }
    });
  }

  void _navigateToNextPage() {
    if (!UserPreferences.isVaultConfigured) {
      context.navigator.pushReplacementNamed(Routes.setup);
    } else {
      context.navigator.pushReplacementNamed(Routes.authentication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RetroBackdrop(
        child: Center(
          child: FadeTransition(
            opacity: _fadeAnim,
            child: ScaleTransition(
              scale: _scaleAnim,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const MemoirLogoMark(
                    size: 112,
                    withHero: true,
                    animateDial: true,
                  ),
                  const Gap(24),
                  Text(
                    "MEMOIR",
                    style: context.textTheme.titleLarge?.copyWith(
                      letterSpacing: 3,
                    ),
                  ),
                  const Gap(6),
                  Text("PERSONAL VAULT", style: context.textTheme.labelSmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
