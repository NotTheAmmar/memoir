import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/controllers/encryptor.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/routes.dart';
import 'package:memoir/services/local_authenticator.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Page to have the user access the vault by master password or biometrics
class AuthenticationPage extends StatefulWidget {
  const AuthenticationPage({super.key});

  @override
  State<AuthenticationPage> createState() => _AuthenticationPageState();
}

class _AuthenticationPageState extends State<AuthenticationPage> {
  final FocusNode _focusNode = FocusNode();

  String _masterPassword = "";
  String _error = "";
  bool _hasError = false;
  bool _visibility = false;
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _changePasswordVisibility() {
    setState(() => _visibility = !_visibility);
  }

  void _onMasterPasswordChanged(String password) {
    _masterPassword = password;
    setState(() {
      _hasError = _masterPassword.isEmpty;
      _error = "Required";
    });
  }

  Future<void> _openVault() async {
    if (_verifying) return;
    setState(() => _verifying = true);

    final bool valid = await Encryptor.verifyMasterPassword(_masterPassword);
    if (!mounted) return;

    setState(() => _verifying = false);
    if (valid) {
      setState(() => _hasError = false);
      context.navigator.pushReplacementNamed(Routes.vault);
    } else {
      setState(() {
        _hasError = true;
        _error = "Invalid Master Password";
      });
    }
  }

  Future<void> _unlockWithBiometrics() async {
    final bool ok = await LocalAuthenticator.authenticate();
    if (!mounted) return;
    if (ok) {
      context.navigator.pushReplacementNamed(Routes.vault);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RetroBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const MemoirLogoMark(size: 88, withHero: true),
                    const Gap(18),
                    Text(
                      "MEMOIR",
                      style: context.textTheme.titleLarge?.copyWith(
                        letterSpacing: 3,
                      ),
                    ),
                    const Gap(28),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "MASTER PASSWORD",
                              style: context.textTheme.labelSmall,
                            ),
                            const Gap(8),
                            TextField(
                              autofillHints: null,
                              autofocus: true,
                              focusNode: _focusNode,
                              style: const TextStyle(
                                fontFamily: MemoirTokens.monoFont,
                              ),
                              decoration: InputDecoration(
                                hintText: "Enter master password",
                                prefixIcon: const Padding(
                                  padding: EdgeInsets.all(13),
                                  child: FaIcon(
                                    FontAwesomeIcons.lock,
                                    size: 15,
                                  ),
                                ),
                                errorText: _hasError ? _error : null,
                                suffixIcon: IconButton(
                                  tooltip:
                                      _visibility
                                          ? "Hide Password"
                                          : "Show Password",
                                  onPressed: _changePasswordVisibility,
                                  icon: FaIcon(
                                    _visibility
                                        ? FontAwesomeIcons.solidEye
                                        : FontAwesomeIcons.solidEyeSlash,
                                    size: 16,
                                  ),
                                ),
                              ),
                              maxLines: 1,
                              obscureText: !_visibility,
                              obscuringCharacter: '•',
                              onChanged: _onMasterPasswordChanged,
                              onSubmitted: (_) => _openVault(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Gap(16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _verifying ? null : _openVault,
                        child: Text(
                          _verifying ? "Verifying..." : "Unlock Vault",
                        ),
                      ),
                    ),
                    if (LocalAuthenticator.canAuthenticate) ...[
                      const Gap(12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _unlockWithBiometrics,
                          icon: FaIcon(
                            FontAwesomeIcons.fingerprint,
                            size: 16,
                            color: context.colorScheme.secondary,
                          ),
                          label: const Text("Use Biometrics"),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
