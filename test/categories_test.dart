import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/models/category.dart';
import 'package:memoir/models/container.dart' as my;
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/screens/vault/widgets/containers_builder.dart';
import 'package:memoir/views/widgets/category_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ContainerCategories', () {
    test(
      'suggests categories from domains, package names, and container names',
      () {
        expect(
          ContainerCategories.suggest(name: 'GitHub', url: 'github.com'),
          'Dev',
        );
        expect(
          ContainerCategories.suggest(name: 'PayPal', url: 'paypal.com'),
          'Finance',
        );
        expect(
          ContainerCategories.suggest(name: 'Proton', url: 'proton.me'),
          'Email',
        );
        expect(
          ContainerCategories.suggest(name: 'Instagram', url: 'instagram.com'),
          'Social',
        );
        expect(
          ContainerCategories.suggest(name: 'Steam', url: 'steampowered.com'),
          'Gaming',
        );
        expect(
          ContainerCategories.suggest(name: 'Amazon', url: 'amazon.in'),
          'Shopping',
        );
        expect(
          ContainerCategories.suggest(name: 'Slack', url: 'slack.com'),
          'Work',
        );
        expect(
          ContainerCategories.suggest(
            name: 'My App',
            url: 'com.example.randomapp',
          ),
          'Apps',
        );
        expect(
          ContainerCategories.suggest(name: 'Blog', url: 'example.org'),
          'Websites',
        );
        expect(ContainerCategories.suggest(name: 'Door Code'), isEmpty);
      },
    );

    test('normalizes built-in casing and merges custom categories cleanly', () {
      expect(ContainerCategories.normalize('  finance  '), 'Finance');
      expect(ContainerCategories.normalize('Travel'), 'Travel');
      expect(ContainerCategories.normalize('   '), isEmpty);

      final List<String> merged = ContainerCategories.availableCategories(
        customCategories: ['Travel', 'dev', 'Health'],
        containerCategories: ['Health', 'Crypto'],
      );
      expect(merged.where((c) => c.toLowerCase() == 'dev').length, 1);
      expect(merged.where((c) => c == 'Health').length, 1);
      expect(merged, containsAll(['Travel', 'Health', 'Crypto']));
    });
  });

  group(
    'Container category serialization & UserPreferences custom categories',
    () {
      setUpAll(() async {
        SharedPreferences.setMockInitialValues({});
        dotenv.loadFromString(
          envString: 'SHARED_PREFERENCES_ENCRYPTION_KEY=1234567890123456',
        );
        await UserPreferences.initializeStorage();
      });

      test(
        'serializes category in Container.toJson and persists custom categories',
        () {
          final my.Container c = my.Container(
            id: 1,
            name: 'GitHub',
            password: 'pw',
            categories: ['Dev', 'Apps'],
          );
          expect(c.categories, ['Dev', 'Apps']);
          expect(c.toJson()['categories'], ['Dev', 'Apps']);
          expect(c.toJson()['category'], 'Dev');
          expect(
            ContainerCategories.decode(
              ContainerCategories.encode(['Dev', 'Apps']),
            ),
            ['Dev', 'Apps'],
          );
          expect(ContainerCategories.decode('Finance'), ['Finance']);
          expect(
            ContainerCategories.suggestList(
              name: 'GitHub',
              url: 'github.com',
              linkedSites: ['com.github.android'],
            ),
            containsAll(['Dev', 'Apps', 'Websites']),
          );

          final my.Container uncategorized = my.Container(
            id: 2,
            name: 'Misc',
            password: 'pw',
          );
          expect(uncategorized.category, isEmpty);
          expect(uncategorized.toJson()['category'], isEmpty);

          UserPreferences.customCategories = [];
          expect(UserPreferences.addCustomCategory('Travel'), 'Travel');
          expect(UserPreferences.addCustomCategory('travel'), 'Travel');
          expect(UserPreferences.addCustomCategory('Finance'), 'Finance');
          expect(UserPreferences.customCategories, ['Travel']);

          expect(UserPreferences.removeCustomCategory('travel'), isTrue);
          expect(UserPreferences.removeCustomCategory('travel'), isFalse);
          expect(UserPreferences.customCategories, isEmpty);

          UserPreferences.hiddenBuiltInCategories = [];
          expect(UserPreferences.removeCategory('gaming'), isTrue);
          expect(
            UserPreferences.activeBuiltInCategories,
            isNot(contains('Gaming')),
          );
          expect(
            ContainerCategories.suggestList(
              name: 'Steam',
              allowedCategories: UserPreferences.allActiveCategories,
            ),
            isNot(contains('Gaming')),
          );
          expect(UserPreferences.addCustomCategory('Gaming'), 'Gaming');
          expect(UserPreferences.activeBuiltInCategories, contains('Gaming'));
        },
      );
    },
  );

  group('ContainersBuilder category filter UI', () {
    testWidgets('filters displayed containers by category chip and search', (
      tester,
    ) async {
      final List<my.Container> containers = [
        my.Container(
          id: 1,
          name: 'GitHub',
          username: 'ammar',
          password: 'pw1',
          categories: ['Dev', 'Apps'],
        ),
        my.Container(
          id: 2,
          name: 'HDFC Bank',
          username: 'ammar_bank',
          password: 'pw2',
          category: 'Finance',
        ),
        my.Container(id: 3, name: 'WiFi Router', password: 'pw3'),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: darkTheme,
          home: Scaffold(
            body: ContainersBuilder(
              containers: containers,
              refreshContainers: () {},
            ),
          ),
        ),
      );

      expect(find.text('GitHub'), findsOneWidget);
      expect(find.text('HDFC Bank'), findsOneWidget);
      expect(find.text('WiFi Router'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Dev'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('GitHub'), findsOneWidget);
      expect(find.text('HDFC Bank'), findsNothing);
      expect(find.text('WiFi Router'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Apps'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('GitHub'), findsOneWidget);
      expect(find.text('HDFC Bank'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Uncategorized'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('WiFi Router'), findsOneWidget);
      expect(find.text('GitHub'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.enterText(find.byType(SearchBar), 'finance');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('HDFC Bank'), findsOneWidget);
      expect(find.text('GitHub'), findsNothing);
    });
  });

  group('CategoryPicker category deletion', () {
    testWidgets(
      'Manage dialog deletes custom and built-in categories and updates selection',
      (tester) async {
        UserPreferences.customCategories = ['Travle'];
        UserPreferences.hiddenBuiltInCategories = [];
        List<String> selected = ['Dev', 'Travle', 'Gaming'];

        await tester.pumpWidget(
          MaterialApp(
            theme: darkTheme,
            home: Scaffold(
              body: StatefulBuilder(
                builder: (_, setState) {
                  return CategoryPicker(
                    selectedCategories: selected,
                    onChanged: (next) => setState(() => selected = next),
                  );
                },
              ),
            ),
          ),
        );

        expect(find.text('Manage'), findsOneWidget);

        await tester.tap(find.text('Manage'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Manage Categories'), findsOneWidget);
        await tester.tap(find.byTooltip('Delete Gaming'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        await tester.scrollUntilVisible(
          find.byTooltip('Delete Travle'),
          150,
          scrollable: find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.tap(find.byTooltip('Delete Travle'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(UserPreferences.customCategories, isEmpty);
        expect(UserPreferences.hiddenBuiltInCategories, ['Gaming']);
        expect(selected, ['Dev']);

        await tester.tap(find.text('Done'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.widgetWithText(FilterChip, 'Travle'), findsNothing);
      },
    );
  });
}
