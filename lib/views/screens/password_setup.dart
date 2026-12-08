import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:memoir/controllers/password_generator.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/assets.dart';
import 'package:memoir/models/routes.dart';
import 'package:memoir/services/user_preferences.dart';

/// Second onboarding screen shown after Master Password creation.
///
/// Lets the user lock in their default random password generation settings
/// (character types and default length) with a live sample preview before
/// entering the vault for the first time.
class PasswordSetupPage extends StatefulWidget {
  const PasswordSetupPage({super.key});

  @override
  State<PasswordSetupPage> createState() => _PasswordSetupPageState();
}

class _PasswordSetupPageState extends State<PasswordSetupPage> {
  bool _useLetters = true;
  bool _includeUppercase = true;
  bool _includeNumbers = true;
  bool _includeSpecialChars = true;
  double _passwordLen = 16;
  String _samplePassword = '';

  @override
  void initState() {
    super.initState();
    _regenerateSample();
  }

  /// Ensures at least one character type stays enabled before updating state
  void _toggleOption(VoidCallback update) {
    setState(() {
      update();
      if (!_useLetters &&
          !_includeUppercase &&
          !_includeNumbers &&
          !_includeSpecialChars) {
        _useLetters = true;
      }
      _regenerateSample();
    });
  }

  void _regenerateSample() {
    _samplePassword = PasswordGenerator.randomPassword(
      letters: _useLetters,
      uppercase: _includeUppercase,
      numbers: _includeNumbers,
      specialChars: _includeSpecialChars,
      passwordLen: _passwordLen,
    );
  }

  void _saveAndContinue() {
    UserPreferences.useLetters = _useLetters;
    UserPreferences.includeUppercase = _includeUppercase;
    UserPreferences.includeNumbers = _includeNumbers;
    UserPreferences.includeSpecialChars = _includeSpecialChars;
    UserPreferences.passwordLen = _passwordLen;

    context.navigator.pushReplacementNamed(Routes.vault);
  }

  @override
  Widget build(BuildContext context) {
    final (String strengthLabel, Color strengthColor) =
        PasswordGenerator.getStatus(_samplePassword);

    return Scaffold(
      appBar: AppBar(
        leading: const Hero(
          tag: 'Logo',
          child: CircleAvatar(backgroundImage: AssetImage(Assets.logo)),
        ),
        title: const Text("Password Defaults"),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            "Choose your default random password settings. You can change these anytime in Settings.",
            style: context.textTheme.bodyMedium?.copyWith(color: Colors.grey),
          ),
          const Gap(12),

          // ── Live Sample Preview ────────────────────────────────
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        "Sample Preview",
                        style: context.textTheme.labelMedium,
                      ),
                      const Spacer(),
                      Text(
                        strengthLabel,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: strengthColor,
                        ),
                      ),
                    ],
                  ),
                  const Gap(6),
                  Row(
                    children: [
                      Expanded(
                        child: SelectableText(
                          _samplePassword,
                          style: context.textTheme.bodyLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: "Regenerate sample",
                        onPressed: () => setState(_regenerateSample),
                        icon: const FaIcon(FontAwesomeIcons.arrowsRotate, size: 16),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const Gap(8),

          SwitchListTile(
            value: _useLetters,
            onChanged: (v) => _toggleOption(() => _useLetters = v),
            title: const Text("Lowercase Letters"),
            subtitle: const Text("Include a–z characters"),
          ),
          SwitchListTile(
            value: _includeUppercase,
            onChanged: (v) => _toggleOption(() => _includeUppercase = v),
            title: const Text("Uppercase Letters"),
            subtitle: const Text("Include A–Z characters"),
          ),
          SwitchListTile(
            value: _includeNumbers,
            onChanged: (v) => _toggleOption(() => _includeNumbers = v),
            title: const Text("Numbers"),
            subtitle: const Text("Include 0–9 digits"),
          ),
          SwitchListTile(
            value: _includeSpecialChars,
            onChanged: (v) => _toggleOption(() => _includeSpecialChars = v),
            title: const Text("Special Characters"),
            subtitle: const Text("Include symbols like !@#\$%"),
          ),
          const Gap(8),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Default Length: ${_passwordLen.toInt()}",
                  style: context.textTheme.bodyLarge,
                ),
                Slider(
                  value: _passwordLen,
                  min: 4,
                  max: 64,
                  divisions: 60,
                  label: "${_passwordLen.toInt()}",
                  onChanged: (val) => setState(() {
                    _passwordLen = val.roundToDouble();
                    _regenerateSample();
                  }),
                ),
              ],
            ),
          ),
          const Gap(16),

          Center(
            child: FilledButton.icon(
              onPressed: _saveAndContinue,
              icon: const FaIcon(FontAwesomeIcons.check),
              label: const Text("Save & Open Vault"),
            ),
          ),
          const Gap(12),
        ],
      ),
    );
  }
}
