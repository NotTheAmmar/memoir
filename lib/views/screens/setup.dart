import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/controllers/encryptor.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/routes.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Page to set master password for the vault
class SetupPage extends StatefulWidget {
  const SetupPage({super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  bool _loading = false;
  bool _obscure = true;
  String _masterPassword = "";

  bool _validateLength = false;
  bool _validateLowercase = false;
  bool _validateUppercase = false;
  bool _validateNumber = false;
  bool _validateSpecialCharacter = false;

  void _onMasterPasswordChange(String password) {
    setState(() {
      _validateLength = password.length >= 8;
      _validateLowercase = password.characters.any((letter) {
        final int code = letter.codeUnitAt(0);
        return code >= 97 && code <= 122;
      });
      _validateUppercase = password.characters.any((letter) {
        final int code = letter.codeUnitAt(0);
        return code >= 65 && code <= 90;
      });
      _validateNumber = password.characters.any((letter) {
        final int code = letter.codeUnitAt(0);
        return code >= 48 && code <= 57;
      });
      _validateSpecialCharacter = password.characters.any((letter) {
        final int code = letter.codeUnitAt(0);
        return (code >= 33 && code <= 47) ||
            (code >= 58 && code <= 64) ||
            (code >= 91 && code <= 96) ||
            (code >= 123 && code <= 126);
      });
      _masterPassword = password;
    });
  }

  void _createMasterPassword() {
    setState(() => _loading = true);

    Encryptor.initializeKeys(_masterPassword.trim()).then((_) {
      if (!mounted) return;
      context.messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          showCloseIcon: true,
          content: Text("Master Password Created"),
        ),
      );

      context.navigator.pushReplacementNamed(Routes.passwordSetup);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool canCreate =
        _validateLength &&
        _validateLowercase &&
        _validateUppercase &&
        _validateNumber &&
        _validateSpecialCharacter;

    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.all(8),
          child: MemoirLogoMark(size: 36, withHero: true),
        ),
        title: const Text("Setup Master Password"),
      ),
      body: RetroBackdrop(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              "Your Master Password unlocks the vault and derives your local encryption key. It is never stored or recoverable.",
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
            const Gap(20),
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
                      obscureText: _obscure,
                      style: const TextStyle(fontFamily: MemoirTokens.monoFont),
                      decoration: InputDecoration(
                        hintText: "Create a strong password",
                        suffixIcon: IconButton(
                          tooltip: _obscure ? "Show" : "Hide",
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: FaIcon(
                            _obscure
                                ? FontAwesomeIcons.solidEyeSlash
                                : FontAwesomeIcons.solidEye,
                            size: 16,
                          ),
                        ),
                      ),
                      onChanged: _onMasterPasswordChange,
                      maxLines: 1,
                    ),
                    const Gap(16),
                    Text("REQUIREMENTS", style: context.textTheme.labelSmall),
                    const Gap(8),
                    _RequirementRow(
                      label: "At least 8 characters",
                      met: _validateLength,
                    ),
                    _RequirementRow(
                      label: "At least 1 lowercase letter (a–z)",
                      met: _validateLowercase,
                    ),
                    _RequirementRow(
                      label: "At least 1 uppercase letter (A–Z)",
                      met: _validateUppercase,
                    ),
                    _RequirementRow(
                      label: "At least 1 number (0–9)",
                      met: _validateNumber,
                    ),
                    _RequirementRow(
                      label: "At least 1 special character (!@#...)",
                      met: _validateSpecialCharacter,
                    ),
                  ],
                ),
              ),
            ),
            const Gap(20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed:
                    canCreate && !_loading ? _createMasterPassword : null,
                icon:
                    _loading
                        ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: context.colorScheme.onPrimary,
                          ),
                        )
                        : const FaIcon(FontAwesomeIcons.key, size: 15),
                label: Text(
                  _loading ? "Deriving Keys..." : "Create Master Password",
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RequirementRow extends StatelessWidget {
  final String label;
  final bool met;

  const _RequirementRow({required this.label, required this.met});

  @override
  Widget build(BuildContext context) {
    final Color color =
        met ? MemoirTokens.mintSuccess : context.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          FaIcon(
            met ? FontAwesomeIcons.circleCheck : FontAwesomeIcons.circle,
            size: 13,
            color: color,
          ),
          const Gap(10),
          Text(
            label,
            style: context.textTheme.bodySmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
