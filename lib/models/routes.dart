/// Contains all the named routes
abstract final class Routes {
  /// [SplashScreen] Route
  static const String splashScreen = "/splashScreen";

  /// [SetupPage] Route
  static const String setup = "/setup";

  /// [PasswordSetupPage] Route
  static const String passwordSetup = "/setup/password";

  /// [AuthenticationPage] Route
  static const String authentication = "/authentication";

  /// [VaultPage] Route
  static const String vault = "/vault";

  /// [SettingsPage] Route
  static const String settings = "/settings";

  /// [AppearanceSettings] Route
  static const String appearanceSettings = "/settings/appearance";

  /// [PasswordGenerationSettings] Route
  static const String passwordGenerationSettings =
      "/settings/passwordGeneration";

  /// [SecuritySettings] Route
  static const String securitySettings = "/settings/security";

  /// [BackupRestoreSettings] Route
  static const String backupRestoreSettings = "/settings/backupRestore";

  /// [DeveloperSettings] Route
  static const String developerSettings = "/settings/developerSettings";

  /// [AutofillSettings] Route
  static const String autofillSettings = "/settings/autofill";

  /// [QRScannerPage] Route
  static const String qrScanner = "/qrScanner";
}
