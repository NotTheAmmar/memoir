import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/controllers/password_generator.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/views/sheets/widgets/linked_sites_editor.dart';
import 'package:memoir/views/sheets/widgets/password_tools.dart';
import 'package:memoir/views/sheets/widgets/sheet.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/views/widgets/category_picker.dart';
import 'package:memoir/views/widgets/favicon_widget.dart';

/// ModalBottomSheet for editing a [my.Container]
///
/// Field order: Name → Username → Password → URL → Notes
class EditContainerSheet extends StatefulWidget {
  /// [my.Container] to be edited
  final my.Container container;

  const EditContainerSheet({super.key, required this.container});

  @override
  State<EditContainerSheet> createState() => _EditContainerSheetState();
}

class _EditContainerSheetState extends State<EditContainerSheet> {
  /// Form Key for validation
  final GlobalKey<FormState> _key = GlobalKey();

  /// Controller for `Name` form field
  final TextEditingController _nameCtrl = TextEditingController();

  /// Controller for `Username` form field
  final TextEditingController _usernameCtrl = TextEditingController();

  /// Controller for `Email` form field
  final TextEditingController _emailCtrl = TextEditingController();

  /// Controller for `Phone` form field
  final TextEditingController _phoneCtrl = TextEditingController();

  /// Controller for `Password` form field
  final TextEditingController _passwordCtrl = TextEditingController();

  /// Controller for `URL` form field
  final TextEditingController _urlCtrl = TextEditingController();

  /// Controller for `Notes` form field
  final TextEditingController _notesCtrl = TextEditingController();

  /// Indicates the Password Strength
  String _passwordStatus = '';

  /// Color of the current Password Strength
  Color _passwordStatusColor = Colors.grey;

  /// Indicates if the `name` already exists for validation of the `name` field
  bool _isNameDuplicate = false;

  /// Websites/apps where this account is used for login
  late List<String> _linkedSites;

  /// Selected category label
  late String _category;

  @override
  void initState() {
    super.initState();

    _passwordCtrl.addListener(_passwordListener);
    _urlCtrl.addListener(_urlListener);

    _nameCtrl.text = widget.container.name;
    _usernameCtrl.text = widget.container.username;
    _emailCtrl.text = widget.container.email;
    _phoneCtrl.text = widget.container.phone;
    _passwordCtrl.text = widget.container.password;
    _urlCtrl.text = widget.container.url;
    _notesCtrl.text = widget.container.notes;
    _linkedSites = List.of(widget.container.linkedSites);
    _category = widget.container.category;
  }

  @override
  void dispose() {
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

  /// Listener to rebuild so the favicon preview updates when URL changes
  void _urlListener() => setState(() {});

  /// Updates the [my.Container] and closes the ModalBottomSheet
  ///
  /// It first validates the form data
  void _updateContainer() {
    final Future<bool> result = SQLite.doesNameExists(
      _nameCtrl.text,
      id: widget.container.id,
    );

    result.then((value) {
      _isNameDuplicate = value;

      if (!_key.currentState!.validate()) return;

      final String url = _urlCtrl.text.trim();
      final String faviconUrl = url.isNotEmpty
          ? FaviconWidget.faviconUrlFromDomain(url)
          : widget.container.faviconUrl;

      final Future<void> updateResult = SQLite.updateContainer(my.Container(
        id: widget.container.id,
        name: _nameCtrl.text,
        username: _usernameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        password: _passwordCtrl.text,
        url: url,
        notes: _notesCtrl.text.trim(),
        faviconUrl: faviconUrl,
        linkedSites: _linkedSites,
        category: _category,
      ));

      // Popping `true` to show SnackBar message for updating container
      updateResult.then((_) {
        if (!mounted) return;
        context.navigator.pop(true);
      });
    });
  }

  /// Validates the `Name` form Field
  String? _validateName(String? value) {
    if (value == null || value.isEmpty) return "Required";

    if (_isNameDuplicate) return "Name Already Exists";

    return null;
  }

  /// Validates the `Password` form field
  String? _validatePassword(String? value) {
    return value == null || value.isEmpty ? "Required" : null;
  }

  @override
  Widget build(BuildContext context) {
    final String previewUrl = _urlCtrl.text.trim();

    return Sheet(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            Text("Edit Container", style: context.textTheme.titleSmall),
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                tooltip: "Discard Changes",
                onPressed: () => context.navigator.pop(),
                icon: const FaIcon(FontAwesomeIcons.xmark),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: "Save Changes",
                onPressed: _updateContainer,
                icon: const FaIcon(FontAwesomeIcons.solidFloppyDisk),
              ),
            ),
          ],
        ),
        const Gap(20),
        Form(
          key: _key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Name ──────────────────────────────────────
              TextFormField(
                controller: _nameCtrl,
                validator: _validateName,
                decoration: InputDecoration(
                  hintText: "Container's Name",
                  hintStyle: context.textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
                ),
                maxLines: 1,
              ),
              const Gap(12),

              // ── Username ───────────────────────────────────
              TextFormField(
                controller: _usernameCtrl,
                decoration: InputDecoration(
                  hintText: "Username (optional)",
                  hintStyle: context.textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
                ),
                keyboardType: TextInputType.text,
                maxLines: 1,
              ),
              const Gap(12),

              // ── Email ──────────────────────────────────────
              TextFormField(
                controller: _emailCtrl,
                decoration: InputDecoration(
                  hintText: "Email (optional)",
                  hintStyle: context.textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
                ),
                keyboardType: TextInputType.emailAddress,
                maxLines: 1,
              ),
              const Gap(12),

              // ── Phone ──────────────────────────────────────
              TextFormField(
                controller: _phoneCtrl,
                decoration: InputDecoration(
                  hintText: "Phone (optional)",
                  hintStyle: context.textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
                ),
                keyboardType: TextInputType.phone,
                maxLines: 1,
              ),
              const Gap(12),

              // ── Password ───────────────────────────────────
              TextFormField(
                controller: _passwordCtrl,
                validator: _validatePassword,
                decoration: InputDecoration(
                  hintText: "Password",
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
                        hintStyle: context.textTheme.bodySmall?.copyWith(
                          color: Colors.grey,
                        ),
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
                onChanged: (sites) => setState(() => _linkedSites = sites),
              ),
              const Gap(12),

              // ── Category ──────────────────────────────────
              CategoryPicker(
                selectedCategory: _category,
                onChanged: (cat) => setState(() => _category = cat),
              ),
              const Gap(12),

              // ── Notes ─────────────────────────────────────
              TextFormField(
                controller: _notesCtrl,
                decoration: InputDecoration(
                  hintText: "Notes (optional)",
                  hintStyle: context.textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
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
