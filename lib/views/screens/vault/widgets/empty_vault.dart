import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/assets.dart';

/// Displays message when vault is empty
class EmptyVault extends StatelessWidget {
  const EmptyVault({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(Assets.emptyVault, width: 140),
            const Gap(20),
            Text("Vault Empty", style: context.textTheme.titleMedium),
            const Gap(8),
            Text(
              "TAP + TO ADD YOUR FIRST CREDENTIAL",
              style: context.textTheme.labelSmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
