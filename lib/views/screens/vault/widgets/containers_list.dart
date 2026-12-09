import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/extensions.dart';
import 'package:memoir/views/sheets/container.dart';
import 'package:memoir/views/widgets/favicon_widget.dart';

/// Widget that displays a list of [my.Container]
class ContainerList extends StatelessWidget {
  /// List of [my.Container] to display
  final List<my.Container> containers;

  /// Callback to refresh the [VaultPage] with new List of [my.Container]
  final VoidCallback refreshList;

  const ContainerList({
    super.key,
    required this.containers,
    required this.refreshList,
  });

  /// Pushes `[ContainerSheet]` on ModalBottomSheet
  void _showContainer(BuildContext context, my.Container container) {
    showModalBottomSheet<bool>(
      elevation: 10,
      isDismissible: false,
      isScrollControlled: true,
      showDragHandle: true,
      context: context,
      builder: (_) => ContainerSheet(container: container),
    ).then((updated) {
      // if `[updated]` is `true` then a container is updated,
      // if it is false then a container is deleted,
      // and if `null` then no changes to containers
      if (updated != null) {
        refreshList();

        if (updated && context.mounted) {
          context.messenger.showSnackBar(const SnackBar(
            duration: Duration(seconds: 2),
            showCloseIcon: true,
            content: Text("Container Updated"),
          ));
        }
      }
    });
  }

  /// Copies the password onto the Clipboard and shows Snackbar message on completion
  void _copyPassToClipboard(BuildContext context, String password) {
    final Future<void> result = Clipboard.setData(
      ClipboardData(text: password),
    );

    result.then((_) {
      if (!context.mounted) return;
      context.messenger.showSnackBar(const SnackBar(
        duration: Duration(seconds: 3),
        showCloseIcon: true,
        content: Text("Password Copied to Clipboard!"),
      ));
    });
  }

  /// Returns the subtitle text for a container tile
  ///
  /// Shows category, primary identifier (or URL), and linked-site count
  String? _subtitleText(my.Container container) {
    final String primary = container.username.isNotEmpty
        ? container.username
        : (container.email.isNotEmpty
            ? container.email
            : (container.phone.isNotEmpty ? container.phone : container.url));
    final int linkedCount = container.linkedSites.length;

    final List<String> parts = [];
    if (container.category.isNotEmpty) parts.add(container.category);
    if (primary.isNotEmpty) parts.add(primary);
    if (linkedCount > 0) {
      parts.add('$linkedCount linked');
    }
    return parts.isEmpty ? null : parts.join(' • ');
  }

  @override
  Widget build(BuildContext context) {
    if (containers.isEmpty) {
      return const Center(child: Text("No Containers"));
    }

    return ListView.separated(
      itemCount: containers.length,
      itemBuilder: (context, index) {
        final my.Container container = containers[index];
        final String? subtitle = _subtitleText(container);

        return ListTile(
          contentPadding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          onTap: () => _showContainer(context, container),
          leading: FaviconWidget(
            faviconUrl: container.faviconUrl,
            size: 28,
          ),
          title: Text(
            container.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: subtitle != null
              ? Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              : null,
          trailing: IconButton(
            tooltip: 'Copy Password',
            onPressed: () => _copyPassToClipboard(
              context,
              container.password,
            ),
            icon: const FaIcon(FontAwesomeIcons.solidCopy),
          ),
        );
      },
      separatorBuilder: (_, _) => const Divider(),
    );
  }
}
