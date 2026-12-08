import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/services/installed_apps_cache.dart';
import 'package:memoir/views/sheets/app_picker.dart';
import 'package:memoir/views/widgets/app_icon_widget.dart';
import 'package:memoir/views/widgets/favicon_widget.dart';

/// Editor for a container's linked Android apps and additional website domains.
///
/// - **Apps:** picked strictly from [AppPickerSheet] (no manual package typing)
///   and shown as pills with each app's launcher icon and name.
/// - **Additional Websites:** optional domain entries for multi-domain services
///   or OAuth/SSO logins, shown as pills with favicons.
class LinkedSitesEditor extends StatefulWidget {
  /// Combined list of linked domains and Android package names
  final List<String> sites;

  /// Called whenever an app or website is added or removed
  final ValueChanged<List<String>> onChanged;

  const LinkedSitesEditor({
    super.key,
    required this.sites,
    required this.onChanged,
  });

  @override
  State<LinkedSitesEditor> createState() => _LinkedSitesEditorState();
}

class _LinkedSitesEditorState extends State<LinkedSitesEditor> {
  final TextEditingController _siteCtrl = TextEditingController();

  @override
  void dispose() {
    _siteCtrl.dispose();
    super.dispose();
  }

  /// Normalizes and appends a website domain to [widget.sites].
  void _addWebsite(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return;

    final String normalized = SQLite.normalizeHost(trimmed);
    final String entry = normalized.isNotEmpty ? normalized : trimmed;
    _appendIfUnique(entry);
    _siteCtrl.clear();
  }

  /// Appends a selected Android package name (preserving exact case).
  void _addApp(String packageName) {
    final String trimmed = packageName.trim();
    if (trimmed.isEmpty) return;
    _appendIfUnique(trimmed);
  }

  void _appendIfUnique(String entry) {
    final bool duplicate = widget.sites.any(
      (existing) => SQLite.domainMatches(existing, entry),
    );
    if (!duplicate) {
      widget.onChanged([...widget.sites, entry]);
    }
  }

  void _removeEntry(String value) {
    final List<String> updated = widget.sites.where((s) => s != value).toList();
    widget.onChanged(updated);
  }

  Future<void> _pickApp() async {
    final String? packageName = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const AppPickerSheet(),
    );
    if (!mounted || packageName == null) return;
    _addApp(packageName);
  }

  @override
  Widget build(BuildContext context) {
    final List<String> linkedApps = [];
    final List<String> linkedWebsites = [];
    for (final String entry in widget.sites) {
      if (InstalledAppsCache.looksLikePackageName(entry)) {
        linkedApps.add(entry);
      } else {
        linkedWebsites.add(entry);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Linked Android Apps (picker only) ──────────────────────
        Row(
          children: [
            Text("Linked Apps", style: context.textTheme.bodyMedium),
            const Spacer(),
            OutlinedButton.icon(
              onPressed: _pickApp,
              icon: const FaIcon(FontAwesomeIcons.android, size: 15),
              label: const Text("Add App"),
            ),
          ],
        ),
        if (linkedApps.isNotEmpty) ...[
          const Gap(6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final String pkg in linkedApps)
                InputChip(
                  avatar: AppIconWidget(packageName: pkg, size: 18),
                  label: AppPillLabel(packageName: pkg),
                  tooltip: pkg,
                  onDeleted: () => _removeEntry(pkg),
                ),
            ],
          ),
        ],
        const Gap(12),

        // ── Additional Websites / Domains ──────────────────────────
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _siteCtrl,
                decoration: InputDecoration(
                  hintText: "Additional website (e.g. x.com)",
                  helperText:
                      "Optional extra domains where this login works",
                  helperStyle: context.textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                    fontSize: 11,
                  ),
                ),
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                onSubmitted: _addWebsite,
                maxLines: 1,
              ),
            ),
            IconButton(
              tooltip: "Add linked site",
              onPressed: () => _addWebsite(_siteCtrl.text),
              icon: const FaIcon(FontAwesomeIcons.plus, size: 16),
            ),
          ],
        ),
        if (linkedWebsites.isNotEmpty) ...[
          const Gap(8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final String domain in linkedWebsites)
                InputChip(
                  avatar: FaviconWidget(
                    faviconUrl: FaviconWidget.faviconUrlFromDomain(domain),
                    size: 16,
                  ),
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220),
                    child: Text(
                      domain,
                      style: context.textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  onDeleted: () => _removeEntry(domain),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
