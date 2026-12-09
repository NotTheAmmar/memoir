import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Appearance customization screen for theme, fixed retro accents,
/// subtle background textures, and vault list density.
class AppearanceSettings extends StatefulWidget {
  const AppearanceSettings({super.key});

  @override
  State<AppearanceSettings> createState() => _AppearanceSettingsState();
}

class _AppearanceSettingsState extends State<AppearanceSettings> {
  void _updateThemeMode(Set<ThemeMode> selection) {
    if (selection.isEmpty) return;
    setState(() => UserPreferences.themeMode = selection.first);
  }

  void _updateAccent(MemoirAccent accent) {
    setState(() => UserPreferences.accentColor = accent);
  }

  void _updateBackgroundEffect(MemoirBackgroundEffect effect) {
    setState(() => UserPreferences.backgroundEffect = effect);
  }

  void _updateAnimateBackground(bool value) {
    setState(() => UserPreferences.animateBackground = value);
  }

  void _updateCompactVault(bool value) {
    setState(() => UserPreferences.compactVault = value);
  }

  Widget _buildPreviewCard(BuildContext context) {
    final bool compact = UserPreferences.compactVault;
    final Color primary = context.colorScheme.primary;
    final Color border = context.colorScheme.outlineVariant;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ColoredBox(
        color: context.theme.scaffoldBackgroundColor,
        child: RetroBackdrop(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: compact ? 9 : 13,
              ),
              decoration: BoxDecoration(
                color: context.colorScheme.surface,
                borderRadius: BorderRadius.circular(MemoirTokens.cardRadius),
                border: Border.all(color: border, width: 1),
              ),
              child: Row(
                children: [
                  Container(
                    width: compact ? 34 : 40,
                    height: compact ? 34 : 40,
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(
                        MemoirTokens.controlRadius,
                      ),
                      border: Border.all(
                        color: primary.withValues(alpha: 0.45),
                        width: 1,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        "G",
                        style: context.textTheme.titleSmall?.copyWith(
                          color: primary,
                        ),
                      ),
                    ),
                  ),
                  const Gap(12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                "GitHub",
                                style: context.textTheme.labelLarge,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Gap(8),
                            Text(
                              "DEV",
                              style: context.textTheme.labelSmall?.copyWith(
                                color: context.colorScheme.onSurfaceVariant,
                                letterSpacing: 0.9,
                              ),
                            ),
                          ],
                        ),
                        const Gap(2),
                        Text(
                          "ammar@example.com",
                          style: context.textTheme.bodySmall?.copyWith(
                            color: context.colorScheme.onSurfaceVariant,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccentSwatch(BuildContext context, MemoirAccent accent) {
    final Brightness brightness = Theme.of(context).brightness;
    final Color swatchColor = accent.resolve(brightness);
    final bool selected = UserPreferences.accentColor == accent;

    return InkWell(
      onTap: () => _updateAccent(accent),
      borderRadius: BorderRadius.circular(MemoirTokens.controlRadius),
      child: AnimatedScale(
        scale: selected ? 1.03 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color:
                selected
                    ? swatchColor.withValues(alpha: 0.12)
                    : context.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(MemoirTokens.controlRadius),
            border: Border.all(
              color:
                  selected ? swatchColor : context.colorScheme.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: swatchColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: context.colorScheme.onSurface.withValues(alpha: 0.2),
                    width: 1,
                  ),
                ),
              ),
              const Gap(8),
              Text(
                accent.label,
                style: context.textTheme.bodySmall?.copyWith(
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Appearance")),
      body: RetroBackdrop(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            const RetroSectionHeader("Live Preview"),
            _buildPreviewCard(context),
            const Gap(20),
            const RetroSectionHeader("Theme Mode"),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.system,
                        label: Text("System"),
                        icon: Icon(Icons.brightness_auto_outlined, size: 18),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.light,
                        label: Text("Light"),
                        icon: Icon(Icons.light_mode_outlined, size: 18),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.dark,
                        label: Text("Dark"),
                        icon: Icon(Icons.dark_mode_outlined, size: 18),
                      ),
                    ],
                    selected: {UserPreferences.themeMode},
                    onSelectionChanged: _updateThemeMode,
                  ),
                ),
              ),
            ),
            const Gap(20),
            const RetroSectionHeader("Accent Color"),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final MemoirAccent accent in MemoirAccent.values)
                      _buildAccentSwatch(context, accent),
                  ],
                ),
              ),
            ),
            const Gap(20),
            const RetroSectionHeader("Background Texture"),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final MemoirBackgroundEffect effect
                            in MemoirBackgroundEffect.values)
                          ChoiceChip(
                            label: Text(effect.label),
                            selected:
                                UserPreferences.backgroundEffect == effect,
                            onSelected: (_) => _updateBackgroundEffect(effect),
                          ),
                      ],
                    ),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text("Animate Background"),
                    subtitle: const Text(
                      "Live ambient pulses, grid signals, and CRT sweeps",
                    ),
                    value: UserPreferences.animateBackground,
                    onChanged:
                        UserPreferences.backgroundEffect ==
                                MemoirBackgroundEffect.none
                            ? null
                            : _updateAnimateBackground,
                  ),
                ],
              ),
            ),
            const Gap(20),
            const RetroSectionHeader("Vault Layout"),
            Card(
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                title: const Text("Compact Vault Rows"),
                subtitle: const Text(
                  "Tighter entry spacing to display more items on screen",
                ),
                value: UserPreferences.compactVault,
                onChanged: _updateCompactVault,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
