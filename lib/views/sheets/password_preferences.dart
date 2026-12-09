import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/sheets/widgets/sheet.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// BottomSheet for changing preferences for generating random password temporary (does not change the global settings)
class PasswordPreferencesSheet extends StatefulWidget {
  /// Whether the randomly generated password will use Letters
  final bool useLetters;

  /// Whether the randomly generated password will include Uppercase Letters
  final bool includeUppercase;

  /// Whether the randomly generated password will include Numbers
  final bool includeNumbers;

  /// Whether the randomly generated password will include Special Characters
  final bool includeSpecialChars;

  /// Length of the randomly generated password
  final double passwordLen;

  const PasswordPreferencesSheet({
    super.key,
    required this.useLetters,
    required this.includeUppercase,
    required this.includeNumbers,
    required this.includeSpecialChars,
    required this.passwordLen,
  });

  @override
  State<PasswordPreferencesSheet> createState() {
    return _PasswordPreferencesSheetState();
  }
}

class _PasswordPreferencesSheetState extends State<PasswordPreferencesSheet> {
  /// Whether the randomly generated password will use Letters
  ///
  /// Created to maintain immutability of the Widget
  late bool _useLetters;

  /// Whether the randomly generated password will include Uppercase Letters
  ///
  /// Created to maintain immutability of the Widget
  late bool _includeUppercase;

  /// Whether the randomly generated password will include Numbers
  ///
  /// Created to maintain immutability of the Widget
  late bool _includeNumbers;

  /// Whether the randomly generated password will include Special Characters
  ///
  /// Created to maintain immutability of the Widget
  late bool _includeSpecialChars;

  /// Length of the randomly generated password
  ///
  /// Created to maintain immutability of the Widget
  late double _passwordLen;

  @override
  void initState() {
    super.initState();

    _useLetters = widget.useLetters;
    _includeUppercase = widget.includeUppercase;
    _includeNumbers = widget.includeNumbers;
    _includeSpecialChars = widget.includeSpecialChars;
    _passwordLen = widget.passwordLen;
  }

  /// Updates the `useLetters` value
  void _setUseLetters(bool? value) {
    if (value == null) return;

    setState(() => _useLetters = value);
  }

  /// Updates the `includeUppercase` value
  void _setIncludeUppercase(bool? value) {
    if (value == null) return;

    setState(() => _includeUppercase = value);
  }

  /// Updates the `includeNumbers` value
  void _setIncludeNumbers(bool? value) {
    if (value == null) return;

    setState(() => _includeNumbers = value);
  }

  /// Updates the `includeSpecialChars` value
  void _setIncludeSpecialChars(bool? value) {
    if (value == null) return;

    setState(() => _includeSpecialChars = value);
  }

  /// Updates the `passLen` value
  void _setPassLen(double value) {
    setState(() => _passwordLen = value);
  }

  @override
  Widget build(BuildContext context) {
    return Sheet(
      children: [
        Row(
          children: [
            RetroSquareIconButton(
              tooltip: "Back",
              // Pops the dialog without saving changes to preferences
              onPressed: context.navigator.pop,
              icon: const FaIcon(FontAwesomeIcons.anglesLeft, size: 16),
            ),
            Expanded(
              child: Text(
                "Preferences",
                textAlign: TextAlign.center,
                style: context.textTheme.titleSmall,
              ),
            ),
            RetroSquareIconButton(
              tooltip: "Save",
              backgroundColor: context.colorScheme.primary,
              borderColor: context.colorScheme.primary,
              // Pops the dialog while saving changes to preferences
              onPressed:
                  () => context.navigator.pop((
                    _useLetters,
                    _includeUppercase,
                    _includeNumbers,
                    _includeSpecialChars,
                    _passwordLen,
                  )),
              icon: FaIcon(
                FontAwesomeIcons.solidFloppyDisk,
                size: 16,
                color: context.colorScheme.onPrimary,
              ),
            ),
          ],
        ),
        const Gap(16),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              CheckboxListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 2,
                ),
                value: _useLetters,
                onChanged: _setUseLetters,
                title: const Text("Letters"),
              ),
              const Divider(),
              CheckboxListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 2,
                ),
                value: _includeUppercase,
                onChanged: _setIncludeUppercase,
                title: const Text("Uppercase Letters"),
              ),
              const Divider(),
              CheckboxListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 2,
                ),
                value: _includeNumbers,
                onChanged: _setIncludeNumbers,
                title: const Text("Numbers"),
              ),
              const Divider(),
              CheckboxListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 2,
                ),
                value: _includeSpecialChars,
                onChanged: _setIncludeSpecialChars,
                title: const Text("Special Characters"),
              ),
            ],
          ),
        ),
        const Gap(12),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Text("Length", style: context.textTheme.bodyMedium),
                Expanded(
                  child: Slider(
                    value: _passwordLen,
                    onChanged: _setPassLen,
                    min: UserPreferences.passwordLenRange.start,
                    max: UserPreferences.passwordLenRange.end,
                    divisions:
                        UserPreferences.passwordLenRange.end.toInt() -
                        UserPreferences.passwordLenRange.start.toInt(),
                  ),
                ),
                Text(
                  "${_passwordLen.toInt()}",
                  style: context.textTheme.labelMedium?.copyWith(
                    fontFamily: MemoirTokens.monoFont,
                    color: context.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
