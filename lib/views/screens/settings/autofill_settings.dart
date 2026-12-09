import 'package:flutter_autofill_service/flutter_autofill_service.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/controllers/autofill_handler.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/services/installed_apps_cache.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/sheets/app_picker.dart';
import 'package:memoir/views/widgets/app_icon_widget.dart';
import 'package:memoir/views/widgets/favicon_widget.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Settings sub-page for configuring Android Autofill Service
///
/// Shows the current autofill provider status and allows the user
/// to enable Memoir as the system autofill provider.
///
/// Uses full [Scaffold] layout, consistent with other settings sub-pages.
class AutofillSettings extends StatefulWidget {
  const AutofillSettings({super.key});

  @override
  State<AutofillSettings> createState() => _AutofillSettingsState();
}

class _AutofillSettingsState extends State<AutofillSettings> {
  /// Current autofill service status
  AutofillServiceStatus _status = AutofillServiceStatus.unsupported;

  /// Whether the status is still loading
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  /// Fetches the current autofill provider status
  Future<void> _loadStatus() async {
    final AutofillServiceStatus status = await AutofillHandler.getStatus();

    if (mounted) {
      setState(() {
        _status = status;
        _loading = false;
      });
    }
  }

  /// Opens Android system settings to enable Memoir as autofill provider
  void _enableAutofill() {
    AutofillHandler.requestSetAsAutofillService().then((_) => _loadStatus());
  }

  Future<void> _unblockTarget(String target) async {
    await AutofillHandler.unblockTarget(target);
    if (!mounted) return;
    setState(() {});
    context.messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        showCloseIcon: true,
        content: Text("Re-enabled autofill for $target"),
      ),
    );
  }

  Future<void> _excludeApp() async {
    final String? packageName = await showModalBottomSheet<String>(
      elevation: 10,
      isScrollControlled: true,
      showDragHandle: true,
      context: context,
      builder: (_) => const AppPickerSheet(),
    );
    if (packageName == null || packageName.isEmpty || !mounted) return;
    await AutofillHandler.blockTarget(packageName);
    if (mounted) setState(() {});
  }

  Future<void> _excludeWebsite() async {
    final TextEditingController ctrl = TextEditingController();
    final String? domain = await showDialog<String>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Exclude Website'),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(hintText: 'e.g. example.com'),
              onSubmitted: (val) => Navigator.of(dialogContext).pop(val),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(ctrl.text),
                child: const Text('Exclude'),
              ),
            ],
          ),
    );
    ctrl.dispose();
    if (domain == null || domain.trim().isEmpty || !mounted) return;
    await AutofillHandler.blockTarget(domain);
    if (mounted) setState(() {});
  }

  /// Returns a user-facing label for the current autofill status
  String get _statusLabel {
    switch (_status) {
      case AutofillServiceStatus.enabled:
        return "Memoir is the active autofill provider";
      case AutofillServiceStatus.disabled:
        return "Autofill is disabled";
      case AutofillServiceStatus.unsupported:
        return "Autofill is not supported on this device";
    }
  }

  /// Returns the color for the status indicator
  Color _statusColor(BuildContext context) {
    switch (_status) {
      case AutofillServiceStatus.enabled:
        return MemoirTokens.mintSuccess;
      case AutofillServiceStatus.disabled:
        return MemoirTokens.warningAmber;
      default:
        return Theme.of(context).colorScheme.outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Autofill")),
      body: RetroBackdrop(
        child:
            _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    const RetroSectionHeader("Service Status"),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  _status == AutofillServiceStatus.enabled
                                      ? Icons.check_circle_rounded
                                      : Icons.cancel_rounded,
                                  color: _statusColor(context),
                                ),
                                const Gap(10),
                                Expanded(
                                  child: Text(
                                    _statusLabel,
                                    style: context.textTheme.bodyLarge,
                                  ),
                                ),
                              ],
                            ),
                            if (_status != AutofillServiceStatus.enabled &&
                                _status !=
                                    AutofillServiceStatus.unsupported) ...[
                              const Gap(16),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: _enableAutofill,
                                  icon: const FaIcon(
                                    FontAwesomeIcons.key,
                                    size: 14,
                                  ),
                                  label: const Text("Enable Memoir Autofill"),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const Gap(20),
                    _buildBlockedTargetsSection(context),
                    const Gap(20),
                    const RetroSectionHeader("How Autofill Works"),
                    _InfoTile(
                      icon: FontAwesomeIcons.chrome,
                      title: "Browsers",
                      description:
                          "Memoir fills credentials on login pages in Chrome and other browsers based on the website URL.",
                    ),
                    const Gap(8),
                    _InfoTile(
                      icon: FontAwesomeIcons.android,
                      title: "Native Apps",
                      description:
                          "Memoir can suggest credentials for native app login screens. "
                          "Add the app's domain URL to a container for best matching.",
                    ),
                    const Gap(8),
                    _InfoTile(
                      icon: FontAwesomeIcons.globe,
                      title: "WebViews",
                      description:
                          "Memoir fills credentials in apps that embed web pages "
                          "(e.g., hybrid apps) by matching the embedded domain.",
                    ),
                    const Gap(20),
                    const RetroSectionHeader("Setup Steps"),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          "1. Tap \"Enable Memoir Autofill\" above\n"
                          "2. In Android settings, select \"Memoir\" from the list\n"
                          "3. Return to Memoir — autofill is now active\n"
                          "4. Add URLs to your containers for accurate matching",
                          style: context.textTheme.bodyMedium,
                        ),
                      ),
                    ),
                  ],
                ),
      ),
    );
  }

  Widget _buildBlockedTargetsSection(BuildContext context) {
    final List<String> blockedTargets = UserPreferences.autofillBlockedTargets;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: RetroSectionHeader(
                "Excluded Sites & Apps",
                padding: EdgeInsets.only(left: 4),
              ),
            ),
            RetroSquareIconButton(
              tooltip: "Exclude App",
              size: 34,
              onPressed: _excludeApp,
              icon: const FaIcon(FontAwesomeIcons.android, size: 15),
            ),
            const Gap(8),
            RetroSquareIconButton(
              tooltip: "Exclude Website",
              size: 34,
              onPressed: _excludeWebsite,
              icon: const FaIcon(FontAwesomeIcons.globe, size: 15),
            ),
          ],
        ),
        const Gap(6),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            "Memoir will not prompt to fill or save passwords on these sites and apps.",
            style: context.textTheme.bodySmall?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const Gap(10),
        if (blockedTargets.isEmpty)
          const Card(
            child: ListTile(
              leading: FaIcon(FontAwesomeIcons.shieldHalved, size: 18),
              title: Text("No excluded sites or apps"),
              subtitle: Text(
                "Use \"Never ask\" on a save prompt or tap the icons above to exclude one.",
              ),
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (int i = 0; i < blockedTargets.length; i++) ...[
                  if (i > 0) const Divider(),
                  _BlockedTargetTile(
                    target: blockedTargets[i],
                    onRemove: () => _unblockTarget(blockedTargets[i]),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _BlockedTargetTile extends StatelessWidget {
  final String target;
  final VoidCallback onRemove;

  const _BlockedTargetTile({required this.target, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final bool isPackage = InstalledAppsCache.looksLikePackageName(target);
    return ListTile(
      leading:
          isPackage
              ? AppIconWidget(packageName: target, size: 24)
              : FaviconWidget(
                faviconUrl: FaviconWidget.faviconUrlFromDomain(target),
                size: 24,
              ),
      title: isPackage ? AppPillLabel(packageName: target) : Text(target),
      subtitle:
          isPackage ? Text(target, style: context.textTheme.bodySmall) : null,
      trailing: IconButton(
        tooltip: "Allow autofill again",
        onPressed: onRemove,
        icon: const FaIcon(FontAwesomeIcons.trashCan, size: 16),
      ),
    );
  }
}

/// A simple informational tile with an icon, title, and description
class _InfoTile extends StatelessWidget {
  /// FontAwesome icon for this tile
  final dynamic icon;

  /// Title of this informational item
  final String title;

  /// Description text
  final String description;

  const _InfoTile({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: FaIcon(icon, size: 18),
        title: Text(title, style: context.textTheme.bodyLarge),
        subtitle: Text(description, style: context.textTheme.bodySmall),
        isThreeLine: true,
      ),
    );
  }
}
