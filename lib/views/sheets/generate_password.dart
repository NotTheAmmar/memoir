import 'package:flutter/services.dart';
import 'package:flutter_autofill_service/flutter_autofill_service.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/controllers/password_generator.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/sheets/password_preferences.dart';
import 'package:memoir/views/sheets/widgets/sheet.dart';

/// Reusable password generator card with strength badge, preferences, regenerate,
/// clipboard copy, and single-step autofill callback.
class GeneratedPasswordCard extends StatefulWidget {
  /// Invoked with a password-only [PwDataset] when the user taps Fill Password.
  final ValueChanged<PwDataset> onFill;

  const GeneratedPasswordCard({super.key, required this.onFill});

  @override
  State<GeneratedPasswordCard> createState() => _GeneratedPasswordCardState();
}

class _GeneratedPasswordCardState extends State<GeneratedPasswordCard> {
  String _generatedPassword = '';
  bool _useLetters = UserPreferences.useLetters;
  bool _includeUppercase = UserPreferences.includeUppercase;
  bool _includeNumbers = UserPreferences.includeNumbers;
  bool _includeSpecialChars = UserPreferences.includeSpecialChars;
  double _passwordLen = UserPreferences.passwordLen;

  @override
  void initState() {
    super.initState();
    _generatedPassword = _generate();
  }

  /// Generates a random password using the current character-set settings.
  String _generate() {
    return PasswordGenerator.randomPassword(
      letters: _useLetters,
      uppercase: _includeUppercase,
      numbers: _includeNumbers,
      specialChars: _includeSpecialChars,
      passwordLen: _passwordLen,
    );
  }

  /// Replaces [_generatedPassword] with a fresh random password.
  void _regenerate() {
    setState(() => _generatedPassword = _generate());
  }

  /// Opens temporary generator overrides and immediately refreshes the password.
  Future<void> _openPreferences() async {
    final result = await showModalBottomSheet<(bool, bool, bool, bool, double)>(
      elevation: 10,
      enableDrag: false,
      isDismissible: false,
      context: context,
      builder:
          (_) => PasswordPreferencesSheet(
            useLetters: _useLetters,
            includeUppercase: _includeUppercase,
            includeNumbers: _includeNumbers,
            includeSpecialChars: _includeSpecialChars,
            passwordLen: _passwordLen,
          ),
    );
    if (result == null || !mounted) return;
    _useLetters = result.$1;
    _includeUppercase = result.$2;
    _includeNumbers = result.$3;
    _includeSpecialChars = result.$4;
    _passwordLen = result.$5;
    _regenerate();
  }

  /// Copies the generated password to the system clipboard.
  Future<void> _copy() async {
    if (_generatedPassword.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _generatedPassword));
    if (!mounted) return;
    context.messenger.showSnackBar(
      const SnackBar(
        duration: Duration(seconds: 2),
        showCloseIcon: true,
        content: Text("Generated password copied"),
      ),
    );
  }

  /// Submits a password-only [PwDataset] so Android keeps existing identifier inputs.
  void _submit() {
    widget.onFill(
      PwDataset(
        label: 'Generated Password',
        username: '',
        password: _generatedPassword,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (String status, Color color) = PasswordGenerator.getStatus(
      _generatedPassword,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text("Generated Password", style: context.textTheme.labelLarge),
                const Spacer(),
                IconButton(
                  tooltip: "Preferences",
                  onPressed: _openPreferences,
                  icon: const FaIcon(FontAwesomeIcons.sliders, size: 14),
                ),
                IconButton(
                  tooltip: "Regenerate",
                  onPressed: _regenerate,
                  icon: const FaIcon(FontAwesomeIcons.arrowsRotate, size: 14),
                ),
                IconButton(
                  tooltip: "Copy",
                  onPressed: _copy,
                  icon: const FaIcon(FontAwesomeIcons.solidCopy, size: 14),
                ),
              ],
            ),
            SelectableText(
              _generatedPassword,
              style: context.textTheme.bodyLarge?.copyWith(
                fontFamily: MemoirTokens.monoFont,
              ),
            ),
            const Gap(4),
            Text(
              status,
              style: context.textTheme.bodySmall?.copyWith(color: color),
            ),
            const Gap(10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _submit,
                icon: const FaIcon(FontAwesomeIcons.key, size: 14),
                label: const Text("Fill Password"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact modal sheet opened directly when the user selects "Generate password"
/// from Android's autofill dropdown on a password field.
class GeneratePasswordSheet extends StatelessWidget {
  /// Optional domain or package name of the requesting site/app.
  final String currentSite;

  const GeneratePasswordSheet({super.key, this.currentSite = ''});

  @override
  Widget build(BuildContext context) {
    return Sheet(
      children: [
        Center(
          child: Text("Generate Password", style: context.textTheme.titleSmall),
        ),
        if (currentSite.isNotEmpty) ...[
          const Gap(4),
          Center(
            child: Text(
              "for $currentSite",
              style: context.textTheme.bodySmall?.copyWith(
                fontFamily: MemoirTokens.monoFont,
                color: context.colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
        const Gap(14),
        GeneratedPasswordCard(
          onFill: (dataset) => context.navigator.pop(dataset),
        ),
        const Gap(8),
      ],
    );
  }
}
