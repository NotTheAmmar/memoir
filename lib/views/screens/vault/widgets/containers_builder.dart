import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/category.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/views/screens/vault/widgets/containers_list.dart';

/// Encapsulates SearchBar, Category Filters, and ContainerList
class ContainersBuilder extends StatefulWidget {
  final List<my.Container> containers;
  final VoidCallback refreshContainers;

  const ContainersBuilder({
    super.key,
    required this.containers,
    required this.refreshContainers,
  });

  @override
  State<ContainersBuilder> createState() => _ContainersBuilderState();
}

class _ContainersBuilderState extends State<ContainersBuilder> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  String? _selectedCategory;
  late List<my.Container> filteredContainers;

  @override
  void initState() {
    super.initState();
    filteredContainers = _applyFilters();
    _searchCtrl.addListener(_searchQueryListener);
  }

  @override
  void didUpdateWidget(covariant ContainersBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (_selectedCategory != null) {
      final bool stillHasCategory = widget.containers.any(
        (c) => c.categories.any(
          (cat) => cat.toLowerCase() == _selectedCategory!.toLowerCase(),
        ),
      );
      if (!stillHasCategory) _selectedCategory = null;
    }

    filteredContainers = _applyFilters();
  }

  @override
  void dispose() {
    _searchCtrl.removeListener(_searchQueryListener);
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  List<String> _presentCategoryFilters() {
    final Set<String> seen = {};
    final List<String> named = [];
    bool hasUncategorized = false;

    for (final my.Container c in widget.containers) {
      if (c.categories.isEmpty) {
        hasUncategorized = true;
      } else {
        for (final String category in c.categories) {
          if (seen.add(category.toLowerCase())) {
            named.add(category);
          }
        }
      }
    }

    named.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    if (hasUncategorized && named.isNotEmpty) {
      named.add('');
    }
    return named;
  }

  List<my.Container> _applyFilters() {
    final String query = _searchCtrl.text.trim().toLowerCase();
    return widget.containers.where((container) {
      if (_selectedCategory != null) {
        if (_selectedCategory!.isEmpty) {
          if (container.categories.isNotEmpty) return false;
        } else {
          final bool hasMatch = container.categories.any(
            (cat) => cat.toLowerCase() == _selectedCategory!.toLowerCase(),
          );
          if (!hasMatch) return false;
        }
      }

      if (query.isEmpty) return true;
      return container.name.toLowerCase().contains(query) ||
          container.username.toLowerCase().contains(query) ||
          container.email.toLowerCase().contains(query) ||
          container.phone.toLowerCase().contains(query) ||
          container.url.toLowerCase().contains(query) ||
          container.categories.any((c) => c.toLowerCase().contains(query)) ||
          container.linkedSites.any((s) => s.toLowerCase().contains(query));
    }).toList();
  }

  void _searchQueryListener() {
    setState(() {
      filteredContainers = _applyFilters();
    });
  }

  void _clearSearch() {
    _searchCtrl.text = "";
    setState(() {
      filteredContainers = _applyFilters();
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<String> categoryFilters = _presentCategoryFilters();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: SearchBar(
            focusNode: _searchFocusNode,
            controller: _searchCtrl,
            hintText: "Search vault...",
            leading: Padding(
              padding: const EdgeInsets.only(left: 4),
              child: FaIcon(
                FontAwesomeIcons.magnifyingGlass,
                size: 15,
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
            onTapOutside: (_) => _searchFocusNode.unfocus(),
            trailing: [
              if (_searchCtrl.text.isNotEmpty)
                IconButton(
                  tooltip: "Clear",
                  onPressed: _clearSearch,
                  icon: const FaIcon(FontAwesomeIcons.xmark, size: 15),
                ),
            ],
          ),
        ),
        if (categoryFilters.isNotEmpty)
          SizedBox(
            height: 40,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _selectedCategory == null,
                  onSelected:
                      (_) => setState(() {
                        _selectedCategory = null;
                        filteredContainers = _applyFilters();
                      }),
                ),
                const Gap(8),
                for (final String category in categoryFilters) ...[
                  ChoiceChip(
                    label: Text(
                      category.isEmpty
                          ? ContainerCategories.uncategorizedLabel
                          : category,
                    ),
                    selected:
                        _selectedCategory?.toLowerCase() ==
                        category.toLowerCase(),
                    onSelected:
                        (selected) => setState(() {
                          _selectedCategory = selected ? category : null;
                          filteredContainers = _applyFilters();
                        }),
                  ),
                  const Gap(8),
                ],
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("VAULT ENTRIES", style: context.textTheme.labelSmall),
              Text(
                "${filteredContainers.length} ${filteredContainers.length == 1 ? 'ITEM' : 'ITEMS'}",
                style: context.textTheme.labelSmall,
              ),
            ],
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: ContainerList(
              key: ValueKey<String>(
                '${_selectedCategory ?? 'all'}_${_searchCtrl.text}_${filteredContainers.length}',
              ),
              containers: filteredContainers,
              refreshList: widget.refreshContainers,
            ),
          ),
        ),
      ],
    );
  }
}
