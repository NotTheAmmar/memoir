import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:installed_apps/app_info.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/services/installed_apps_cache.dart';

/// Displays the launcher icon of an installed Android app identified by
/// [packageName], falling back to an Android icon if unavailable.
class AppIconWidget extends StatefulWidget {
  /// Android package name (e.g. `com.reddit.frontpage`)
  final String packageName;

  /// Rendered square icon size in logical pixels
  final double size;

  const AppIconWidget({super.key, required this.packageName, this.size = 18});

  @override
  State<AppIconWidget> createState() => _AppIconWidgetState();
}

class _AppIconWidgetState extends State<AppIconWidget> {
  AppInfo? _appInfo;

  @override
  void initState() {
    super.initState();
    _loadApp();
  }

  @override
  void didUpdateWidget(covariant AppIconWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.packageName != widget.packageName) {
      _loadApp();
    }
  }

  Future<void> _loadApp() async {
    final AppInfo? cached = InstalledAppsCache.findCachedApp(
      widget.packageName,
    );
    if (cached != null && cached.icon != null && cached.icon!.isNotEmpty) {
      _appInfo = cached;
      return;
    }

    final AppInfo? resolved = await InstalledAppsCache.resolveApp(
      widget.packageName,
    );
    if (!mounted) return;
    setState(() => _appInfo = resolved);
  }

  @override
  Widget build(BuildContext context) {
    final iconBytes = _appInfo?.icon;
    if (iconBytes == null || iconBytes.isEmpty) {
      return FaIcon(
        FontAwesomeIcons.android,
        size: widget.size,
        color: Theme.of(context).colorScheme.primary,
      );
    }

    final int cachePx = (widget.size * 3).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.size * 0.25),
      child: Image.memory(
        iconBytes,
        width: widget.size,
        height: widget.size,
        cacheWidth: cachePx,
        cacheHeight: cachePx,
        gaplessPlayback: true,
        errorBuilder:
            (_, _, _) => FaIcon(
              FontAwesomeIcons.android,
              size: widget.size,
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }
}

/// Displays the resolved installed app name inside a pill, falling back to
/// [packageName] when the app is not installed on the current device.
class AppPillLabel extends StatefulWidget {
  /// Android package name (e.g. `com.reddit.frontpage`)
  final String packageName;

  const AppPillLabel({super.key, required this.packageName});

  @override
  State<AppPillLabel> createState() => _AppPillLabelState();
}

class _AppPillLabelState extends State<AppPillLabel> {
  AppInfo? _appInfo;

  @override
  void initState() {
    super.initState();
    _loadApp();
  }

  @override
  void didUpdateWidget(covariant AppPillLabel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.packageName != widget.packageName) {
      _loadApp();
    }
  }

  Future<void> _loadApp() async {
    final AppInfo? cached = InstalledAppsCache.findCachedApp(
      widget.packageName,
    );
    if (cached != null) {
      _appInfo = cached;
      return;
    }

    final AppInfo? resolved = await InstalledAppsCache.resolveApp(
      widget.packageName,
    );
    if (!mounted) return;
    setState(() => _appInfo = resolved);
  }

  @override
  Widget build(BuildContext context) {
    final String label =
        _appInfo?.name.trim().isNotEmpty == true
            ? _appInfo!.name
            : widget.packageName;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 220),
      child: Text(
        label,
        style: context.textTheme.bodySmall,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
