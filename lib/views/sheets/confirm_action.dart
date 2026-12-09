import 'package:material_ui/material_ui.dart';
import 'package:gap/gap.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/views/sheets/widgets/sheet.dart';

/// BottomSheet to confirm a decision
///
/// Pops `true` on confirm otherwise `false`
class ConfirmActionSheet extends StatelessWidget {
  /// Title aka action to confirm
  final String title;

  /// Subtitle, describes the result of the decision
  final String content;

  /// `No` button text
  final String declineText;

  /// `Yes` button text
  final String acceptText;

  const ConfirmActionSheet({
    super.key,
    required this.title,
    required this.content,
    required this.declineText,
    required this.acceptText,
  });

  @override
  Widget build(BuildContext context) {
    return Sheet(
      children: [
        Text(
          title,
          style: context.textTheme.titleSmall,
          textAlign: TextAlign.center,
        ),
        const Gap(10),
        Text(
          content,
          style: context.textTheme.bodyMedium?.copyWith(
            color: context.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        const Gap(20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                // Pops false to indicate No decision
                onPressed: () => context.navigator.pop(false),
                child: Text(declineText),
              ),
            ),
            const Gap(12),
            Expanded(
              child: FilledButton(
                // Pops true to indicate Yes decision
                onPressed: () => context.navigator.pop(true),
                child: Text(acceptText),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
