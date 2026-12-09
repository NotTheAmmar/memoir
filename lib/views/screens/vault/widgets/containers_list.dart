import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/sheets/container.dart';
import 'package:memoir/views/widgets/favicon_widget.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Displays vault containers as clean, minimal, 1px-bordered modular cards.
class ContainerList extends StatelessWidget {
  final List<my.Container> containers;
  final VoidCallback refreshList;

  const ContainerList({
    super.key,
    required this.containers,
    required this.refreshList,
  });

  void _showContainer(BuildContext context, my.Container container) {
    showModalBottomSheet<bool>(
      elevation: 0,
      isDismissible: false,
      isScrollControlled: true,
      showDragHandle: true,
      context: context,
      builder: (_) => ContainerSheet(container: container),
    ).then((updated) {
      if (updated != null) {
        refreshList();

        if (updated && context.mounted) {
          context.messenger.showSnackBar(
            const SnackBar(
              duration: Duration(seconds: 2),
              showCloseIcon: true,
              content: Text("Container Updated"),
            ),
          );
        }
      }
    });
  }

  void _copyPassToClipboard(BuildContext context, String password) {
    Clipboard.setData(ClipboardData(text: password)).then((_) {
      if (!context.mounted) return;
      context.messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 3),
          showCloseIcon: true,
          content: Text("Password Copied to Clipboard!"),
        ),
      );
    });
  }

  String? _subtitleText(my.Container container) {
    final String primary =
        container.username.isNotEmpty
            ? container.username
            : (container.email.isNotEmpty
                ? container.email
                : (container.phone.isNotEmpty
                    ? container.phone
                    : container.url));
    final int linkedCount = container.linkedSites.length;

    if (primary.isNotEmpty && linkedCount > 0) {
      return '$primary · $linkedCount linked';
    }
    if (primary.isNotEmpty) return primary;
    if (linkedCount > 0) {
      return '$linkedCount linked';
    }
    return null;
  }

  String _formatCategoryBadge(List<String> categories) {
    if (categories.length <= 2) {
      return categories.map((c) => c.toUpperCase()).join(' · ');
    }
    return '${categories.first.toUpperCase()} +${categories.length - 1}';
  }

  @override
  Widget build(BuildContext context) {
    if (containers.isEmpty) {
      return Center(
        child: Text(
          "NO MATCHING ENTRIES",
          style: context.textTheme.labelMedium,
        ),
      );
    }

    final bool compact = UserPreferences.compactVault;

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 88),
      itemCount: containers.length,
      separatorBuilder: (_, _) => Gap(compact ? 6 : 10),
      itemBuilder: (context, index) {
        final my.Container container = containers[index];
        final String? subtitle = _subtitleText(container);

        return Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(MemoirTokens.cardRadius),
            onTap: () => _showContainer(context, container),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: compact ? 10 : 13,
              ),
              child: Row(
                children: [
                  Container(
                    width: compact ? 36 : 42,
                    height: compact ? 36 : 42,
                    decoration: BoxDecoration(
                      color: context.colorScheme.surfaceContainerLowest,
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
                      faviconUrl: container.faviconUrl,
                      size: compact ? 20 : 22,
                    ),
                  ),
                  const Gap(14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                container.name,
                                style: context.textTheme.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (container.categories.isNotEmpty) ...[
                              const Gap(8),
                              Text(
                                _formatCategoryBadge(container.categories),
                                style: context.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: context.colorScheme.primary,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (subtitle != null) ...[
                          const Gap(3),
                          Text(
                            subtitle,
                            style: context.textTheme.bodySmall?.copyWith(
                              fontFamily: MemoirTokens.monoFont,
                              color: context.colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Gap(10),
                  RetroSquareIconButton(
                    size: compact ? 36 : 40,
                    tooltip: 'Copy Password',
                    backgroundColor: context.colorScheme.surfaceContainerLowest,
                    onPressed:
                        () => _copyPassToClipboard(context, container.password),
                    icon: const FaIcon(FontAwesomeIcons.solidCopy, size: 15),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
