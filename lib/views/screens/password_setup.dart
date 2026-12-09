import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/controllers/password_generator.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/routes.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Second onboarding screen shown after Master Password creation.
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
    final (
      String strengthLabel,
      Color strengthColor,
    ) = PasswordGenerator.getStatus(_samplePassword);

    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.all(8),
          child: MemoirLogoMark(size: 36, withHero: true),
        ),
        title: const Text("Password Defaults"),
      ),
      body: RetroBackdrop(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              "Choose your default random password rules. You can change these anytime in Settings.",
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
            const Gap(14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          "SAMPLE PREVIEW",
                          style: context.textTheme.labelSmall,
                        ),
                        const Spacer(),
                        Text(
                          strengthLabel.toUpperCase(),
                          style: context.textTheme.labelSmall?.copyWith(
                            color: strengthColor,
                          ),
                        ),
                      ],
                    ),
                    const Gap(8),
                    Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            _samplePassword,
                            style: context.textTheme.bodyLarge?.copyWith(
                              fontFamily: MemoirTokens.monoFont,
                            ),
                          ),
                        ),
                        RetroSquareIconButton(
                          tooltip: "Regenerate sample",
                          onPressed: () => setState(_regenerateSample),
                          icon: const FaIcon(
                            FontAwesomeIcons.arrowsRotate,
                            size: 14,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const Gap(12),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    value: _useLetters,
                    onChanged: (v) => _toggleOption(() => _useLetters = v),
                    title: const Text("Lowercase Letters"),
                    subtitle: const Text("Include a–z characters"),
                  ),
                  const Divider(),
                  SwitchListTile(
                    value: _includeUppercase,
                    onChanged:
                        (v) => _toggleOption(() => _includeUppercase = v),
                    title: const Text("Uppercase Letters"),
                    subtitle: const Text("Include A–Z characters"),
                  ),
                  const Divider(),
                  SwitchListTile(
                    value: _includeNumbers,
                    onChanged: (v) => _toggleOption(() => _includeNumbers = v),
                    title: const Text("Numbers"),
                    subtitle: const Text("Include 0–9 digits"),
                  ),
                  const Divider(),
                  SwitchListTile(
                    value: _includeSpecialChars,
                    onChanged:
                        (v) => _toggleOption(() => _includeSpecialChars = v),
                    title: const Text("Special Characters"),
                    subtitle: const Text("Include symbols like !@#\$%"),
                  ),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "DEFAULT LENGTH",
                              style: context.textTheme.labelSmall,
                            ),
                            Text(
                              "${_passwordLen.toInt()} CHARS",
                              style: context.textTheme.labelSmall?.copyWith(
                                color: context.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: _passwordLen,
                          min: 4,
                          max: 64,
                          divisions: 60,
                          label: "${_passwordLen.toInt()}",
                          onChanged:
                              (val) => setState(() {
                                _passwordLen = val.roundToDouble();
                                _regenerateSample();
                              }),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Gap(20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saveAndContinue,
                icon: const FaIcon(FontAwesomeIcons.check, size: 15),
                label: const Text("Save & Open Vault"),
              ),
            ),
            const Gap(12),
          ],
        ),
      ),
    );
  }
}
