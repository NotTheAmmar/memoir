import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_autofill_service/flutter_autofill_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:memoir/app/app.dart';
import 'package:memoir/app/autofill_coordinator_app.dart';
import 'package:memoir/controllers/autofill_handler.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/services/local_authenticator.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/screens/error.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:secure_app_switcher/secure_app_switcher.dart';

const MethodChannel _autofillHostChannel = MethodChannel(
  'com.vaultasic.memoir/autofill_host',
);

/// Entry Point of the Application (normal launch via MainActivity)
///
/// Performs initialization tasks before launching the main vault UI.
void main() {
  WidgetsFlutterBinding.ensureInitialized();

  ErrorWidget.builder = (FlutterErrorDetails errorDetails) {
    return ErrorPage(errorDetails: errorDetails);
  };

  dotenv
      .load()
      .then((_) {
        return Future.wait([
          SQLite.initDatabase(),
          UserPreferences.initializeStorage(),
          LocalAuthenticator.initialize(),
        ]);
      })
      .then((_) async {
        await SQLite.migrateLegacyEncryptionIfNeeded();
        SecureAppSwitcher.on();
        AutofillHandler.initialize();
        runApp(const App());
      });
}

/// Dedicated Dart entry point for the cached [AutofillActivity] engine.
///
/// Initializes storage once, mounts [AutofillCoordinatorApp], processes the
/// initial intent, and handles subsequent intents via [_autofillHostChannel]
/// without cold-starting the engine again.
@pragma('vm:entry-point')
Future<void> autofillEntryPoint() async {
  WidgetsFlutterBinding.ensureInitialized();

  final ValueNotifier<AutofillOverlayState> stateNotifier = ValueNotifier(
    const AutofillIdleState(),
  );
  int requestCounter = 0;

  Future<void> processCurrentIntent() async {
    try {
      final bool isAutomatic = await AutofillHandler.fillRequestedAutomatic;
      if (isAutomatic) {
        stateNotifier.value = const AutofillIdleState();
        await AutofillHandler.handleCurrentFillRequest();
        return;
      }

      final bool isNever = await AutofillHandler.fillRequestedNever;
      final bool isGenerate = await AutofillHandler.fillRequestedGenerate;
      final bool isInteractive = await AutofillHandler.fillRequestedInteractive;
      final AutofillMetadata? metadata = await AutofillHandler.getMetadata();

      if (isNever) {
        final String target = AutofillHandler.extractPrimaryTarget(metadata);
        if (target.isNotEmpty) {
          await AutofillHandler.blockTarget(target);
        }
        stateNotifier.value = const AutofillIdleState();
        await AutofillHandler.cancelOrFinish();
        return;
      }

      if (AutofillHandler.isMetadataBlocked(metadata)) {
        stateNotifier.value = const AutofillIdleState();
        await AutofillHandler.cancelOrFinish();
        return;
      }

      if (isGenerate) {
        stateNotifier.value = AutofillGenerateState(
          requestId: ++requestCounter,
          metadata: metadata,
        );
        return;
      }

      if (isInteractive) {
        stateNotifier.value = AutofillPickState(
          requestId: ++requestCounter,
          metadata: metadata,
        );
        return;
      }

      final String capturedPassword =
          metadata?.saveInfo?.password?.trim() ?? '';
      if (metadata?.saveInfo != null && capturedPassword.isNotEmpty) {
        stateNotifier.value = AutofillSaveState(
          requestId: ++requestCounter,
          metadata: metadata!,
        );
        return;
      }

      stateNotifier.value = const AutofillIdleState();
      await AutofillHandler.cancelOrFinish();
    } catch (_) {
      stateNotifier.value = const AutofillIdleState();
      await AutofillHandler.cancelOrFinish();
    }
  }

  try {
    await dotenv.load();
    await Future.wait([
      SQLite.initDatabase(),
      UserPreferences.initializeStorage(),
    ]);
    await SQLite.migrateLegacyEncryptionIfNeeded();

    runApp(AutofillCoordinatorApp(stateNotifier: stateNotifier));

    _autofillHostChannel.setMethodCallHandler((call) async {
      if (call.method == 'processAutofillIntent') {
        await processCurrentIntent();
      }
    });
    await _autofillHostChannel.invokeMethod<void>('markReady');

    await processCurrentIntent();
  } catch (_) {
    await AutofillHandler.cancelOrFinish();
  }
}

/// Checks and requests the Storage Permission required for Export and Import of Containers.
///
/// On Android 11+ (API 30+), `MANAGE_EXTERNAL_STORAGE` is required to read and
/// write files in shared `Documents/Memoir`, while legacy `Permission.storage`
/// is deprecated and silently denied on Android 13+ (`targetSdk >= 33`). On
/// Android 10 (API 29), `manageExternalStorage` reports `restricted`, so this
/// falls back to requesting `Permission.storage`.
///
/// Returns `false` if permission is not granted or missing.
Future<bool> checkPermissions() async {
  if (!Platform.isAndroid) {
    final PermissionStatus status = await Permission.storage.request();
    return status.isGranted;
  }

  final PermissionStatus manageStatus =
      await Permission.manageExternalStorage.status;
  if (manageStatus.isGranted) return true;

  // On Android 10 (API 29), MANAGE_EXTERNAL_STORAGE is unavailable and reports
  // `restricted`, so fall back to legacy storage permissions.
  if (manageStatus.isRestricted) {
    final bool storageGranted = await Permission.storage.isGranted;
    if (storageGranted) return true;
    final PermissionStatus status = await Permission.storage.request();
    return status.isGranted;
  }

  final PermissionStatus status =
      await Permission.manageExternalStorage.request();
  return status.isGranted;
}
