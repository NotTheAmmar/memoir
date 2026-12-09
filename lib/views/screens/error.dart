import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/assets.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Widget to show an Error when an exception occurs
class ErrorPage extends StatelessWidget {
  final FlutterErrorDetails errorDetails;

  const ErrorPage({super.key, required this.errorDetails});

  void _restartApp(BuildContext context) {
    context.navigator.popUntil((_) => false);
    context.navigator.pushNamed('/splashScreen');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RetroBackdrop(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(Assets.error, width: 84),
                    const Gap(16),
                    Text(
                      "Something went wrong",
                      style: context.textTheme.titleMedium,
                    ),
                    const Gap(12),
                    Text(
                      errorDetails.exceptionAsString(),
                      style: context.textTheme.bodySmall?.copyWith(
                        fontFamily: MemoirTokens.monoFont,
                        color: context.colorScheme.error,
                      ),
                      maxLines: 6,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Gap(18),
                    FilledButton(
                      onPressed: () => _restartApp(context),
                      child: const Text("Restart Memoir"),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
