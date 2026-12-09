import 'dart:math' as math;

import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/assets.dart';

/// Displays an ambient levitating empty-state message when the vault has no entries.
class EmptyVault extends StatefulWidget {
  const EmptyVault({super.key});

  @override
  State<EmptyVault> createState() => _EmptyVaultState();
}

class _EmptyVaultState extends State<EmptyVault>
    with SingleTickerProviderStateMixin {
  late final AnimationController _floatCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _floatCtrl.stop();
    } else if (!_floatCtrl.isAnimating) {
      _floatCtrl.repeat();
    }
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: _floatCtrl,
              builder: (_, child) {
                final double dy =
                    math.sin(_floatCtrl.value * math.pi * 2) * 5.0;
                return Transform.translate(offset: Offset(0, dy), child: child);
              },
              child: Image.asset(Assets.emptyVault, width: 140),
            ),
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
