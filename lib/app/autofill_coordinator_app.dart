import 'package:material_ui/material_ui.dart';
import 'package:flutter_autofill_service/flutter_autofill_service.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/controllers/autofill_handler.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/sheets/generate_password.dart';
import 'package:memoir/views/sheets/pick_credential.dart';
import 'package:memoir/views/sheets/save_credential.dart';

/// Represents the current UI state of the cached [AutofillActivity] engine.
sealed class AutofillOverlayState {
  const AutofillOverlayState();
}

/// Headless / idle state used while `/autofill` runs or between requests.
final class AutofillIdleState extends AutofillOverlayState {
  const AutofillIdleState();
}

/// Interactive credential picker state (`/autofill_select`).
final class AutofillPickState extends AutofillOverlayState {
  final int requestId;
  final AutofillMetadata? metadata;

  const AutofillPickState({required this.requestId, this.metadata});
}

/// Direct password-generation sheet state (`/autofill_generate`).
final class AutofillGenerateState extends AutofillOverlayState {
  final int requestId;
  final AutofillMetadata? metadata;

  const AutofillGenerateState({required this.requestId, this.metadata});
}

/// Credential save prompt state (`/autofill_save`).
final class AutofillSaveState extends AutofillOverlayState {
  final int requestId;
  final AutofillMetadata metadata;

  const AutofillSaveState({required this.requestId, required this.metadata});
}

/// Single root app mounted on the cached autofill [FlutterEngine].
///
/// Renders [SizedBox.shrink] in [AutofillIdleState] so headless `/autofill`
/// incurs no UI build cost, and displays [PickCredentialSheet] or
/// [SaveCredentialSheet] over a transparent backdrop when requested.
class AutofillCoordinatorApp extends StatelessWidget {
  final ValueNotifier<AutofillOverlayState> stateNotifier;

  const AutofillCoordinatorApp({super.key, required this.stateNotifier});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AutofillOverlayState>(
      valueListenable: stateNotifier,
      builder: (_, state, _) {
        if (state is AutofillIdleState) {
          return const SizedBox.shrink();
        }

        final MemoirAccent accent = UserPreferences.accentColor;
        final String stateKey = switch (state) {
          AutofillPickState(:final requestId) => 'pick-$requestId',
          AutofillGenerateState(:final requestId) => 'generate-$requestId',
          AutofillSaveState(:final requestId) => 'save-$requestId',
          AutofillIdleState() => 'idle',
        };
        return MaterialApp(
          title: 'Memoir Autofill',
          theme: lightThemeFor(accent),
          darkTheme: darkThemeFor(accent),
          themeMode: UserPreferences.themeMode,
          home: _AutofillOverlayScreen(
            key: ValueKey(stateKey),
            overlayState: state,
            onResetIdle: () => stateNotifier.value = const AutofillIdleState(),
          ),
        );
      },
    );
  }
}

class _AutofillOverlayScreen extends StatefulWidget {
  final AutofillOverlayState overlayState;
  final VoidCallback onResetIdle;

  const _AutofillOverlayScreen({
    super.key,
    required this.overlayState,
    required this.onResetIdle,
  });

  @override
  State<_AutofillOverlayScreen> createState() => _AutofillOverlayScreenState();
}

class _AutofillOverlayScreenState extends State<_AutofillOverlayScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _presentSheet());
  }

  void _presentSheet() {
    if (!mounted) return;

    switch (widget.overlayState) {
      case AutofillIdleState():
        return;
      case AutofillPickState(:final metadata):
        final String currentSite = AutofillHandler.extractPrimaryTarget(
          metadata,
        );
        showModalBottomSheet<PwDataset>(
          context: context,
          isScrollControlled: true,
          isDismissible: true,
          enableDrag: true,
          builder:
              (_) => PickCredentialSheet(
                currentSite: currentSite,
                isPasswordFieldFocused:
                    metadata?.isPasswordFieldFocused ?? false,
                formKind: metadata?.formKind ?? AutofillFormKind.unknown,
              ),
        ).then((dataset) async {
          if (dataset != null) {
            await AutofillHandler.fillSingleDataset(dataset);
          } else {
            await AutofillHandler.cancelOrFinish();
          }
          widget.onResetIdle();
        });
      case AutofillGenerateState(:final metadata):
        final String currentSite = AutofillHandler.extractPrimaryTarget(
          metadata,
        );
        showModalBottomSheet<PwDataset>(
          context: context,
          isScrollControlled: true,
          isDismissible: true,
          enableDrag: true,
          builder: (_) => GeneratePasswordSheet(currentSite: currentSite),
        ).then((dataset) async {
          if (dataset != null) {
            await AutofillHandler.fillSingleDataset(dataset);
          } else {
            await AutofillHandler.cancelOrFinish();
          }
          widget.onResetIdle();
        });
      case AutofillSaveState(:final metadata):
        final String url = AutofillHandler.extractPrimaryTarget(metadata);
        showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          isDismissible: true,
          enableDrag: true,
          builder:
              (_) => SaveCredentialSheet(
                initialUsername: metadata.saveInfo?.username ?? '',
                initialEmail: metadata.saveInfo?.email ?? '',
                initialPhone: metadata.saveInfo?.phone ?? '',
                initialPassword: metadata.saveInfo?.password ?? '',
                initialUrl: url,
              ),
        ).then((_) async {
          await AutofillHandler.onSaveComplete();
          widget.onResetIdle();
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(backgroundColor: Colors.transparent);
  }
}
