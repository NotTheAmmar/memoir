import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/category.dart';
import 'package:memoir/services/user_preferences.dart';

/// Compact horizontal multi-category selector with built-in presets,
/// user-defined custom categories, and optional auto-suggestion indicator.
class CategoryPicker extends StatefulWidget {
  /// Currently selected category names (empty list for uncategorized)
  final List<String> selectedCategories;

  /// Whether [selectedCategories] were pre-filled automatically
  final bool isAutoSuggested;

  /// Called when the user selects or deselects categories
  final ValueChanged<List<String>> onChanged;

  const CategoryPicker({
    super.key,
    required this.selectedCategories,
    required this.onChanged,
    this.isAutoSuggested = false,
  });

  @override
  State<CategoryPicker> createState() => _CategoryPickerState();
}

class _CategoryPickerState extends State<CategoryPicker> {
  Future<void> _promptCustomCategory() async {
    final TextEditingController ctrl = TextEditingController();
    final String? entered = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('New Category'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'e.g. Banking, Travel'),
            onSubmitted: (val) => Navigator.of(dialogContext).pop(val),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(ctrl.text),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
    ctrl.dispose();

    if (entered == null) return;
    final String normalized = UserPreferences.addCustomCategory(entered);
    if (normalized.isEmpty || !mounted) return;
    final List<String> updated = ContainerCategories.normalizeList([
      ...widget.selectedCategories,
      normalized,
    ]);
    setState(() {});
    widget.onChanged(updated);
  }

  bool _isCustomCategory(String category) {
    final String lower = category.toLowerCase();
    final bool isBuiltIn = ContainerCategories.builtIn.any(
      (b) => b.toLowerCase() == lower,
    );
    if (isBuiltIn) return false;
    return UserPreferences.customCategories.any(
      (c) => c.toLowerCase() == lower,
    );
  }

  Future<void> _deleteCustomCategory(String category) async {
    UserPreferences.removeCustomCategory(category);
    await SQLite.removeCategoryFromAllContainers(category);
    if (!mounted) return;

    final List<String> next =
        widget.selectedCategories
            .where((c) => c.toLowerCase() != category.toLowerCase())
            .toList();
    setState(() {});
    widget.onChanged(ContainerCategories.normalizeList(next));
  }

  Future<void> _confirmDeleteCategory(String category) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Category'),
          content: Text(
            'Delete custom category "$category"? Any entries using it will remain saved.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await _deleteCustomCategory(category);
    }
  }

  Future<void> _openManageCategoriesDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (_, setDialogState) {
            final List<String> custom = UserPreferences.customCategories;
            return AlertDialog(
              title: const Text('Custom Categories'),
              content:
                  custom.isEmpty
                      ? const Text('No custom categories left.')
                      : SizedBox(
                        width: double.maxFinite,
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: custom.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, index) {
                            final String cat = custom[index];
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(cat),
                              trailing: IconButton(
                                tooltip: 'Delete $cat',
                                onPressed: () async {
                                  await _deleteCustomCategory(cat);
                                  if (dialogContext.mounted) {
                                    setDialogState(() {});
                                  }
                                },
                                icon: const FaIcon(
                                  FontAwesomeIcons.trashCan,
                                  size: 14,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Done'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _toggleCategory(String category, bool selected) {
    final List<String> next = List<String>.of(widget.selectedCategories);
    if (selected) {
      next.add(category);
    } else {
      next.removeWhere((c) => c.toLowerCase() == category.toLowerCase());
    }
    widget.onChanged(ContainerCategories.normalizeList(next));
  }

  @override
  Widget build(BuildContext context) {
    final List<String> customCategories = UserPreferences.customCategories;
    final List<String> options = ContainerCategories.availableCategories(
      customCategories: customCategories,
      containerCategories: widget.selectedCategories,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Categories', style: context.textTheme.labelLarge),
            if (widget.isAutoSuggested &&
                widget.selectedCategories.isNotEmpty) ...[
              const Gap(8),
              Text(
                'Suggested',
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.colorScheme.primary,
                  fontSize: 11,
                ),
              ),
            ],
            const Spacer(),
            if (customCategories.isNotEmpty)
              TextButton.icon(
                onPressed: _openManageCategoriesDialog,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: const FaIcon(FontAwesomeIcons.trashCan, size: 11),
                label: const Text('Manage'),
              ),
          ],
        ),
        const Gap(6),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final String category in options) ...[
                GestureDetector(
                  onLongPress:
                      _isCustomCategory(category)
                          ? () => _confirmDeleteCategory(category)
                          : null,
                  child: FilterChip(
                    label: Text(category),
                    selected: widget.selectedCategories.any(
                      (c) => c.toLowerCase() == category.toLowerCase(),
                    ),
                    onSelected:
                        (selected) => _toggleCategory(category, selected),
                  ),
                ),
                const Gap(6),
              ],
              ActionChip(
                avatar: const FaIcon(FontAwesomeIcons.plus, size: 12),
                label: const Text('Custom'),
                onPressed: _promptCustomCategory,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
