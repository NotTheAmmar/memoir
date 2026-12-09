import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/controllers/password_generator.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/category.dart';
import 'package:memoir/views/sheets/widgets/linked_sites_editor.dart';
import 'package:memoir/views/sheets/widgets/password_tools.dart';
import 'package:memoir/views/sheets/widgets/sheet.dart';
import 'package:memoir/views/widgets/category_picker.dart';
import 'package:memoir/views/widgets/favicon_widget.dart';

/// ModalBottomSheet Widget for Adding a new Container aka Password
///
/// Field order: Name → Username → Password → URL → Notes
class NewContainerSheet extends StatefulWidget {
  const NewContainerSheet({super.key});

  @override
  State<NewContainerSheet> createState() => _NewContainerSheetState();
}

class _NewContainerSheetState extends State<NewContainerSheet> {
  /// Form Key for validation
  final GlobalKey<FormState> _key = GlobalKey();

  /// Controller for inputting `name`
  final TextEditingController _nameCtrl = TextEditingController();

  /// Controller for inputting `username`
  final TextEditingController _usernameCtrl = TextEditingController();

  /// Controller for inputting `email`
  final TextEditingController _emailCtrl = TextEditingController();

  /// Controller for inputting `phone`
  final TextEditingController _phoneCtrl = TextEditingController();

  /// Controller for inputting `password`
  final TextEditingController _passwordCtrl = TextEditingController();

  /// Controller for inputting `url`
  final TextEditingController _urlCtrl = TextEditingController();

  /// Controller for inputting `notes`
  final TextEditingController _notesCtrl = TextEditingController();

  /// Indicates the Password Strength
  String _passwordStatus = '';

  /// Color of the current Password Strength
  Color _passwordStatusColor = Colors.grey;

  /// Indicates if the `name` already exists for validation of the `name` field
  bool _isNameDuplicate = false;

  /// Websites/apps where this account is used for login
  List<String> _linkedSites = [];

  /// Selected or auto-suggested category
  String _category = '';

  /// Whether the user manually overrode [_category]
  bool _categoryManuallySet = false;

  @override
  void initState() {
    super.initState();

    SQLite.getDefaultContainerName().then((name) {
      if (!mounted) return;
      _nameCtrl.text = name;
    });

    _nameCtrl.addListener(_updateSuggestedCategory);
    _passwordCtrl.addListener(_passwordListener);
    _urlCtrl.addListener(_urlListener);
  }

  @override
  void dispose() {
    _nameCtrl.removeListener(_updateSuggestedCategory);
    _passwordCtrl.removeListener(_passwordListener);
    _urlCtrl.removeListener(_urlListener);

    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _urlCtrl.dispose();
    _notesCtrl.dispose();

    super.dispose();
  }

  /// Listener to update the password strength whenever the password is updated
  void _passwordListener() {
    final (status, color) = PasswordGenerator.getStatus(_passwordCtrl.text);

    setState(() {
      _passwordStatus = status;
      _passwordStatusColor = color;
    });
  }

  /// Updates the auto-suggested category unless the user manually chose one
  void _updateSuggestedCategory() {
    if (_categoryManuallySet) return;
    final String suggested = ContainerCategories.suggest(
      name: _nameCtrl.text,
      url: _urlCtrl.text,
      linkedSites: _linkedSites,
    );
    if (suggested != _category) {
      setState(() => _category = suggested);
    }
  }

  /// Listener to rebuild so the favicon preview and category suggestion update
  void _urlListener() {
    _updateSuggestedCategory();
    setState(() {});
  }

  /// Validates the `Name` form field
  String? _validateName(String? value) {
    if (value == null || value.isEmpty) return "Required";

    if (_isNameDuplicate) return "Name Already Exists";

    // All good
    return null;
  }

  /// Validates the `Password` form field
  String? _validatePassword(String? value) {
    return value == null || value.isEmpty ? "Required" : null;
  }

  /// Creates a new Password Entry and closes the ModalBottomSheet
  ///
  /// It first validates the form fields
  void _addContainer() {
    SQLite.doesNameExists(_nameCtrl.text).then((value) {
      _isNameDuplicate = value;

      if (!_key.currentState!.validate()) return;

      final String url = _urlCtrl.text.trim();
      final String faviconUrl = FaviconWidget.faviconUrlFromDomain(url);

      final Future<void> result = SQLite.addContainer(
        _nameCtrl.text,
        _passwordCtrl.text,
        username: _usernameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        url: url,
        notes: _notesCtrl.text.trim(),
        faviconUrl: faviconUrl,
        linkedSites: _linkedSites,
        category: _category,
      );

      // Popped true to refresh the Containers List
      result.then((_) {
        if (!mounted) return;
        context.navigator.pop(true);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final String previewUrl = _urlCtrl.text.trim();

    return Sheet(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Text("New Container", style: context.textTheme.titleSmall),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: "Save",
                onPressed: _addContainer,
                icon: const FaIcon(FontAwesomeIcons.check),
              ),
            ),
          ],
        ),
        const Gap(20),
        Form(
          key: _key,
          child: Column(
            children: [
              // ── Name ──────────────────────────────────────
              TextFormField(
                controller: _nameCtrl,
                validator: _validateName,
                decoration: const InputDecoration(hintText: "Container's Name"),
                maxLines: 1,
              ),
              const Gap(12),

              // ── Username ───────────────────────────────────
              TextFormField(
                controller: _usernameCtrl,
                decoration: const InputDecoration(hintText: "Username (optional)"),
                keyboardType: TextInputType.text,
                maxLines: 1,
              ),
              const Gap(12),

              // ── Email ──────────────────────────────────────
              TextFormField(
                controller: _emailCtrl,
                decoration: const InputDecoration(hintText: "Email (optional)"),
                keyboardType: TextInputType.emailAddress,
                maxLines: 1,
              ),
              const Gap(12),

              // ── Phone ──────────────────────────────────────
              TextFormField(
                controller: _phoneCtrl,
                decoration: const InputDecoration(hintText: "Phone (optional)"),
                keyboardType: TextInputType.phone,
                maxLines: 1,
              ),
              const Gap(12),

              // ── Password ───────────────────────────────────
              TextFormField(
                controller: _passwordCtrl,
                validator: _validatePassword,
                decoration: InputDecoration(
                  hintText: 'Password',
                  hintStyle: context.textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
                  suffixIcon: PasswordTools(
                    randomPasswordSetter: (value) => _passwordCtrl.text = value,
                  ),
                  counterText: _passwordStatus,
                  counterStyle: context.textTheme.bodySmall?.copyWith(
                    color: _passwordStatusColor,
                  ),
                ),
                maxLength: 256,
                maxLines: 1,
              ),
              const Gap(4),

              // ── URL ───────────────────────────────────────
              Row(
                children: [
                  FaviconWidget(
                    faviconUrl: FaviconWidget.faviconUrlFromDomain(previewUrl),
                    size: 20,
                  ),
                  const Gap(8),
                  Expanded(
                    child: TextFormField(
                      controller: _urlCtrl,
                      decoration: InputDecoration(
                        hintText: "URL / Website",
                        helperText: "e.g. reddit.com — used for web autofill & icon",
                        helperStyle: context.textTheme.bodySmall?.copyWith(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),
                      keyboardType: TextInputType.url,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
              const Gap(12),

              // ── Linked Sites / Used On ────────────────────
              LinkedSitesEditor(
                sites: _linkedSites,
                onChanged: (sites) {
                  setState(() => _linkedSites = sites);
                  _updateSuggestedCategory();
                },
              ),
              const Gap(12),

              // ── Category ──────────────────────────────────
              CategoryPicker(
                selectedCategory: _category,
                isAutoSuggested: !_categoryManuallySet,
                onChanged: (cat) => setState(() {
                  _category = cat;
                  _categoryManuallySet = true;
                }),
              ),
              const Gap(12),

              // ── Notes ─────────────────────────────────────
              TextFormField(
                controller: _notesCtrl,
                decoration: const InputDecoration(
                  hintText: "Notes (optional)",
                  alignLabelWithHint: true,
                ),
                keyboardType: TextInputType.multiline,
                maxLines: 4,
              ),
            ],
          ),
        ),
        const Gap(8),
      ],
    );
  }
}
