import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/controllers/autofill_handler.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/category.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/sheets/widgets/sheet.dart';
import 'package:memoir/views/widgets/category_picker.dart';
import 'package:memoir/views/widgets/favicon_widget.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Bottom sheet shown when Android's autofill detects new credentials in another app.
///
/// Displays captured username, email, phone, and password with auto-suggested
/// container name and URL. If a matching container already exists for the site
/// and identifier, lets the user update it or save as a new container.
class SaveCredentialSheet extends StatefulWidget {
  /// Pre-filled username captured by Android autofill
  final String initialUsername;

  /// Pre-filled email captured by Android autofill
  final String initialEmail;

  /// Pre-filled phone captured by Android autofill
  final String initialPhone;

  /// Pre-filled password captured by Android autofill
  final String initialPassword;

  /// Pre-filled URL from the web domain or package name
  final String initialUrl;

  const SaveCredentialSheet({
    super.key,
    this.initialUsername = '',
    this.initialEmail = '',
    this.initialPhone = '',
    this.initialPassword = '',
    this.initialUrl = '',
  });

  @override
  State<SaveCredentialSheet> createState() => _SaveCredentialSheetState();
}

class _SaveCredentialSheetState extends State<SaveCredentialSheet> {
  /// Form Key for validation
  final GlobalKey<FormState> _key = GlobalKey();

  /// Controller for `Container Name` form field
  late final TextEditingController _nameCtrl;

  /// Controller for `Username` form field
  late final TextEditingController _usernameCtrl;

  /// Controller for `Email` form field
  late final TextEditingController _emailCtrl;

  /// Controller for `Phone` form field
  late final TextEditingController _phoneCtrl;

  /// Controller for `Password` form field
  late final TextEditingController _passwordCtrl;

  /// Controller for `URL` form field
  late final TextEditingController _urlCtrl;

  /// Indicates if the `name` already exists for name field validation
  bool _isNameDuplicate = false;

  /// Whether password text is currently visible
  bool _passwordVisible = false;

  /// Whether the vault has not been set up yet (no AES key)
  late final bool _vaultNotSetup;

  /// Existing container matching the site/identifier, if found
  my.Container? _matchingExisting;

  /// Whether to update [_matchingExisting] instead of creating a new container
  bool _updateExisting = false;

  /// Selected or auto-suggested categories for a new container
  List<String> _categories = [];

  /// Whether the user manually picked [_categories]
  bool _categoryManuallySet = false;

  @override
  void initState() {
    super.initState();

    _vaultNotSetup = UserPreferences.aesKey.isEmpty;
    _urlCtrl = TextEditingController(text: widget.initialUrl);
    final String baseName =
        widget.initialUrl.isNotEmpty
            ? widget.initialUrl
                .replaceFirst(RegExp(r'^https?://'), '')
                .split('/')[0]
            : '';
    _nameCtrl = TextEditingController(text: baseName);
    _usernameCtrl = TextEditingController(text: widget.initialUsername);
    _emailCtrl = TextEditingController(text: widget.initialEmail);
    _phoneCtrl = TextEditingController(text: widget.initialPhone);
    _passwordCtrl = TextEditingController(text: widget.initialPassword);
    _categories = ContainerCategories.suggestList(
      name: baseName,
      url: widget.initialUrl,
      allowedCategories: UserPreferences.allActiveCategories,
    );

    _urlCtrl.addListener(() {
      if (!_categoryManuallySet) {
        _categories = ContainerCategories.suggestList(
          name: _nameCtrl.text,
          url: _urlCtrl.text,
          allowedCategories: UserPreferences.allActiveCategories,
        );
      }
      setState(() {});
    });

    if (!_vaultNotSetup) {
      _detectExisting(baseName);
    }
  }

  /// Checks for an existing container for this domain/identifier and ensures a
  /// non-colliding default name when creating a new container.
  Future<void> _detectExisting(String baseName) async {
    if (widget.initialUrl.isNotEmpty) {
      final matches = await SQLite.getContainersByDomain(widget.initialUrl);
      final String targetUser = widget.initialUsername.trim().toLowerCase();
      final String targetEmail = widget.initialEmail.trim().toLowerCase();
      final String targetPhone = widget.initialPhone.trim().toLowerCase();

      for (final my.Container c in matches) {
        final bool noTargets =
            targetUser.isEmpty && targetEmail.isEmpty && targetPhone.isEmpty;
        final bool userMatches =
            targetUser.isNotEmpty &&
            c.username.trim().toLowerCase() == targetUser;
        final bool emailMatches =
            targetEmail.isNotEmpty &&
            c.email.trim().toLowerCase() == targetEmail;
        final bool phoneMatches =
            targetPhone.isNotEmpty &&
            c.phone.trim().toLowerCase() == targetPhone;

        if (noTargets || userMatches || emailMatches || phoneMatches) {
          if (mounted) {
            setState(() {
              _matchingExisting = c;
              _updateExisting = true;
            });
          }
          break;
        }
      }
    }

    if (baseName.isNotEmpty && await SQLite.doesNameExists(baseName)) {
      int suffix = 2;
      while (await SQLite.doesNameExists('$baseName ($suffix)')) {
        suffix++;
      }
      if (mounted && _nameCtrl.text == baseName) {
        setState(() => _nameCtrl.text = '$baseName ($suffix)');
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  /// Validates the `Name` form field
  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) return "Required";
    if (!_updateExisting && _isNameDuplicate) return "Name Already Exists";
    return null;
  }

  /// Validates the `Password` form field
  String? _validatePassword(String? value) {
    return value == null || value.isEmpty ? "Required" : null;
  }

  /// Adds the current site/package to the autofill blocklist and dismisses
  Future<void> _neverAskForTarget() async {
    final String rawTarget =
        _urlCtrl.text.trim().isNotEmpty
            ? _urlCtrl.text.trim()
            : widget.initialUrl.trim();
    if (rawTarget.isEmpty) return;

    await AutofillHandler.blockTarget(rawTarget);
    if (mounted) context.navigator.pop(false);
  }

  /// Saves or updates the credential in the vault and closes the sheet
  Future<void> _saveCredential() async {
    final String newUsername = _usernameCtrl.text.trim();
    final String newEmail = _emailCtrl.text.trim();
    final String newPhone = _phoneCtrl.text.trim();

    if (_updateExisting && _matchingExisting != null) {
      if (_passwordCtrl.text.isEmpty) {
        _key.currentState?.validate();
        return;
      }

      final my.Container existing = _matchingExisting!;
      final String url = _urlCtrl.text.trim();

      await SQLite.updateContainer(
        my.Container(
          id: existing.id,
          name: existing.name,
          username: newUsername.isNotEmpty ? newUsername : existing.username,
          email: newEmail.isNotEmpty ? newEmail : existing.email,
          phone: newPhone.isNotEmpty ? newPhone : existing.phone,
          password: _passwordCtrl.text,
          url: existing.url.isNotEmpty ? existing.url : url,
          notes: existing.notes,
          faviconUrl:
              existing.faviconUrl.isNotEmpty
                  ? existing.faviconUrl
                  : FaviconWidget.faviconUrlFromDomain(url),
          linkedSites: existing.linkedSites,
          categories:
              existing.categories.isNotEmpty
                  ? existing.categories
                  : _categories,
        ),
      );
      if (mounted) context.navigator.pop(true);
      return;
    }

    final String trimmedName = _nameCtrl.text.trim();
    final bool exists = await SQLite.doesNameExists(trimmedName);
    _isNameDuplicate = exists;

    if (!_key.currentState!.validate()) return;

    final String url = _urlCtrl.text.trim();
    final String faviconUrl = FaviconWidget.faviconUrlFromDomain(url);

    await SQLite.addContainer(
      trimmedName,
      _passwordCtrl.text,
      username: newUsername,
      email: newEmail,
      phone: newPhone,
      url: url,
      faviconUrl: faviconUrl,
      categories: _categories,
    );
    if (mounted) context.navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final String previewUrl = _urlCtrl.text.trim();

    return Sheet(
      children: [
        // ── Header ───────────────────────────────────────────
        Row(
          children: [
            RetroSquareIconButton(
              tooltip: "Cancel",
              onPressed: () => context.navigator.pop(false),
              icon: const FaIcon(FontAwesomeIcons.xmark, size: 16),
            ),
            Expanded(
              child: Text(
                "Save Credential",
                textAlign: TextAlign.center,
                style: context.textTheme.titleSmall,
              ),
            ),
            if (!_vaultNotSetup)
              RetroSquareIconButton(
                tooltip: "Save",
                backgroundColor: context.colorScheme.primary,
                borderColor: context.colorScheme.primary,
                onPressed: _saveCredential,
                icon: FaIcon(
                  FontAwesomeIcons.check,
                  size: 16,
                  color: context.colorScheme.onPrimary,
                ),
              )
            else
              const SizedBox(width: 40),
          ],
        ),
        const Gap(16),

        if (_vaultNotSetup) ...[
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              "Open Memoir and set up your Master Password first to save credentials.",
              style: context.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ),
        ] else ...[
          if (previewUrl.isNotEmpty || widget.initialUrl.isNotEmpty) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _neverAskForTarget,
                icon: const FaIcon(FontAwesomeIcons.ban, size: 14),
                label: Text(
                  "Never ask for ${UserPreferences.normalizeAutofillTarget(previewUrl.isNotEmpty ? previewUrl : widget.initialUrl)}",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const Gap(12),
          ],
          if (_matchingExisting != null) ...[
            Card(
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                value: _updateExisting,
                onChanged: (val) => setState(() => _updateExisting = val),
                title: Text(
                  "Update \"${_matchingExisting!.name}\"",
                  style: context.textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  _updateExisting
                      ? "Replaces password on existing entry"
                      : "Save as a separate new container",
                  style: context.textTheme.bodySmall?.copyWith(
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const Gap(12),
          ],

          Form(
            key: _key,
            child: Column(
              children: [
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child:
                      !_updateExisting
                          ? Column(
                            children: [
                              TextFormField(
                                controller: _nameCtrl,
                                validator: _validateName,
                                decoration: const InputDecoration(
                                  hintText: "Container Name",
                                ),
                                maxLines: 1,
                              ),
                              const Gap(12),
                            ],
                          )
                          : const SizedBox.shrink(),
                ),

                // ── Username ──────────────────────────────────
                TextFormField(
                  controller: _usernameCtrl,
                  decoration: const InputDecoration(
                    hintText: "Username (optional)",
                  ),
                  keyboardType: TextInputType.text,
                  maxLines: 1,
                ),
                const Gap(12),

                // ── Email ─────────────────────────────────────
                TextFormField(
                  controller: _emailCtrl,
                  decoration: const InputDecoration(
                    hintText: "Email (optional)",
                  ),
                  keyboardType: TextInputType.emailAddress,
                  maxLines: 1,
                ),
                const Gap(12),

                // ── Phone ─────────────────────────────────────
                TextFormField(
                  controller: _phoneCtrl,
                  decoration: const InputDecoration(
                    hintText: "Phone (optional)",
                  ),
                  keyboardType: TextInputType.phone,
                  maxLines: 1,
                ),
                const Gap(12),

                // ── Password ──────────────────────────────────
                TextFormField(
                  controller: _passwordCtrl,
                  validator: _validatePassword,
                  decoration: InputDecoration(
                    hintText: "Password",
                    suffixIcon: IconButton(
                      tooltip:
                          _passwordVisible ? "Hide Password" : "Show Password",
                      onPressed:
                          () => setState(
                            () => _passwordVisible = !_passwordVisible,
                          ),
                      icon: FaIcon(
                        _passwordVisible
                            ? FontAwesomeIcons.solidEye
                            : FontAwesomeIcons.solidEyeSlash,
                        size: 16,
                      ),
                    ),
                  ),
                  obscureText: !_passwordVisible,
                  maxLines: 1,
                ),
                const Gap(12),

                // ── URL ───────────────────────────────────────
                Row(
                  children: [
                    FaviconWidget(
                      faviconUrl: FaviconWidget.faviconUrlFromDomain(
                        previewUrl,
                      ),
                      size: 20,
                    ),
                    const Gap(8),
                    Expanded(
                      child: TextFormField(
                        controller: _urlCtrl,
                        decoration: const InputDecoration(
                          hintText: "URL / Website",
                        ),
                        keyboardType: TextInputType.url,
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
                if (!_updateExisting) ...[
                  const Gap(12),
                  CategoryPicker(
                    selectedCategories: _categories,
                    isAutoSuggested: !_categoryManuallySet,
                    onChanged:
                        (cats) => setState(() {
                          _categories = cats;
                          _categoryManuallySet = true;
                        }),
                  ),
                ],
              ],
            ),
          ),
        ],
        const Gap(8),
      ],
    );
  }
}
