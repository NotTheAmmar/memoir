import 'package:flutter/services.dart';
import 'package:flutter_autofill_service/flutter_autofill_service.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/controllers/autofill_handler.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/controllers/password_generator.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/sheets/password_preferences.dart';
import 'package:memoir/views/sheets/widgets/sheet.dart';
import 'package:memoir/views/widgets/favicon_widget.dart';

/// Bottom sheet for manually selecting a credential when autofill's
/// automatic matching doesn't show the desired account.
///
/// Shows a searchable list of all containers (matching name, username, URL,
/// and linked sites). Optionally links [currentSite] to the chosen container
/// so it appears automatically in future autofill prompts.
class PickCredentialSheet extends StatefulWidget {
  /// Optional domain or package name of the requesting app/website
  final String currentSite;

  /// Whether the active autofill focus is a password / new-password input
  final bool isPasswordFieldFocused;

  /// Detected form intent (`signup`, `login`, or `unknown`)
  final AutofillFormKind formKind;

  const PickCredentialSheet({
    super.key,
    this.currentSite = '',
    this.isPasswordFieldFocused = false,
    this.formKind = AutofillFormKind.unknown,
  });

  @override
  State<PickCredentialSheet> createState() => _PickCredentialSheetState();
}

class _PickCredentialSheetState extends State<PickCredentialSheet> {
  /// All containers loaded from the vault
  List<my.Container> _allContainers = [];

  /// Currently displayed (filtered) containers
  List<my.Container> _filteredContainers = [];

  /// Search query controller
  final TextEditingController _searchCtrl = TextEditingController();

  /// Focus node for the search field
  final FocusNode _searchFocus = FocusNode();

  /// Whether the vault is still loading
  bool _loading = true;

  /// Whether the vault hasn't been initialized with a master password yet
  bool _vaultNotSetup = false;

  /// Whether to also link [widget.currentSite] to the selected container
  bool _linkToCurrentSite = false;

  /// Whether the inline password generator panel is open
  bool _showGenerator = false;

  /// Currently generated password for signup / new-password fields
  String _generatedPassword = '';

  bool _useLetters = UserPreferences.useLetters;
  bool _includeUppercase = UserPreferences.includeUppercase;
  bool _includeNumbers = UserPreferences.includeNumbers;
  bool _includeSpecialChars = UserPreferences.includeSpecialChars;
  double _passwordLen = UserPreferences.passwordLen;

  @override
  void initState() {
    super.initState();

    _searchCtrl.addListener(_onSearch);

    if (UserPreferences.aesKey.isEmpty) {
      _vaultNotSetup = true;
      _loading = false;
      return;
    }

    SQLite.getContainers().then((containers) {
      if (!mounted) return;
      setState(() {
        _allContainers = containers;
        _filteredContainers = containers;
        _loading = false;
      });
    });
  }

  @override
  void dispose() {
    _searchCtrl.removeListener(_onSearch);
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Filters containers based on the search query (including linked sites)
  void _onSearch() {
    final String query = _searchCtrl.text.toLowerCase();

    setState(() {
      if (query.isEmpty) {
        _filteredContainers = _allContainers;
      } else {
        _filteredContainers =
            _allContainers.where((c) {
              return c.name.toLowerCase().contains(query) ||
                  c.username.toLowerCase().contains(query) ||
                  c.email.toLowerCase().contains(query) ||
                  c.phone.toLowerCase().contains(query) ||
                  c.url.toLowerCase().contains(query) ||
                  c.linkedSites.any((s) => s.toLowerCase().contains(query));
            }).toList();
      }
    });
  }

  /// Optionally links the current site and returns the selected [PwDataset]
  Future<void> _selectContainer(my.Container container) async {
    if (_linkToCurrentSite && widget.currentSite.isNotEmpty) {
      await SQLite.addLinkedSite(container.id, widget.currentSite);
    }
    if (!mounted) return;
    final PwDataset dataset = AutofillHandler.containerToDataset(container);
    context.navigator.pop(dataset);
  }

  String _generateNewPassword() {
    final String generated = PasswordGenerator.randomPassword(
      letters: _useLetters,
      uppercase: _includeUppercase,
      numbers: _includeNumbers,
      specialChars: _includeSpecialChars,
      passwordLen: _passwordLen,
    );
    setState(() {
      _generatedPassword = generated;
      _showGenerator = true;
    });
    return generated;
  }

  Future<void> _openGeneratorPreferences() async {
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
    _generateNewPassword();
  }

  void _fillGeneratedPassword() {
    final String password =
        _generatedPassword.isNotEmpty
            ? _generatedPassword
            : _generateNewPassword();
    context.navigator.pop(
      PwDataset(label: 'Generated Password', username: '', password: password),
    );
  }

  Future<void> _copyGeneratedPassword() async {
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

  @override
  Widget build(BuildContext context) {
    return Sheet(
      children: [
        // ── Header ───────────────────────────────────────────
        Center(
          child: Text("Choose Credential", style: context.textTheme.titleSmall),
        ),
        const Gap(16),

        if (_vaultNotSetup) ...[
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              "Open Memoir and set up your Master Password first.",
              style: context.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ),
        ] else ...[
          // ── Search ─────────────────────────────────────────
          SearchBar(
            controller: _searchCtrl,
            focusNode: _searchFocus,
            hintText: "Search name, username, or site...",
            leading: const FaIcon(FontAwesomeIcons.magnifyingGlass),
            onTapOutside: (_) => _searchFocus.unfocus(),
            trailing: [
              if (_searchCtrl.text.isNotEmpty)
                IconButton(
                  tooltip: "Clear",
                  onPressed: () {
                    _searchCtrl.clear();
                    _searchFocus.requestFocus();
                  },
                  icon: const FaIcon(FontAwesomeIcons.xmark),
                ),
            ],
          ),

          if (widget.currentSite.isNotEmpty) ...[
            const Gap(8),
            SwitchListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              value: _linkToCurrentSite,
              onChanged: (val) => setState(() => _linkToCurrentSite = val),
              title: Text(
                "Link to ${widget.currentSite}",
                style: context.textTheme.bodyMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                "Remember this site under the chosen account",
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
          if (widget.isPasswordFieldFocused &&
              (widget.formKind != AutofillFormKind.login ||
                  _showGenerator)) ...[
            const Gap(8),

            // ── Generate Password Action / Panel ────────────────
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child:
                  !_showGenerator
                      ? SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: _generateNewPassword,
                          icon: const FaIcon(FontAwesomeIcons.dice, size: 15),
                          label: const Text("Generate & Fill Password"),
                        ),
                      )
                      : Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    "Generated Password",
                                    style: context.textTheme.labelLarge,
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: "Preferences",
                                    onPressed: _openGeneratorPreferences,
                                    icon: const FaIcon(
                                      FontAwesomeIcons.sliders,
                                      size: 14,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: "Regenerate",
                                    onPressed: _generateNewPassword,
                                    icon: const FaIcon(
                                      FontAwesomeIcons.arrowsRotate,
                                      size: 14,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: "Copy",
                                    onPressed: _copyGeneratedPassword,
                                    icon: const FaIcon(
                                      FontAwesomeIcons.solidCopy,
                                      size: 14,
                                    ),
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
                              Builder(
                                builder: (_) {
                                  final (
                                    status,
                                    color,
                                  ) = PasswordGenerator.getStatus(
                                    _generatedPassword,
                                  );
                                  return Text(
                                    status,
                                    style: context.textTheme.bodySmall
                                        ?.copyWith(color: color),
                                  );
                                },
                              ),
                              const Gap(10),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: _fillGeneratedPassword,
                                  icon: const FaIcon(
                                    FontAwesomeIcons.key,
                                    size: 14,
                                  ),
                                  label: const Text("Fill Password"),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
            ),
          ],
          const Gap(12),

          // ── Container List ─────────────────────────────────
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            )
          else if (_filteredContainers.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                "No credentials found",
                style: context.textTheme.bodyMedium?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _filteredContainers.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (_, index) {
                  final my.Container c = _filteredContainers[index];
                  final String primaryId =
                      c.username.isNotEmpty
                          ? c.username
                          : (c.email.isNotEmpty ? c.email : c.phone);
                  return ListTile(
                    leading: FaviconWidget(faviconUrl: c.faviconUrl, size: 24),
                    title: Text(c.name),
                    subtitle:
                        primaryId.isNotEmpty
                            ? Text(
                              primaryId,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                            : null,
                    onTap: () => _selectContainer(c),
                  );
                },
              ),
            ),

          if (widget.isPasswordFieldFocused &&
              widget.formKind == AutofillFormKind.login &&
              !_showGenerator) ...[
            const Gap(8),
            Center(
              child: TextButton.icon(
                onPressed: _generateNewPassword,
                icon: const FaIcon(FontAwesomeIcons.dice, size: 13),
                label: const Text("New account? Generate password"),
              ),
            ),
          ],
        ],

        const Gap(8),
      ],
    );
  }
}
