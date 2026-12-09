import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_autofill_service/flutter_autofill_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/sheets/generate_password.dart';
import 'package:memoir/views/sheets/pick_credential.dart';
import 'package:memoir/views/sheets/save_credential.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel autofillChannel = MethodChannel(
    'com.keevault/flutter_autofill_service',
  );

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dotenv.loadFromString(
      envString: 'SHARED_PREFERENCES_ENCRYPTION_KEY=1234567890123456',
    );
    await UserPreferences.initializeStorage();
  });

  setUp(() {
    UserPreferences.autofillBlockedTargets = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(autofillChannel, (call) async => true);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(autofillChannel, null);
  });

  group('Autofill blocklist preferences', () {
    test(
      'normalizes URLs/packages, matches subdomains, and unblocks cleanly',
      () {
        expect(
          UserPreferences.blockAutofillTarget('https://www.Duolingo.com/learn'),
          isTrue,
        );
        expect(UserPreferences.blockAutofillTarget('duolingo.com'), isFalse);
        expect(UserPreferences.blockAutofillTarget('com.duolingo'), isTrue);

        expect(
          UserPreferences.isAutofillTargetBlocked('https://app.duolingo.com'),
          isTrue,
        );
        expect(UserPreferences.isAutofillTargetBlocked('com.duolingo'), isTrue);
        expect(
          UserPreferences.isAutofillTargetBlocked('notduolingo.com'),
          isFalse,
        );

        expect(UserPreferences.unblockAutofillTarget('duolingo.com'), isTrue);
        expect(
          UserPreferences.isAutofillTargetBlocked('app.duolingo.com'),
          isFalse,
        );
        expect(UserPreferences.isAutofillTargetBlocked('com.duolingo'), isTrue);
      },
    );

    test(
      'AutofillPreferences serializes blockedTargets with safe fallback',
      () {
        final AutofillPreferences prefs = AutofillPreferences(
          enableDebug: false,
          enableSaving: true,
          blockedTargets: ['com.duolingo', 'example.com'],
        );
        final Map<String, dynamic> json = prefs.toJson();
        expect(json['blockedTargets'], ['com.duolingo', 'example.com']);

        final AutofillPreferences decoded = AutofillPreferences.fromJson(json);
        expect(decoded.blockedTargets, ['com.duolingo', 'example.com']);

        final AutofillPreferences legacyDecoded = AutofillPreferences.fromJson({
          'enableDebug': false,
        });
        expect(legacyDecoded.blockedTargets, isEmpty);
      },
    );

    test(
      'AutofillMetadata parses focused password and formKind with safe defaults',
      () {
        final AutofillMetadata signupMeta = AutofillMetadata.fromJson({
          'packageNames': ['com.android.chrome'],
          'webDomains': [
            {'scheme': 'https', 'domain': 'example.com'},
          ],
          'focusedField': 'NewPassword',
          'isPasswordFieldFocused': true,
          'formKind': 'signup',
        });
        expect(signupMeta.focusedField, 'NewPassword');
        expect(signupMeta.isPasswordFieldFocused, isTrue);
        expect(signupMeta.formKind, AutofillFormKind.signup);

        final AutofillMetadata legacyMeta = AutofillMetadata.fromJson({
          'packageNames': ['com.example.app'],
        });
        expect(legacyMeta.focusedField, isNull);
        expect(legacyMeta.isPasswordFieldFocused, isFalse);
        expect(legacyMeta.formKind, AutofillFormKind.unknown);
      },
    );
  });

  group('PickCredentialSheet password generation', () {
    testWidgets(
      'shows generator on password-focused signup and returns password-only PwDataset',
      (tester) async {
        UserPreferences.aesKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';
        PwDataset? result;

        await tester.pumpWidget(
          MaterialApp(
            theme: darkTheme,
            home: Scaffold(
              body: Builder(
                builder:
                    (context) => ElevatedButton(
                      onPressed: () async {
                        result = await showModalBottomSheet<PwDataset>(
                          context: context,
                          isScrollControlled: true,
                          builder:
                              (_) => const PickCredentialSheet(
                                currentSite: 'example.com',
                                isPasswordFieldFocused: true,
                                formKind: AutofillFormKind.signup,
                              ),
                        );
                      },
                      child: const Text('Open Picker'),
                    ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Picker'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('Generate & Fill Password'), findsOneWidget);
        await tester.tap(find.text('Generate & Fill Password'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Generated Password'), findsOneWidget);
        expect(find.text('Fill Password'), findsOneWidget);

        await tester.tap(find.text('Fill Password'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(result, isNotNull);
        expect(result!.username, isEmpty);
        expect(result!.password, isNotEmpty);
      },
    );

    testWidgets('hides password generator when non-password field is focused', (
      tester,
    ) async {
      UserPreferences.aesKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';

      await tester.pumpWidget(
        MaterialApp(
          theme: darkTheme,
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => ElevatedButton(
                    onPressed: () async {
                      await showModalBottomSheet<PwDataset>(
                        context: context,
                        isScrollControlled: true,
                        builder:
                            (_) => const PickCredentialSheet(
                              currentSite: 'example.com',
                              isPasswordFieldFocused: false,
                              formKind: AutofillFormKind.signup,
                            ),
                      );
                    },
                    child: const Text('Open Picker'),
                  ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Picker'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Generate & Fill Password'), findsNothing);
      expect(find.text('New account? Generate password'), findsNothing);
    });

    testWidgets(
      'defers generator to subtle footer link on login password fields',
      (tester) async {
        UserPreferences.aesKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';

        await tester.pumpWidget(
          MaterialApp(
            theme: darkTheme,
            home: Scaffold(
              body: Builder(
                builder:
                    (context) => ElevatedButton(
                      onPressed: () async {
                        await showModalBottomSheet<PwDataset>(
                          context: context,
                          isScrollControlled: true,
                          builder:
                              (_) => const PickCredentialSheet(
                                currentSite: 'example.com',
                                isPasswordFieldFocused: true,
                                formKind: AutofillFormKind.login,
                              ),
                        );
                      },
                      child: const Text('Open Picker'),
                    ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Picker'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('Generate & Fill Password'), findsNothing);
        expect(find.text('New account? Generate password'), findsOneWidget);

        await tester.tap(find.text('New account? Generate password'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Generated Password'), findsOneWidget);
      },
    );

    testWidgets(
      'GeneratePasswordSheet immediately shows generated password and fills on tap',
      (tester) async {
        UserPreferences.aesKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';
        PwDataset? result;

        await tester.pumpWidget(
          MaterialApp(
            theme: darkTheme,
            home: Scaffold(
              body: Builder(
                builder:
                    (context) => ElevatedButton(
                      onPressed: () async {
                        result = await showModalBottomSheet<PwDataset>(
                          context: context,
                          isScrollControlled: true,
                          builder:
                              (_) => const GeneratePasswordSheet(
                                currentSite: 'autofill.me',
                              ),
                        );
                      },
                      child: const Text('Open Generate'),
                    ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Generate'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('Generate Password'), findsOneWidget);
        expect(find.text('for autofill.me'), findsOneWidget);
        expect(find.text('Generated Password'), findsOneWidget);
        expect(find.text('Fill Password'), findsOneWidget);

        await tester.tap(find.text('Fill Password'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(result, isNotNull);
        expect(result!.username, isEmpty);
        expect(result!.password, isNotEmpty);
      },
    );
  });

  group('SaveCredentialSheet blocklist action', () {
    testWidgets('Never ask blocks target and dismisses sheet', (tester) async {
      UserPreferences.aesKey = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';
      bool? saveResult;

      await tester.pumpWidget(
        MaterialApp(
          theme: darkTheme,
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => ElevatedButton(
                    onPressed: () async {
                      saveResult = await showModalBottomSheet<bool>(
                        context: context,
                        isScrollControlled: true,
                        builder:
                            (_) => const SaveCredentialSheet(
                              initialUsername: 'ammar',
                              initialPassword: 'secret',
                              initialUrl: 'com.duolingo',
                            ),
                      );
                    },
                    child: const Text('Open Save'),
                  ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final Finder neverAskBtn = find.text('Never ask for com.duolingo');
      await tester.ensureVisible(neverAskBtn);
      await tester.tap(neverAskBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(saveResult, isFalse);
      expect(UserPreferences.isAutofillTargetBlocked('com.duolingo'), isTrue);
    });

    testWidgets(
      'selected FilterChip text stays distinct from fill in dark mode',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: darkTheme,
            home: Scaffold(
              body: Center(
                child: FilterChip(
                  label: const Text('Websites'),
                  selected: true,
                  onSelected: (_) {},
                ),
              ),
            ),
          ),
        );

        final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
          find.text('Websites'),
        );
        final Material chipMaterial = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(FilterChip),
                matching: find.byType(Material),
              )
              .first,
        );
        final Color? labelColor = paragraph.text.style?.color;
        final Color? selectedFill =
            chipMaterial.color ?? darkTheme.chipTheme.selectedColor;

        expect(labelColor, isNotNull);
        expect(selectedFill, isNotNull);
        expect(labelColor, isNot(equals(selectedFill)));
        expect(labelColor, isNot(equals(Colors.white)));
      },
    );
  });
}
