import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/controllers/password_generator.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/category.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/sheets/widgets/linked_sites_editor.dart';
import 'package:memoir/views/sheets/widgets/password_tools.dart';
import 'package:memoir/views/widgets/category_picker.dart';
import 'package:memoir/views/widgets/favicon_widget.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Full-screen page for creating a new [Container] entry.
class NewContainerSheet extends StatefulWidget {
  const NewContainerSheet({super.key});

  @override
  State<NewContainerSheet> createState() => _NewContainerSheetState();
}

class _NewContainerSheetState extends State<NewContainerSheet> {
  final GlobalKey<FormState> _key = GlobalKey();

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _usernameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _urlCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  String _passwordStatus = '';
  Color _passwordStatusColor = Colors.grey;
  bool _isNameDuplicate = false;
  List<String> _linkedSites = [];
  List<String> _categories = [];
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

  void _passwordListener() {
    final (status, color) = PasswordGenerator.getStatus(_passwordCtrl.text);
    setState(() {
      _passwordStatus = status;
      _passwordStatusColor = color;
    });
  }

  void _updateSuggestedCategory() {
    if (_categoryManuallySet) return;
    final List<String> suggested = ContainerCategories.suggestList(
      name: _nameCtrl.text,
      url: _urlCtrl.text,
      linkedSites: _linkedSites,
      allowedCategories: UserPreferences.allActiveCategories,
    );
    if (suggested.join('|') != _categories.join('|')) {
      setState(() => _categories = suggested);
    }
  }

  void _urlListener() {
    _updateSuggestedCategory();
    setState(() {});
  }

  String? _validateName(String? value) {
    if (value == null || value.isEmpty) return "Required";
    if (_isNameDuplicate) return "Name Already Exists";
    return null;
  }

  String? _validatePassword(String? value) {
    return value == null || value.isEmpty ? "Required" : null;
  }

  void _addContainer() {
    SQLite.doesNameExists(_nameCtrl.text).then((value) {
      _isNameDuplicate = value;

      if (!_key.currentState!.validate()) return;

      final String url = _urlCtrl.text.trim();
      final String faviconUrl = FaviconWidget.faviconUrlFromDomain(url);

      SQLite.addContainer(
        _nameCtrl.text,
        _passwordCtrl.text,
        username: _usernameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        url: url,
        notes: _notesCtrl.text.trim(),
        faviconUrl: faviconUrl,
        linkedSites: _linkedSites,
        categories: _categories,
      ).then((_) {
        if (!mounted) return;
        context.navigator.pop(true);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final String previewUrl = _urlCtrl.text.trim();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: "Close",
          onPressed: () => context.navigator.pop(false),
          icon: const FaIcon(FontAwesomeIcons.xmark, size: 18),
        ),
        title: const Text("New Entry"),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _addContainer,
              style: const ButtonStyle(
                padding: WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
              ),
              child: const Text("Save"),
            ),
          ),
        ],
      ),
      body: RetroBackdrop(
        child: Form(
          key: _key,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Identity Card ─────────────────────────────────
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("IDENTITY", style: context.textTheme.labelSmall),
                        const Gap(12),
                        TextFormField(
                          controller: _nameCtrl,
                          validator: _validateName,
                          decoration: const InputDecoration(
                            hintText: "Container's Name",
                          ),
                          maxLines: 1,
                        ),
                        const Gap(12),
                        TextFormField(
                          controller: _usernameCtrl,
                          decoration: const InputDecoration(
                            hintText: "Username (optional)",
                          ),
                          keyboardType: TextInputType.text,
                          maxLines: 1,
                        ),
                        const Gap(12),
                        TextFormField(
                          controller: _emailCtrl,
                          decoration: const InputDecoration(
                            hintText: "Email (optional)",
                          ),
                          keyboardType: TextInputType.emailAddress,
                          maxLines: 1,
                        ),
                        const Gap(12),
                        TextFormField(
                          controller: _phoneCtrl,
                          decoration: const InputDecoration(
                            hintText: "Phone (optional)",
                          ),
                          keyboardType: TextInputType.phone,
                          maxLines: 1,
                        ),
                      ],
                    ),
                  ),
                ),
                const Gap(12),

                // ── Password Card ─────────────────────────────────
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              "PASSWORD",
                              style: context.textTheme.labelSmall,
                            ),
                            const Spacer(),
                            if (_passwordStatus.isNotEmpty)
                              Text(
                                _passwordStatus.toUpperCase(),
                                style: context.textTheme.labelSmall?.copyWith(
                                  color: _passwordStatusColor,
                                ),
                              ),
                          ],
                        ),
                        const Gap(10),
                        TextFormField(
                          controller: _passwordCtrl,
                          validator: _validatePassword,
                          style: const TextStyle(
                            fontFamily: MemoirTokens.monoFont,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Password',
                            suffixIcon: PasswordTools(
                              randomPasswordSetter:
                                  (value) => _passwordCtrl.text = value,
                            ),
                          ),
                          maxLength: 256,
                          maxLines: 1,
                        ),
                      ],
                    ),
                  ),
                ),
                const Gap(12),

                // ── Category Card ─────────────────────────────────
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: CategoryPicker(
                      selectedCategories: _categories,
                      isAutoSuggested: !_categoryManuallySet,
                      onChanged:
                          (cats) => setState(() {
                            _categories = cats;
                            _categoryManuallySet = true;
                          }),
                    ),
                  ),
                ),
                const Gap(12),

                // ── Apps & Sites Card ─────────────────────────────
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "APPS & SITES",
                          style: context.textTheme.labelSmall,
                        ),
                        const Gap(12),
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color:
                                    context.colorScheme.surfaceContainerLowest,
                                borderRadius: BorderRadius.circular(
                                  MemoirTokens.controlRadius,
                                ),
                                border: Border.all(
                                  color: context.colorScheme.outlineVariant,
                                  width: 1,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: FaviconWidget(
                                faviconUrl: FaviconWidget.faviconUrlFromDomain(
                                  previewUrl,
                                ),
                                size: 20,
                              ),
                            ),
                            const Gap(10),
                            Expanded(
                              child: TextFormField(
                                controller: _urlCtrl,
                                decoration: InputDecoration(
                                  hintText: "URL / Website",
                                  helperText:
                                      "e.g. reddit.com — used for web autofill & icon",
                                  helperStyle: context.textTheme.bodySmall
                                      ?.copyWith(
                                        color:
                                            context
                                                .colorScheme
                                                .onSurfaceVariant,
                                        fontSize: 11,
                                      ),
                                ),
                                keyboardType: TextInputType.url,
                                maxLines: 1,
                              ),
                            ),
                          ],
                        ),
                        const Gap(14),
                        LinkedSitesEditor(
                          sites: _linkedSites,
                          onChanged: (sites) {
                            setState(() => _linkedSites = sites);
                            _updateSuggestedCategory();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const Gap(12),

                // ── Notes Card ────────────────────────────────────
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("NOTES", style: context.textTheme.labelSmall),
                        const Gap(10),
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
                ),
                const Gap(24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
