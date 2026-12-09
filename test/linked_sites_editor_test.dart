import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/services/installed_apps_cache.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/sheets/container.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Valid 1x1 transparent PNG
final Uint8List _samplePng = Uint8List.fromList(<int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel installedAppsChannel = MethodChannel('installed_apps');
  int getInstalledAppsCalls = 0;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dotenv.loadFromString(
      envString: 'SHARED_PREFERENCES_ENCRYPTION_KEY=1234567890123456',
    );
    await UserPreferences.initializeStorage();
  });

  setUp(() {
    InstalledAppsCache.resetForTesting();
    getInstalledAppsCalls = 0;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(installedAppsChannel, (call) async {
          if (call.method == 'getInstalledApps') {
            getInstalledAppsCalls++;
            final Map<Object?, Object?> args =
                (call.arguments as Map<Object?, Object?>?) ?? const {};
            final bool withIcon = args['with_icon'] == true;
            return [
              {
                'name': 'Amazon Shopping',
                'package_name': 'in.amazon.mShop.android.shopping',
                'icon': withIcon ? _samplePng : Uint8List(0),
                'version_name': '1.0.0',
                'version_code': 1,
                'built_with': 'native_or_others',
                'installed_timestamp': 0,
              },
              {
                'name': 'Chrome',
                'package_name': 'com.android.chrome',
                'icon': withIcon ? _samplePng : Uint8List(0),
                'version_name': '1.0.0',
                'version_code': 1,
                'built_with': 'native_or_others',
                'installed_timestamp': 0,
              },
            ];
          }
          return null;
        });
  });

  tearDown(() {
    InstalledAppsCache.resetForTesting();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(installedAppsChannel, null);
  });

  testWidgets(
    'EditContainerSheet keeps URL intact, caches installed apps, and adds app + website',
    (tester) async {
      final container = my.Container(
        id: 1,
        name: 'Amazon',
        username: 'user',
        password: 'secret',
        url: 'amazon.in',
        faviconUrl: '',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: darkTheme,
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => ElevatedButton(
                    onPressed: () {
                      showModalBottomSheet<bool>(
                        context: context,
                        isDismissible: false,
                        isScrollControlled: true,
                        showDragHandle: true,
                        builder: (_) => ContainerSheet(container: container),
                      );
                    },
                    child: const Text('Open'),
                  ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      await tester.tap(find.byTooltip('Options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('Edit').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final addAppButton = find.text('Add App');
      expect(addAppButton, findsOneWidget);

      // First pick: select Amazon app via Add App (picker only) while keeping URL intact
      await tester.ensureVisible(addAppButton);
      await tester.tap(addAppButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // First load queries fast (without icons) then icons once (2 calls total)
      expect(getInstalledAppsCalls, 2);

      await tester.tap(find.byType(SearchBar));
      await tester.enterText(find.byType(SearchBar), 'amazon');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('Amazon Shopping'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // App pill shows resolved app name + real icon and preserves primary URL
      expect(find.text('Amazon Shopping'), findsOneWidget);
      expect(find.byType(Image), findsWidgets);
      expect(find.widgetWithText(TextFormField, 'amazon.in'), findsOneWidget);

      // Second open of AppPickerSheet: must hit cache (0 new calls)
      await tester.ensureVisible(addAppButton);
      await tester.tap(addAppButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(getInstalledAppsCalls, 2);

      await tester.tap(find.text('Chrome'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Chrome'), findsOneWidget);

      // Focus the Additional Websites field, enter another website URL, and tap +
      final siteField = find.widgetWithText(
        TextField,
        'Additional website (e.g. x.com)',
      );
      await tester.ensureVisible(siteField);
      await tester.tap(siteField);
      await tester.pump(const Duration(milliseconds: 300));

      await tester.enterText(siteField, 'amazon.com');
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byTooltip('Add linked site'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('amazon.com'), findsOneWidget);
    },
  );
}
