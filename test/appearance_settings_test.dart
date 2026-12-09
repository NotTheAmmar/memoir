import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/screens/settings/appearance.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dotenv.loadFromString(
      envString: 'SHARED_PREFERENCES_ENCRYPTION_KEY=1234567890123456',
    );
    await UserPreferences.initializeStorage();
  });

  setUp(() {
    UserPreferences.themeMode = ThemeMode.system;
    UserPreferences.accentColor = MemoirAccent.tangerine;
    UserPreferences.backgroundEffect = MemoirBackgroundEffect.dots;
    UserPreferences.animateBackground = true;
    UserPreferences.compactVault = false;
  });

  test(
    'lightThemeFor and darkThemeFor apply fixed retro canvases and accent',
    () {
      final ThemeData light = lightThemeFor(MemoirAccent.cobalt);
      final ThemeData dark = darkThemeFor(MemoirAccent.mint);

      expect(light.scaffoldBackgroundColor, MemoirTokens.lightCanvas);
      expect(light.colorScheme.primary, MemoirAccent.cobalt.lightColor);
      expect(dark.scaffoldBackgroundColor, MemoirTokens.darkCanvas);
      expect(dark.colorScheme.primary, MemoirAccent.mint.darkColor);
    },
  );

  testWidgets(
    'AppearanceSettings updates theme, accent, texture, and density',
    (tester) async {
      int notifications = 0;
      void listener() => notifications++;
      UserPreferences.themeNotifier.addListener(listener);
      addTearDown(() => UserPreferences.themeNotifier.removeListener(listener));

      await tester.pumpWidget(
        ListenableBuilder(
          listenable: UserPreferences.themeNotifier,
          builder:
              (_, _) => MaterialApp(
                themeMode: UserPreferences.themeMode,
                theme: lightThemeFor(UserPreferences.accentColor),
                darkTheme: darkThemeFor(UserPreferences.accentColor),
                home: const AppearanceSettings(),
              ),
        ),
      );

      await tester.tap(find.text('Dark'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(UserPreferences.themeMode, ThemeMode.dark);

      await tester.tap(find.text('Cobalt Tape'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(UserPreferences.accentColor, MemoirAccent.cobalt);

      final Finder gridChip = find.text('Fine Grid');
      await tester.ensureVisible(gridChip);
      await tester.tap(gridChip);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(UserPreferences.backgroundEffect, MemoirBackgroundEffect.grid);

      final Finder animateTile = find.text('Animate Background');
      await tester.ensureVisible(animateTile);
      await tester.tap(animateTile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(UserPreferences.animateBackground, isFalse);

      final Finder compactTile = find.text('Compact Vault Rows');
      await tester.ensureVisible(compactTile);
      await tester.tap(compactTile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(UserPreferences.compactVault, isTrue);

      expect(notifications, 5);
    },
  );

  testWidgets(
    'RetroBackdrop animates all textured effects smoothly and RetroCopyButton cancels timer on dispose',
    (tester) async {
      UserPreferences.animateBackground = true;

      for (final MemoirBackgroundEffect effect in [
        MemoirBackgroundEffect.dots,
        MemoirBackgroundEffect.grid,
        MemoirBackgroundEffect.scanlines,
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: darkTheme,
            home: Scaffold(
              body: RetroBackdrop(
                effectOverride: effect,
                child: Center(child: RetroCopyButton(onCopy: () {})),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 1200));
        expect(tester.takeException(), isNull);
      }

      // Tap copy and immediately dispose without leaking a pending Timer.
      await tester.tap(find.byType(RetroCopyButton));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
