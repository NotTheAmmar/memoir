import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:memoir/models/category.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/views/screens/vault/widgets/containers_list.dart';

/// Encapsules SearchBar and ContainerList
///
/// Handles search functionality for [ContainerList]
class ContainersBuilder extends StatefulWidget {
  /// Full List of Containers
  final List<my.Container> containers;

  /// Callback to refresh the containers list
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
  /// [TextEditingController] for [SearchBar]
  ///
  /// Created primarily to clear the search query
  final TextEditingController _searchCtrl = TextEditingController();

  /// To remove focus for [SearchBar] when tapped outside
  final FocusNode _searchFocusNode = FocusNode();

  /// Currently selected category filter (`null` = All, `''` = Uncategorized)
  String? _selectedCategory;

  /// List of Containers that match with the search query and category filter
  ///
  /// Initialized in [initState]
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
        (c) => c.category.toLowerCase() == _selectedCategory!.toLowerCase(),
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

  /// Returns distinct category filter chips present in [widget.containers]
  List<String> _presentCategoryFilters() {
    final Set<String> seen = {};
    final List<String> named = [];
    bool hasUncategorized = false;

    for (final my.Container c in widget.containers) {
      if (c.category.isEmpty) {
        hasUncategorized = true;
      } else if (seen.add(c.category.toLowerCase())) {
        named.add(c.category);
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
        if (container.category.toLowerCase() !=
            _selectedCategory!.toLowerCase()) {
          return false;
        }
      }

      if (query.isEmpty) return true;
      return container.name.toLowerCase().contains(query) ||
          container.username.toLowerCase().contains(query) ||
          container.email.toLowerCase().contains(query) ||
          container.phone.toLowerCase().contains(query) ||
          container.url.toLowerCase().contains(query) ||
          container.category.toLowerCase().contains(query) ||
          container.linkedSites.any((s) => s.toLowerCase().contains(query));
    }).toList();
  }

  /// Filters Containers based on search query and selected category
  void _searchQueryListener() {
    setState(() {
      filteredContainers = _applyFilters();
    });
  }

  /// Clears the search query and refreshes filtered containers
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
          padding: const EdgeInsets.all(10),
          child: SearchBar(
            focusNode: _searchFocusNode,
            controller: _searchCtrl,
            hintText: "Search Container",
            leading: const FaIcon(FontAwesomeIcons.magnifyingGlass),
            // Removes focus when user clicks outside the search bar
            onTapOutside: (_) => _searchFocusNode.unfocus(),
            trailing: [
              if (_searchCtrl.text.isNotEmpty)
                IconButton(
                  tooltip: "Clear",
                  onPressed: _clearSearch,
                  icon: const FaIcon(FontAwesomeIcons.xmark),
                )
            ],
          ),
        ),
        if (categoryFilters.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _selectedCategory == null,
                  onSelected: (_) => setState(() {
                    _selectedCategory = null;
                    filteredContainers = _applyFilters();
                  }),
                ),
                const Gap(6),
                for (final String category in categoryFilters) ...[
                  ChoiceChip(
                    label: Text(
                      category.isEmpty
                          ? ContainerCategories.uncategorizedLabel
                          : category,
                    ),
                    selected: _selectedCategory?.toLowerCase() ==
                        category.toLowerCase(),
                    onSelected: (selected) => setState(() {
                      _selectedCategory = selected ? category : null;
                      filteredContainers = _applyFilters();
                    }),
                  ),
                  const Gap(6),
                ],
              ],
            ),
          ),
        const Gap(6),
        Expanded(
          child: ContainerList(
            containers: filteredContainers,
            refreshList: widget.refreshContainers,
          ),
        ),
      ],
    );
  }
}
