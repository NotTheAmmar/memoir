import 'package:material_ui/material_ui.dart';
import 'package:memoir/extensions.dart';

/// Wrapper for using Widgets in ModalBottomSheet
///
/// Provides Padding appropriate for using keyboard,
/// [SingleChildScrollView] for overflow handling,
/// and Column layout with [MainAxisSize.min]
class Sheet extends StatelessWidget {
  /// Children Widgets in ModalBottomSheet
  final List<Widget> children;

  const Sheet({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final EdgeInsets viewInsets = context.mediaQuery.viewInsets;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}
