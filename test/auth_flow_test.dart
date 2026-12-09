import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memoir/app/app.dart';
import 'package:memoir/services/local_authenticator.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/screens/authentication.dart';
import 'package:memoir/views/screens/splash_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel localAuthChannel = MethodChannel(
    'plugins.flutter.io/local_auth',
  );
  const MethodChannel secureSwitcherChannel = MethodChannel(
    'secure_app_switcher',
  );

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dotenv.loadFromString(
      envString: 'SHARED_PREFERENCES_ENCRYPTION_KEY=1234567890123456',
    );
    await UserPreferences.initializeStorage();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(localAuthChannel, (call) async {
          if (call.method == 'getAvailableBiometrics') {
            return <String>['strong'];
          }
          if (call.method == 'isDeviceSupported' ||
              call.method == 'deviceSupportsBiometrics') {
            return true;
          }
          if (call.method == 'authenticate') {
            return true;
          }
          return null;
        });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureSwitcherChannel, (call) async => null);

    await LocalAuthenticator.initialize();
  });

  testWidgets(
    'SplashScreen transitions cleanly to AuthenticationPage after biometric unlock',
    (tester) async {
      UserPreferences.vaultSalt = 'AAAAAAAAAAAAAAAAAAAAAA==';
      UserPreferences.masterPasswordHash =
          'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';
      UserPreferences.aesKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';
      UserPreferences.appLock = true;

      await tester.pumpWidget(const App());
      expect(find.byType(SplashScreen), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(AuthenticationPage), findsOneWidget);
      expect(find.text('Unlock Vault'), findsOneWidget);
    },
  );
}
