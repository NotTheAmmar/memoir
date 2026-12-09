import 'package:flutter_autofill_service/flutter_autofill_service.dart';
import 'package:memoir/controllers/database.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/services/user_preferences.dart';

/// Handles Android Autofill Service integration
///
/// Bridges [flutter_autofill_service] with Memoir's encrypted vault
///
/// Provides credential matching for websites, native apps, WebViews,
/// and linked OAuth/SSO sites.
///
/// Matching priority:
/// 1. Direct URL / package name match against [my.Container.url]
/// 2. Linked site / app match against [my.Container.linkedSites]
///
/// If neither matches, no fallback datasets are returned; Android presents only
/// the "Choose another credential" option to open [PickCredentialSheet].
abstract final class AutofillHandler {
  /// Singleton autofill service instance
  static final AutofillService _service = AutofillService();

  /// Initializes the autofill handler
  ///
  /// Sets default autofill preferences with save enabled and syncs blocked targets.
  /// Should be called once in [main] after app initialization.
  static void initialize() {
    _service.hasAutofillServicesSupport.then((supported) {
      if (!supported) return;

      syncPreferences();
    });
  }

  /// Pushes current autofill preferences (including [UserPreferences.autofillBlockedTargets])
  /// to the native Android AutofillService store.
  static Future<void> syncPreferences() {
    return _service
        .setPreferences(
          AutofillPreferences(
            enableDebug: false,
            enableSaving: true,
            blockedTargets: UserPreferences.autofillBlockedTargets,
          ),
        )
        .catchError((_) {
          /* ignore plugin logging errors */
        });
  }

  /// Adds [target] (domain or Android package name) to the autofill blocklist
  /// and syncs with the native Android service.
  static Future<void> blockTarget(String target) async {
    UserPreferences.blockAutofillTarget(target);
    await syncPreferences();
  }

  /// Removes [target] from the autofill blocklist and syncs with the native service.
  static Future<void> unblockTarget(String target) async {
    UserPreferences.unblockAutofillTarget(target);
    await syncPreferences();
  }

  /// Returns `true` if any domain or package name in [metadata] is blocked.
  static bool isMetadataBlocked(AutofillMetadata? metadata) {
    if (metadata == null) return false;
    return metadata.packageNames.any(UserPreferences.isAutofillTargetBlocked) ||
        metadata.webDomains.any(
          (d) => UserPreferences.isAutofillTargetBlocked(d.domain),
        );
  }

  /// Checks whether Memoir is currently set as the system autofill provider
  static Future<AutofillServiceStatus> getStatus() {
    return _service.status;
  }

  /// Opens Android system settings to select Memoir as the autofill provider
  static Future<bool> requestSetAsAutofillService() {
    return _service.requestSetAutofillService();
  }

  /// Enables or disables the autofill service
  static Future<void> setPreferences(AutofillPreferences prefs) {
    return _service.setPreferences(prefs).catchError((_) {});
  }

  /// Exposes the current autofill metadata from the Android intent
  ///
  /// Returns `null` when the app was not launched by an autofill request.
  /// Contains [SaveInfoMetadata] when this is a save request.
  static Future<AutofillMetadata?> getMetadata() {
    return _service.autofillMetadata;
  }

  /// Extracts the primary web domain or fallback Android package name from [metadata]
  static String extractPrimaryTarget(AutofillMetadata? metadata) {
    if (metadata == null) return '';
    if (metadata.webDomains.isNotEmpty) {
      return metadata.webDomains.first.domain;
    }
    if (metadata.packageNames.isNotEmpty) {
      return metadata.packageNames.first;
    }
    return '';
  }

  /// Fills autofill credentials based on [AutofillMetadata] from Android
  ///
  /// Matches containers by direct URL, linked sites, or package name,
  /// falling back to up to 10 containers if no match is found.
  static Future<bool> fillWithMetadata(AutofillMetadata metadata) async {
    if (UserPreferences.aesKey.isEmpty || isMetadataBlocked(metadata)) {
      return _service.resultWithDatasets([]);
    }

    final List<PwDataset> datasets = await _buildMatchingDatasets(metadata);
    return _service.resultWithDatasets(datasets);
  }

  /// Handles a fill request using the current autofill metadata
  static Future<void> handleCurrentFillRequest() async {
    final AutofillMetadata? metadata = await _service.autofillMetadata;

    if (metadata == null) {
      await _service.resultWithDatasets([]);
      return;
    }

    await fillWithMetadata(metadata);
  }

  /// Returns a single user-selected [PwDataset] for an interactive `/autofill_select` request
  static Future<bool> fillSingleDataset(PwDataset dataset) {
    return _service.resultWithDataset(
      label: dataset.label,
      username: dataset.username,
      email: dataset.email,
      phone: dataset.phone,
      password: dataset.password,
    );
  }

  /// Builds prioritized [PwDataset] matches for [metadata]
  static Future<List<PwDataset>> _buildMatchingDatasets(
    AutofillMetadata metadata,
  ) async {
    final List<String> queries = [
      ...metadata.webDomains.map((d) => d.domain),
      ...metadata.packageNames,
    ];

    final matches = await SQLite.findMatchingContainers(queries);

    if (matches.direct.isNotEmpty || matches.linked.isNotEmpty) {
      return [
        ...matches.direct.map((c) => containerToDataset(c)),
        ...matches.linked.map(
          (c) => containerToDataset(c, isLinkedMatch: true),
        ),
      ];
    }

    return const [];
  }

  /// Converts a [my.Container] to a [PwDataset] for the autofill framework
  static PwDataset containerToDataset(
    my.Container container, {
    bool isLinkedMatch = false,
  }) {
    final String label =
        isLinkedMatch ? '${container.name} (Linked)' : container.name;
    return PwDataset(
      label: label,
      username: container.username,
      email: container.email,
      phone: container.phone,
      password: container.password,
    );
  }

  /// Notifies Android that no autofill data is available
  static Future<bool> noAutofillData() {
    return _service.resultWithDatasets([]);
  }

  /// Cancels any active autofill activity and finishes cleanly
  static Future<void> cancelOrFinish() async {
    try {
      await _service.cancelAutofill();
    } catch (_) {
      // Ignore errors while tearing down autofill activity
    }
  }

  /// Checks if a fill was requested automatically (non-interactively)
  static Future<bool> get fillRequestedAutomatic =>
      _service.fillRequestedAutomatic;

  /// Checks if a fill was requested interactively (user tapped "Use a different entry")
  static Future<bool> get fillRequestedInteractive =>
      _service.fillRequestedInteractive;

  /// Checks if the user tapped the direct "Generate password" autofill suggestion
  static Future<bool> get fillRequestedGenerate =>
      _service.fillRequestedGenerate;

  /// Checks if the user tapped "Never" on the system autofill save prompt
  static Future<bool> get fillRequestedNever => _service.fillRequestedNever;

  /// Notifies Android that a save operation is complete
  static Future<void> onSaveComplete() {
    return _service.onSaveComplete();
  }
}
