import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/extensions.dart';
import 'package:memoir/services/installed_apps_cache.dart';
import 'package:memoir/views/sheets/confirm_action.dart';
import 'package:memoir/views/sheets/edit_container.dart';
import 'package:memoir/views/sheets/widgets/sheet.dart';
import 'package:memoir/views/widgets/app_icon_widget.dart';
import 'package:memoir/views/widgets/favicon_widget.dart';

/// Displays [my.Container] credential information in a read-only ModalBottomSheet
///
/// Sectioned layout: favicon header, username row, password row,
/// expandable used-on linked sites, expandable notes, and action bar.
///
/// Each sensitive field has independent visibility control
class ContainerSheet extends StatefulWidget {
  /// Whose information to display
  final my.Container container;

  const ContainerSheet({super.key, required this.container});

  @override
  State<ContainerSheet> createState() => _ContainerSheetState();
}

class _ContainerSheetState extends State<ContainerSheet> {
  /// Whether the username field is visible
  bool _usernameVisible = false;

  /// Whether the email field is visible
  bool _emailVisible = false;

  /// Whether the phone field is visible
  bool _phoneVisible = false;

  /// Whether the password field is visible
  bool _passwordVisible = false;

  /// Whether the notes section is expanded
  bool _notesExpanded = false;

  /// Whether the linked sites section is expanded
  bool _linkedSitesExpanded = false;

  /// Pushes [EditContainerSheet] on a ModalBottomSheet
  ///
  /// Takes context due to PopupMenuBuilder
  void _showEditContainerSheet(BuildContext context) {
    // bool refers to whether the Container was updated
    showModalBottomSheet<bool>(
      elevation: 10,
      isDismissible: false,
      isScrollControlled: true,
      showDragHandle: false,
      context: context,
      builder: (_) => EditContainerSheet(container: widget.container),
    ).then((result) {
      if (!context.mounted) return;
      if (result ?? false) {
        // Popping true to show SnackBar message indicating container was updated
        context.navigator.pop(true);
      }
    });
  }

  /// Pops up [ConfirmActionSheet] to confirm deletion
  ///
  /// Takes context due to PopupMenuBuilder
  void _showConfirmDialog(BuildContext context) {
    // bool refers to whether to delete the container or not
    showModalBottomSheet<bool>(
      elevation: 10,
      enableDrag: false,
      isDismissible: false,
      context: context,
      builder: (_) => const ConfirmActionSheet(
        title: "Delete Container",
        content: "This will permanently remove the Container",
        declineText: "Cancel",
        acceptText: "Discard",
      ),
    ).then((delete) {
      if (delete ?? false) {
        SQLite.removeContainer(widget.container.id);

        if (!context.mounted) return;
        // Popping false to avoid the SnackBar message
        context.navigator.pop(false);
      }
    });
  }

  /// Copies [value] to the clipboard and shows a snackbar
  void _copyToClipboard(BuildContext context, String value, String label) {
    Clipboard.setData(ClipboardData(text: value)).then((_) {
      if (!context.mounted) return;
      context.messenger.showSnackBar(SnackBar(
        duration: const Duration(seconds: 2),
        showCloseIcon: true,
        content: Text("$label Copied to Clipboard!"),
      ));
    });
  }

  /// Popup Menu Items for the Options menu
  List<PopupMenuItem> _getMenuItems(BuildContext context) {
    return [
      PopupMenuItem(
        onTap: () => _showEditContainerSheet(context),
        child: const Padding(
          padding: EdgeInsets.all(10),
          child: Row(
            children: [
              FaIcon(FontAwesomeIcons.penRuler),
              Gap(20),
              Text("Edit"),
            ],
          ),
        ),
      ),
      PopupMenuItem(
        onTap: () => _showConfirmDialog(context),
        child: const Padding(
          padding: EdgeInsets.all(10),
          child: Row(
            children: [
              FaIcon(FontAwesomeIcons.trashCan),
              Gap(20),
              Text("Delete"),
            ],
          ),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final my.Container c = widget.container;
    final bool hasUsername = c.username.isNotEmpty;
    final bool hasEmail = c.email.isNotEmpty;
    final bool hasPhone = c.phone.isNotEmpty;
    final bool hasUrl = c.url.isNotEmpty;
    final bool hasNotes = c.notes.isNotEmpty;

    return Sheet(
      children: [
        // ── Header ──────────────────────────────────────────────
        Stack(
          alignment: Alignment.centerRight,
          children: [
            Center(
              child: Text("Container", style: context.textTheme.titleSmall),
            ),
            PopupMenuButton(tooltip: 'Options', itemBuilder: _getMenuItems),
          ],
        ),
        const Gap(16),

        // ── Favicon + Name + URL ─────────────────────────────────
        Row(
          children: [
            FaviconWidget(faviconUrl: c.faviconUrl, size: 36),
            const Gap(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          c.name,
                          style: context.textTheme.titleMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (c.category.isNotEmpty) ...[
                        const Gap(8),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          label: Text(
                            c.category,
                            style: context.textTheme.labelSmall,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (hasUrl)
                    InkWell(
                      onTap: () => _copyToClipboard(context, c.url, "URL"),
                      child: Text(
                        c.url,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const Gap(16),
        const Divider(height: 1),

        // ── Username Row ─────────────────────────────────────────
        if (hasUsername) ...[
          const Gap(8),
          _CredentialRow(
            label: "Username",
            icon: FontAwesomeIcons.solidUser,
            value: c.username,
            isVisible: _usernameVisible,
            onToggleVisibility: () =>
                setState(() => _usernameVisible = !_usernameVisible),
            onCopy: () =>
                _copyToClipboard(context, c.username, "Username"),
          ),
          const Divider(height: 1),
        ],

        // ── Email Row ────────────────────────────────────────────
        if (hasEmail) ...[
          const Gap(8),
          _CredentialRow(
            label: "Email",
            icon: FontAwesomeIcons.solidEnvelope,
            value: c.email,
            isVisible: _emailVisible,
            onToggleVisibility: () =>
                setState(() => _emailVisible = !_emailVisible),
            onCopy: () => _copyToClipboard(context, c.email, "Email"),
          ),
          const Divider(height: 1),
        ],

        // ── Phone Row ────────────────────────────────────────────
        if (hasPhone) ...[
          const Gap(8),
          _CredentialRow(
            label: "Phone",
            icon: FontAwesomeIcons.phone,
            value: c.phone,
            isVisible: _phoneVisible,
            onToggleVisibility: () =>
                setState(() => _phoneVisible = !_phoneVisible),
            onCopy: () => _copyToClipboard(context, c.phone, "Phone"),
          ),
          const Divider(height: 1),
        ],

        // ── Password Row ─────────────────────────────────────────
        const Gap(8),
        _CredentialRow(
          label: "Password",
          icon: FontAwesomeIcons.key,
          value: c.password,
          isVisible: _passwordVisible,
          onToggleVisibility: () =>
              setState(() => _passwordVisible = !_passwordVisible),
          onCopy: () =>
              _copyToClipboard(context, c.password, "Password"),
        ),

        // ── Used On / Linked Sites Section (read-only) ───────────
        if (c.linkedSites.isNotEmpty) ...[
          const Divider(height: 1),
          const Gap(4),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () =>
                setState(() => _linkedSitesExpanded = !_linkedSitesExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(
                children: [
                  const FaIcon(FontAwesomeIcons.link, size: 16),
                  const Gap(10),
                  Text(
                    "Used On (${c.linkedSites.length})",
                    style: context.textTheme.labelLarge,
                  ),
                  const Spacer(),
                  FaIcon(
                    _linkedSitesExpanded
                        ? FontAwesomeIcons.chevronUp
                        : FontAwesomeIcons.chevronDown,
                    size: 14,
                  ),
                ],
              ),
            ),
          ),
          if (_linkedSitesExpanded) ...[
            const Gap(4),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final String site in c.linkedSites)
                    InstalledAppsCache.looksLikePackageName(site)
                        ? Chip(
                            avatar: AppIconWidget(packageName: site, size: 18),
                            label: AppPillLabel(packageName: site),
                          )
                        : Chip(
                            avatar: FaviconWidget(
                              faviconUrl:
                                  FaviconWidget.faviconUrlFromDomain(site),
                              size: 16,
                            ),
                            label: Text(site, style: context.textTheme.bodySmall),
                          ),
                ],
              ),
            ),
            const Gap(8),
          ],
        ],

        // ── Notes Section ────────────────────────────────────────
        if (hasNotes) ...[
          const Divider(height: 1),
          const Gap(4),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _notesExpanded = !_notesExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(
                children: [
                  const FaIcon(FontAwesomeIcons.solidNoteSticky, size: 16),
                  const Gap(10),
                  Text("Notes", style: context.textTheme.labelLarge),
                  const Spacer(),
                  FaIcon(
                    _notesExpanded
                        ? FontAwesomeIcons.chevronUp
                        : FontAwesomeIcons.chevronDown,
                    size: 14,
                  ),
                ],
              ),
            ),
          ),
          if (_notesExpanded) ...[
            const Gap(4),
            Align(
              alignment: Alignment.centerLeft,
              child: SelectableText(
                c.notes,
                style: context.textTheme.bodyMedium,
              ),
            ),
            const Gap(8),
          ],
        ],

        const Gap(8),
        const Divider(height: 1),
        const Gap(8),

        // ── Action Bar ───────────────────────────────────────────
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => _showEditContainerSheet(context),
              icon: const FaIcon(FontAwesomeIcons.penRuler, size: 14),
              label: const Text("Edit"),
            ),
          ],
        ),
        const Gap(4),
      ],
    );
  }
}

/// A single credential field row with label, masked/visible value,
/// a copy button, and an independent visibility toggle
class _CredentialRow extends StatelessWidget {
  /// Field label (e.g., "Username", "Password")
  final String label;

  /// FontAwesome icon for the field
  final dynamic icon;

  /// Plaintext value to display / copy
  final String value;

  /// Whether the value is currently visible
  final bool isVisible;

  /// Callback to toggle visibility
  final VoidCallback onToggleVisibility;

  /// Callback to copy the value to clipboard
  final VoidCallback onCopy;

  const _CredentialRow({
    required this.label,
    required this.icon,
    required this.value,
    required this.isVisible,
    required this.onToggleVisibility,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          FaIcon(icon, size: 16),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: context.textTheme.labelSmall),
                const Gap(2),
                Text(
                  isVisible ? value : '•' * (value.length.clamp(8, 20)),
                  style: context.textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: "Copy $label",
            onPressed: onCopy,
            icon: const FaIcon(FontAwesomeIcons.solidCopy, size: 16),
          ),
          IconButton(
            tooltip: isVisible ? "Hide $label" : "Show $label",
            onPressed: onToggleVisibility,
            icon: FaIcon(
              isVisible
                  ? FontAwesomeIcons.solidEye
                  : FontAwesomeIcons.solidEyeSlash,
              size: 16,
            ),
          ),
        ],
      ),
    );
  }
}
