import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/services/installed_apps_cache.dart';
import 'package:memoir/views/sheets/confirm_action.dart';
import 'package:memoir/views/sheets/edit_container.dart';
import 'package:memoir/views/sheets/widgets/sheet.dart';
import 'package:memoir/views/widgets/app_icon_widget.dart';
import 'package:memoir/views/widgets/favicon_widget.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Displays [my.Container] credential information in a read-only ModalBottomSheet.
class ContainerSheet extends StatefulWidget {
  final my.Container container;

  const ContainerSheet({super.key, required this.container});

  @override
  State<ContainerSheet> createState() => _ContainerSheetState();
}

class _ContainerSheetState extends State<ContainerSheet> {
  bool _usernameVisible = false;
  bool _emailVisible = false;
  bool _phoneVisible = false;
  bool _passwordVisible = false;
  bool _notesExpanded = false;
  bool _linkedSitesExpanded = false;

  void _showEditContainerPage(BuildContext context) {
    context.navigator
        .push<bool>(
          MaterialPageRoute(
            builder: (_) => EditContainerSheet(container: widget.container),
          ),
        )
        .then((result) {
          if (!context.mounted) return;
          if (result ?? false) {
            context.navigator.pop(true);
          }
        });
  }

  void _showConfirmDialog(BuildContext context) {
    showModalBottomSheet<bool>(
      elevation: 0,
      enableDrag: false,
      isDismissible: false,
      context: context,
      builder:
          (_) => const ConfirmActionSheet(
            title: "Delete Container",
            content: "This will permanently remove the Container",
            declineText: "Cancel",
            acceptText: "Discard",
          ),
    ).then((delete) {
      if (delete ?? false) {
        SQLite.removeContainer(widget.container.id);
        if (!context.mounted) return;
        context.navigator.pop(false);
      }
    });
  }

  void _copyToClipboard(BuildContext context, String value, String label) {
    Clipboard.setData(ClipboardData(text: value)).then((_) {
      if (!context.mounted) return;
      context.messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          showCloseIcon: true,
          content: Text("$label Copied to Clipboard!"),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final my.Container c = widget.container;
    final bool hasUsername = c.username.isNotEmpty;
    final bool hasEmail = c.email.isNotEmpty;
    final bool hasPhone = c.phone.isNotEmpty;
    final bool hasUrl = c.url.isNotEmpty;
    final bool hasNotes = c.notes.isNotEmpty;

    final List<Widget> credentialRows = [
      if (hasUsername)
        _CredentialRow(
          label: "USERNAME",
          icon: FontAwesomeIcons.solidUser,
          value: c.username,
          isVisible: _usernameVisible,
          onToggleVisibility:
              () => setState(() => _usernameVisible = !_usernameVisible),
          onCopy: () => _copyToClipboard(context, c.username, "Username"),
        ),
      if (hasEmail)
        _CredentialRow(
          label: "EMAIL",
          icon: FontAwesomeIcons.solidEnvelope,
          value: c.email,
          isVisible: _emailVisible,
          onToggleVisibility:
              () => setState(() => _emailVisible = !_emailVisible),
          onCopy: () => _copyToClipboard(context, c.email, "Email"),
        ),
      if (hasPhone)
        _CredentialRow(
          label: "PHONE",
          icon: FontAwesomeIcons.phone,
          value: c.phone,
          isVisible: _phoneVisible,
          onToggleVisibility:
              () => setState(() => _phoneVisible = !_phoneVisible),
          onCopy: () => _copyToClipboard(context, c.phone, "Phone"),
        ),
      _CredentialRow(
        label: "PASSWORD",
        icon: FontAwesomeIcons.key,
        value: c.password,
        isVisible: _passwordVisible,
        onToggleVisibility:
            () => setState(() => _passwordVisible = !_passwordVisible),
        onCopy: () => _copyToClipboard(context, c.password, "Password"),
      ),
    ];

    return Sheet(
      children: [
        const Gap(4),
        // ── Header ──────────────────────────────────────────────
        Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: context.colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(MemoirTokens.controlRadius),
                border: Border.all(
                  color: context.colorScheme.outlineVariant,
                  width: 1,
                ),
              ),
              alignment: Alignment.center,
              child: FaviconWidget(faviconUrl: c.faviconUrl, size: 26),
            ),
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
                      if (c.categories.isNotEmpty) ...[
                        const Gap(8),
                        Flexible(
                          child: Text(
                            "[${c.categories.map((e) => e.toUpperCase()).join(' · ')}]",
                            style: context.textTheme.labelSmall?.copyWith(
                              color: context.colorScheme.primary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
                          fontFamily: MemoirTokens.monoFont,
                          color: context.colorScheme.secondary,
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

        // ── Credential Fields Card ───────────────────────────────
        Card(
          child: Column(
            children: [
              for (int i = 0; i < credentialRows.length; i++) ...[
                if (i > 0) const Divider(),
                credentialRows[i],
              ],
            ],
          ),
        ),

        // ── Used On / Linked Sites ───────────────────────────────
        if (c.linkedSites.isNotEmpty) ...[
          const Gap(12),
          Card(
            child: Column(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(MemoirTokens.cardRadius),
                  onTap:
                      () => setState(
                        () => _linkedSitesExpanded = !_linkedSitesExpanded,
                      ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 14,
                    ),
                    child: Row(
                      children: [
                        const FaIcon(FontAwesomeIcons.link, size: 14),
                        const Gap(10),
                        Text(
                          "USED ON (${c.linkedSites.length})",
                          style: context.textTheme.labelSmall,
                        ),
                        const Spacer(),
                        AnimatedRotation(
                          turns: _linkedSitesExpanded ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          child: const FaIcon(
                            FontAwesomeIcons.chevronDown,
                            size: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child:
                      _linkedSitesExpanded
                          ? Column(
                            children: [
                              const Divider(),
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      for (final String site in c.linkedSites)
                                        InstalledAppsCache.looksLikePackageName(
                                              site,
                                            )
                                            ? Chip(
                                              avatar: AppIconWidget(
                                                packageName: site,
                                                size: 18,
                                              ),
                                              label: AppPillLabel(
                                                packageName: site,
                                              ),
                                            )
                                            : Chip(
                                              avatar: FaviconWidget(
                                                faviconUrl:
                                                    FaviconWidget.faviconUrlFromDomain(
                                                      site,
                                                    ),
                                                size: 16,
                                              ),
                                              label: Text(
                                                site,
                                                style:
                                                    context.textTheme.bodySmall,
                                              ),
                                            ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                          : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],

        // ── Notes Section ────────────────────────────────────────
        if (hasNotes) ...[
          const Gap(12),
          Card(
            child: Column(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(MemoirTokens.cardRadius),
                  onTap: () => setState(() => _notesExpanded = !_notesExpanded),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 14,
                    ),
                    child: Row(
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.solidNoteSticky,
                          size: 14,
                        ),
                        const Gap(10),
                        Text("NOTES", style: context.textTheme.labelSmall),
                        const Spacer(),
                        AnimatedRotation(
                          turns: _notesExpanded ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          child: const FaIcon(
                            FontAwesomeIcons.chevronDown,
                            size: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child:
                      _notesExpanded
                          ? Column(
                            children: [
                              const Divider(),
                              Padding(
                                padding: const EdgeInsets.all(14),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: SelectableText(
                                    c.notes,
                                    style: context.textTheme.bodyMedium,
                                  ),
                                ),
                              ),
                            ],
                          )
                          : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],

        const Gap(16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _showConfirmDialog(context),
                style: ButtonStyle(
                  foregroundColor: const WidgetStatePropertyAll(
                    MemoirTokens.errorRed,
                  ),
                  side: WidgetStatePropertyAll(
                    BorderSide(
                      color: MemoirTokens.errorRed.withValues(alpha: 0.45),
                      width: 1,
                    ),
                  ),
                ),
                icon: const FaIcon(FontAwesomeIcons.trashCan, size: 14),
                label: const Text("Delete"),
              ),
            ),
            const Gap(12),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _showEditContainerPage(context),
                icon: const FaIcon(FontAwesomeIcons.penRuler, size: 14),
                label: const Text("Edit"),
              ),
            ),
          ],
        ),
        const Gap(6),
      ],
    );
  }
}

class _CredentialRow extends StatelessWidget {
  final String label;
  final dynamic icon;
  final String value;
  final bool isVisible;
  final VoidCallback onToggleVisibility;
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          FaIcon(icon, size: 14, color: context.colorScheme.onSurfaceVariant),
          const Gap(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: context.textTheme.labelSmall),
                const Gap(2),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  child: Text(
                    isVisible ? value : '•' * (value.length.clamp(8, 20)),
                    key: ValueKey<bool>(isVisible),
                    style: context.textTheme.bodyMedium?.copyWith(
                      fontFamily: MemoirTokens.monoFont,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          RetroSquareIconButton(
            size: 36,
            tooltip: isVisible ? "Hide $label" : "Show $label",
            backgroundColor: context.colorScheme.surfaceContainerLowest,
            onPressed: onToggleVisibility,
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              transitionBuilder:
                  (child, anim) => ScaleTransition(scale: anim, child: child),
              child: FaIcon(
                isVisible
                    ? FontAwesomeIcons.solidEye
                    : FontAwesomeIcons.solidEyeSlash,
                key: ValueKey<bool>(isVisible),
                size: 14,
              ),
            ),
          ),
          const Gap(8),
          RetroCopyButton(
            size: 36,
            iconSize: 14,
            tooltip: "Copy $label",
            backgroundColor: context.colorScheme.surfaceContainerLowest,
            onCopy: onCopy,
          ),
        ],
      ),
    );
  }
}
