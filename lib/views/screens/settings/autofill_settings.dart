import 'package:material_ui/material_ui.dart';
import 'package:flutter_autofill_service/flutter_autofill_service.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:memoir/controllers/autofill_handler.dart';
import 'package:memoir/extensions.dart';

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
        return Colors.greenAccent;
      case AutofillServiceStatus.disabled:
        return Colors.orangeAccent;
      default:
        return Theme.of(context).colorScheme.outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Autofill"),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ── Status Card ──────────────────────────────────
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
                            const Gap(8),
                            Expanded(
                              child: Text(
                                _statusLabel,
                                style: context.textTheme.bodyLarge,
                              ),
                            ),
                          ],
                        ),
                        if (_status != AutofillServiceStatus.enabled &&
                            _status != AutofillServiceStatus.unsupported) ...[
                          const Gap(16),
                          FilledButton.icon(
                            onPressed: _enableAutofill,
                            icon: const FaIcon(
                              FontAwesomeIcons.key,
                              size: 14,
                            ),
                            label: const Text("Enable Memoir Autofill"),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const Gap(24),

                // ── How It Works ─────────────────────────────────
                Text(
                  "How Autofill Works",
                  style: context.textTheme.titleMedium,
                ),
                const Gap(8),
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
                const Gap(24),

                // ── Setup Steps ──────────────────────────────────
                Text(
                  "Setup Steps",
                  style: context.textTheme.titleMedium,
                ),
                const Gap(8),
                const Text(
                  "1. Tap \"Enable Memoir Autofill\" above\n"
                  "2. In Android settings, select \"Memoir\" from the list\n"
                  "3. Return to Memoir — autofill is now active\n"
                  "4. Add URLs to your containers for accurate matching",
                ),
                const Gap(16),
              ],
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
