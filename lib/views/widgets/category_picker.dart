import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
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
    final List<String> options = ContainerCategories.availableCategories(
      customCategories: UserPreferences.customCategories,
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
          ],
        ),
        const Gap(6),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final String category in options) ...[
                FilterChip(
                  label: Text(category),
                  selected: widget.selectedCategories.any(
                    (c) => c.toLowerCase() == category.toLowerCase(),
                  ),
                  onSelected: (selected) => _toggleCategory(category, selected),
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
