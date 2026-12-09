import 'dart:math' as math;

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:installed_apps/app_info.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/services/installed_apps_cache.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Bottom sheet that displays a searchable, cached list of installed Android apps.
///
/// Uses a bounded-height, lazily built [ListView] and downsampled icon decoding
/// so devices with many installed apps stay fast and low-memory. When the user
/// taps an app, its package name is returned via [Navigator.pop].
class AppPickerSheet extends StatefulWidget {
  const AppPickerSheet({super.key});

  @override
  State<AppPickerSheet> createState() => _AppPickerSheetState();
}

class _AppPickerSheetState extends State<AppPickerSheet> {
  /// All installed apps (excluding system apps)
  List<AppInfo> _allApps = [];

  /// Currently displayed (filtered) apps
  List<AppInfo> _filteredApps = [];

  /// Search query controller
  final TextEditingController _searchCtrl = TextEditingController();

  /// Focus node for the search field
  final FocusNode _searchFocus = FocusNode();

  /// Whether the initial app list is still loading
  bool _loading = true;

  @override
  void initState() {
    super.initState();

    _searchCtrl.addListener(_onSearch);
    _loadApps();
  }

  @override
  void dispose() {
    _searchCtrl.removeListener(_onSearch);
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Applies [_searchCtrl]'s current query to [_allApps].
  List<AppInfo> _applyFilter(List<AppInfo> apps) {
    final String query = _searchCtrl.text.trim().toLowerCase();
    if (query.isEmpty) return apps;
    return apps.where((app) {
      return app.name.toLowerCase().contains(query) ||
          app.packageName.toLowerCase().contains(query);
    }).toList();
  }

  /// Loads installed apps from [InstalledAppsCache], refreshing icons lazily
  /// after the fast package-list pass so the picker opens without delay.
  Future<void> _loadApps({bool forceRefresh = false}) async {
    final List<AppInfo>? cached = InstalledAppsCache.cachedApps;
    if (!forceRefresh && cached != null) {
      setState(() {
        _allApps = cached;
        _filteredApps = _applyFilter(cached);
        _loading = false;
      });
      if (InstalledAppsCache.hasIcons) return;
    } else if (forceRefresh) {
      setState(() => _loading = true);
    }

    try {
      final List<AppInfo> fastApps = await InstalledAppsCache.getAppsFast(
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _allApps = fastApps;
        _filteredApps = _applyFilter(fastApps);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      return;
    }

    try {
      final List<AppInfo> appsWithIcons =
          await InstalledAppsCache.getAppsWithIcons(forceRefresh: forceRefresh);
      if (!mounted) return;
      setState(() {
        _allApps = appsWithIcons;
        _filteredApps = _applyFilter(appsWithIcons);
        _loading = false;
      });
    } catch (_) {
      // Keep the already-loaded fast list if icon loading fails on a device.
    }
  }

  /// Filters apps based on the search query
  void _onSearch() {
    if (!mounted) return;
    setState(() {
      _filteredApps = _applyFilter(_allApps);
    });
  }

  /// Unfocuses search cleanly before popping so IME focus doesn't linger
  /// onto the parent container editor sheet during dismissal.
  void _selectApp(AppInfo app) {
    _searchFocus.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    context.navigator.pop(app.packageName);
  }

  Widget _buildAppIcon(AppInfo app) {
    final iconBytes = app.icon;
    if (iconBytes == null || iconBytes.isEmpty) {
      return const FaIcon(FontAwesomeIcons.cube, size: 24);
    }
    return Image.memory(
      iconBytes,
      width: 32,
      height: 32,
      cacheWidth: 96,
      cacheHeight: 96,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => const FaIcon(FontAwesomeIcons.cube, size: 24),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = context.mediaQuery;
    final double usableHeight = math.max(
      260.0,
      mq.size.height - mq.viewInsets.bottom - mq.padding.top - 48,
    );
    final double sheetHeight = math.min(usableHeight, mq.size.height * 0.72);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, mq.viewInsets.bottom + 16),
      child: SizedBox(
        height: sheetHeight,
        child: Column(
          children: [
            // ── Header ───────────────────────────────────────────
            Row(
              children: [
                const SizedBox(width: 40),
                Expanded(
                  child: Text(
                    "Choose App",
                    textAlign: TextAlign.center,
                    style: context.textTheme.titleSmall,
                  ),
                ),
                RetroSquareIconButton(
                  tooltip: "Refresh apps",
                  onPressed:
                      _loading ? null : () => _loadApps(forceRefresh: true),
                  icon: const FaIcon(FontAwesomeIcons.arrowsRotate, size: 15),
                ),
              ],
            ),
            const Gap(6),
            Text(
              "Select an app to use its package name for autofill matching",
              style: context.textTheme.bodySmall?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const Gap(12),

            // ── Search ───────────────────────────────────────────
            SearchBar(
              controller: _searchCtrl,
              focusNode: _searchFocus,
              hintText: "Search apps...",
              leading: const FaIcon(FontAwesomeIcons.magnifyingGlass, size: 16),
              onTapOutside: (_) => _searchFocus.unfocus(),
              trailing: [
                if (_searchCtrl.text.isNotEmpty)
                  IconButton(
                    tooltip: "Clear",
                    onPressed: () {
                      _searchCtrl.clear();
                      _searchFocus.requestFocus();
                    },
                    icon: const FaIcon(FontAwesomeIcons.xmark, size: 16),
                  ),
              ],
            ),
            const Gap(12),

            // ── App List (lazily built to avoid OOM on many apps) ─
            Expanded(
              child:
                  _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _filteredApps.isEmpty
                      ? Center(
                        child: Text(
                          "No apps found",
                          style: context.textTheme.bodyMedium?.copyWith(
                            color: context.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                      : Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListView.separated(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount: _filteredApps.length,
                          separatorBuilder: (_, _) => const Divider(),
                          itemBuilder: (_, index) {
                            final AppInfo app = _filteredApps[index];
                            return ListTile(
                              leading: _buildAppIcon(app),
                              title: Text(
                                app.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                app.packageName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.textTheme.labelSmall?.copyWith(
                                  fontFamily: MemoirTokens.monoFont,
                                  color: context.colorScheme.onSurfaceVariant,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              onTap: () => _selectApp(app),
                            );
                          },
                        ),
                      ),
            ),
          ],
        ),
      ),
    );
  }
}
