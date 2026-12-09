import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/screens/settings/widgets/expansion_list_tile.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Password Generation Settings
class PasswordGenerationSettings extends StatefulWidget {
  const PasswordGenerationSettings({super.key});

  @override
  State<PasswordGenerationSettings> createState() {
    return _PasswordGenerationSettingsState();
  }
}

class _PasswordGenerationSettingsState
    extends State<PasswordGenerationSettings> {
  /// Updates [UserPreferences.useLetters]
  void _updateUseLetters(bool value) {
    setState(() => UserPreferences.useLetters = value);
  }

  /// Updates [UserPreferences.includeUppercase]
  void _updateIncludeUppercase(bool value) {
    setState(() => UserPreferences.includeUppercase = value);
  }

  /// Updates [UserPreferences.includeNumbers]
  void _updateIncludeNumbers(bool value) {
    setState(() => UserPreferences.includeNumbers = value);
  }

  /// Updates [UserPreferences.includeSpecialChars]
  void _updateIncludeSpecialChars(bool value) {
    setState(() => UserPreferences.includeSpecialChars = value);
  }

  /// Updates [UserPreferences.passwordLenRange]
  void _updatePasswordLenRange(RangeValues values) {
    if (values.start > UserPreferences.passwordLen ||
        values.end < UserPreferences.passwordLen) {
      return;
    }

    setState(() => UserPreferences.passwordLenRange = values);
  }

  /// Updates [UserPreferences.passwordLen]
  void _updatePasswordLen(double value) {
    setState(() => UserPreferences.passwordLen = value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Password Generation")),
      body: RetroBackdrop(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            const RetroSectionHeader("Character Sets"),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  SwitchListTile(
                    value: UserPreferences.useLetters,
                    onChanged: _updateUseLetters,
                    title: const Text("Use Letters"),
                    subtitle: const Text("Include lowercase letters (a–z)"),
                  ),
                  const Divider(),
                  SwitchListTile(
                    value: UserPreferences.includeUppercase,
                    onChanged: _updateIncludeUppercase,
                    title: const Text("Include Uppercase Letters"),
                    subtitle: const Text("Include uppercase letters (A–Z)"),
                  ),
                  const Divider(),
                  SwitchListTile(
                    value: UserPreferences.includeNumbers,
                    onChanged: _updateIncludeNumbers,
                    title: const Text("Include Numbers"),
                    subtitle: const Text("Include numeric digits (0–9)"),
                  ),
                  const Divider(),
                  SwitchListTile(
                    value: UserPreferences.includeSpecialChars,
                    onChanged: _updateIncludeSpecialChars,
                    title: const Text("Include Special Characters"),
                    subtitle: const Text("Include symbols (!@#\$%^&*)"),
                  ),
                ],
              ),
            ),
            const Gap(20),
            const RetroSectionHeader("Length Constraints"),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ExpansionListTile(
                    title: "Length Range",
                    subtitle:
                        "${UserPreferences.passwordLenRange.start.toInt()} – ${UserPreferences.passwordLenRange.end.toInt()} characters",
                    children: [
                      Row(
                        children: [
                          Text(
                            "${UserPreferences.passwordLenRange.start.toInt()}",
                            style: context.textTheme.labelMedium?.copyWith(
                              fontFamily: MemoirTokens.monoFont,
                            ),
                          ),
                          Expanded(
                            child: RangeSlider(
                              values: UserPreferences.passwordLenRange,
                              onChanged: _updatePasswordLenRange,
                              min: 1,
                              max: 256,
                              divisions: 255,
                            ),
                          ),
                          Text(
                            "${UserPreferences.passwordLenRange.end.toInt()}",
                            style: context.textTheme.labelMedium?.copyWith(
                              fontFamily: MemoirTokens.monoFont,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Divider(),
                  ExpansionListTile(
                    title: "Default Length",
                    subtitle:
                        "${UserPreferences.passwordLen.toInt()} characters",
                    children: [
                      Row(
                        children: [
                          Text(
                            "${UserPreferences.passwordLen.toInt()}",
                            style: context.textTheme.labelMedium?.copyWith(
                              fontFamily: MemoirTokens.monoFont,
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              value: UserPreferences.passwordLen,
                              onChanged: _updatePasswordLen,
                              min: UserPreferences.passwordLenRange.start,
                              max: UserPreferences.passwordLenRange.end,
                              divisions:
                                  UserPreferences.passwordLenRange.end.toInt() -
                                  UserPreferences.passwordLenRange.start
                                      .toInt(),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
