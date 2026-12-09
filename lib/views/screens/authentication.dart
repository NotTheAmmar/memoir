import 'dart:async';
import 'dart:math' as math;

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/controllers/encryptor.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/routes.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Page to have the user access the vault by entering their Master Password.
class AuthenticationPage extends StatefulWidget {
  const AuthenticationPage({super.key});

  @override
  State<AuthenticationPage> createState() => _AuthenticationPageState();
}

class _AuthenticationPageState extends State<AuthenticationPage>
    with SingleTickerProviderStateMixin {
  final FocusNode _focusNode = FocusNode();
  late final AnimationController _shakeCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  Timer? _focusTimer;

  String _masterPassword = "";
  String _error = "";
  bool _hasError = false;
  bool _visibility = false;
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    _focusTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _focusTimer?.cancel();
    _shakeCtrl.dispose();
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
      _shakeCtrl.forward(from: 0);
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
                    MemoirLogoMark(
                      size: 88,
                      withHero: true,
                      dialTurns: _masterPassword.length * 0.045,
                      errorState: _hasError,
                    ),
                    const Gap(18),
                    Text(
                      "MEMOIR",
                      style: context.textTheme.titleLarge?.copyWith(
                        letterSpacing: 3,
                      ),
                    ),
                    const Gap(28),
                    AnimatedBuilder(
                      animation: _shakeCtrl,
                      builder: (_, child) {
                        final double t = _shakeCtrl.value;
                        final double dx =
                            t == 0 || t == 1
                                ? 0.0
                                : math.sin(t * math.pi * 6) * (1 - t) * 10;
                        return Transform.translate(
                          offset: Offset(dx, 0),
                          child: child,
                        );
                      },
                      child: Card(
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
