import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freki_hub/data.dart';
import 'package:freki_hub/design.dart';
import 'package:freki_hub/rule_language.dart';
import 'package:freki_hub/screens.dart';
import 'package:freki_hub/services.dart';
import 'package:material_ui/material_ui.dart';

class _TestTiles extends TileProvider {
  final bytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP48OHDfwAJdAPQXHvArAAAAABJRU5ErkJggg==',
  );

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(bytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'UiStyle.parse defaults unknown values to obsidian and parses all styles',
    () {
      expect(UiStyle.parse(null), UiStyle.obsidian);
      expect(UiStyle.parse(''), UiStyle.obsidian);
      expect(UiStyle.parse('   '), UiStyle.obsidian);
      expect(UiStyle.parse('unknown'), UiStyle.obsidian);
      expect(UiStyle.parse('material'), UiStyle.obsidian);
      expect(UiStyle.parse('obsidian'), UiStyle.obsidian);
      expect(UiStyle.parse('cupertino'), UiStyle.cupertino);
      expect(UiStyle.parse('atelier'), UiStyle.atelier);
      expect(UiStyle.parse('liquid_glass'), UiStyle.liquidGlass);
      expect(UiStyle.parse('LiquidGlass'), UiStyle.liquidGlass);
      expect(UiStyle.parse('  CUPERTINO  '), UiStyle.cupertino);
      expect(UiStyle.parse('Atelier'), UiStyle.atelier);
      expect(UiDensity.parse(null), UiDensity.comfortable);
      expect(UiDensity.parse('compact'), UiDensity.compact);
      expect(UiDensity.parse('comfortable'), UiDensity.comfortable);
    },
  );

  test('Design.theme returns distinct AppStyleTokens across all 8 style combinations', () {
    final themes = <(UiStyle, bool), ThemeData>{
      for (final style in UiStyle.values)
        for (final dark in [false, true])
          (style, dark): Design.theme(dark, style: style),
    };
    final tokens = themes.map(
      (key, theme) => MapEntry(key, theme.extension<AppStyleTokens>()!),
    );

    expect(tokens.length, 8);
    for (final entry in tokens.entries) {
      expect(entry.value.style, entry.key.$1);
    }

    // Radii are distinct across styles.
    expect({
      tokens[(UiStyle.obsidian, false)]!.cardRadius,
      tokens[(UiStyle.cupertino, false)]!.cardRadius,
      tokens[(UiStyle.atelier, false)]!.cardRadius,
      tokens[(UiStyle.liquidGlass, false)]!.cardRadius,
    }, hasLength(4));
    expect({
      tokens[(UiStyle.obsidian, false)]!.controlRadius,
      tokens[(UiStyle.cupertino, false)]!.controlRadius,
      tokens[(UiStyle.atelier, false)]!.controlRadius,
      tokens[(UiStyle.liquidGlass, false)]!.controlRadius,
    }, hasLength(4));
    expect(
      {
        tokens[(UiStyle.obsidian, false)]!.buttonRadius,
        tokens[(UiStyle.cupertino, false)]!.buttonRadius,
        tokens[(UiStyle.atelier, false)]!.buttonRadius,
        tokens[(UiStyle.liquidGlass, false)]!.buttonRadius,
      },
      {12.0, 14.0, 16.0},
    );
    expect(tokens[(UiStyle.obsidian, false)]!.buttonRadius, 12.0);
    expect(tokens[(UiStyle.cupertino, false)]!.buttonRadius, 14.0);
    expect(tokens[(UiStyle.liquidGlass, false)]!.buttonRadius, 16.0);
    expect(tokens[(UiStyle.atelier, false)]!.buttonRadius, 12.0);
    expect({
      tokens[(UiStyle.obsidian, false)]!.sheetRadius,
      tokens[(UiStyle.cupertino, false)]!.sheetRadius,
      tokens[(UiStyle.atelier, false)]!.sheetRadius,
      tokens[(UiStyle.liquidGlass, false)]!.sheetRadius,
    }, hasLength(4));
    expect({
      tokens[(UiStyle.obsidian, false)]!.navRadius,
      tokens[(UiStyle.cupertino, false)]!.navRadius,
      tokens[(UiStyle.atelier, false)]!.navRadius,
      tokens[(UiStyle.liquidGlass, false)]!.navRadius,
    }, hasLength(4));
    expect({
      tokens[(UiStyle.obsidian, false)]!.tileRadius,
      tokens[(UiStyle.cupertino, false)]!.tileRadius,
      tokens[(UiStyle.atelier, false)]!.tileRadius,
      tokens[(UiStyle.liquidGlass, false)]!.tileRadius,
    }, hasLength(4));

    // Glass blur and alpha are distinct across styles.
    expect({
      tokens[(UiStyle.obsidian, false)]!.glassBlur,
      tokens[(UiStyle.cupertino, false)]!.glassBlur,
      tokens[(UiStyle.atelier, false)]!.glassBlur,
      tokens[(UiStyle.liquidGlass, false)]!.glassBlur,
    }, hasLength(4));
    expect({
      tokens[(UiStyle.obsidian, false)]!.glassLightAlpha,
      tokens[(UiStyle.cupertino, false)]!.glassLightAlpha,
      tokens[(UiStyle.atelier, false)]!.glassLightAlpha,
      tokens[(UiStyle.liquidGlass, false)]!.glassLightAlpha,
    }, hasLength(4));
    expect({
      tokens[(UiStyle.obsidian, true)]!.glassDarkAlpha,
      tokens[(UiStyle.cupertino, true)]!.glassDarkAlpha,
      tokens[(UiStyle.atelier, true)]!.glassDarkAlpha,
      tokens[(UiStyle.liquidGlass, true)]!.glassDarkAlpha,
    }, hasLength(4));

    // pillNavIndicator, flatSurfaces, and glassSurfaces match style identity.
    for (final dark in [false, true]) {
      expect(tokens[(UiStyle.obsidian, dark)]!.pillNavIndicator, isFalse);
      expect(tokens[(UiStyle.cupertino, dark)]!.pillNavIndicator, isTrue);
      expect(tokens[(UiStyle.atelier, dark)]!.pillNavIndicator, isFalse);
      expect(tokens[(UiStyle.liquidGlass, dark)]!.pillNavIndicator, isTrue);

      expect(tokens[(UiStyle.obsidian, dark)]!.flatSurfaces, isFalse);
      expect(tokens[(UiStyle.cupertino, dark)]!.flatSurfaces, isFalse);
      expect(tokens[(UiStyle.atelier, dark)]!.flatSurfaces, isTrue);
      expect(tokens[(UiStyle.liquidGlass, dark)]!.glassSurfaces, isTrue);
      expect(tokens[(UiStyle.obsidian, dark)]!.glassSurfaces, isFalse);

      // Primary colors are distinct across all 4 styles in each brightness.
      expect({
        themes[(UiStyle.obsidian, dark)]!.colorScheme.primary,
        themes[(UiStyle.cupertino, dark)]!.colorScheme.primary,
        themes[(UiStyle.atelier, dark)]!.colorScheme.primary,
        themes[(UiStyle.liquidGlass, dark)]!.colorScheme.primary,
      }, hasLength(4));
    }

    // Compact density tightens spacing tokens.
    final compact = Design.theme(
      true,
      style: UiStyle.obsidian,
      density: UiDensity.compact,
    ).extension<AppStyleTokens>()!;
    final comfy = tokens[(UiStyle.obsidian, true)]!;
    expect(compact.isCompact, isTrue);
    expect(compact.pageGap, lessThan(comfy.pageGap));
    expect(compact.cardPadding, lessThan(comfy.cardPadding));
    expect(compact.sheetPadding, lessThan(comfy.sheetPadding));
    expect(compact.controlHeight, lessThan(comfy.controlHeight));

    // heroStart, heroEnd, and primary differ across all 8 combinations.
    final signatures = {
      for (final entry in themes.entries)
        (
          tokens[entry.key]!.heroStart,
          tokens[entry.key]!.heroEnd,
          entry.value.colorScheme.primary,
        ),
    };
    expect(signatures, hasLength(8));
  });

  test(
    'RuleCatalog and RuleCompiler treat settings.uiStyle as a string field',
    () {
      expect(RuleCatalog.fields, contains('settings.uiStyle'));
      expect(RuleCatalog.fieldType('settings.uiStyle'), 'string');
      expect(RuleCatalog.numericField('settings.uiStyle'), isFalse);
      expect(RuleCatalog.booleanFields, isNot(contains('settings.uiStyle')));

      expect(
        RuleCatalog.snapshot(AppData([], [], [], {}))['settings.uiStyle'],
        'obsidian',
      );
      expect(
        RuleCatalog.snapshot(
          AppData([], [], [], {'uiStyle': 'cupertino'}),
        )['settings.uiStyle'],
        'cupertino',
      );
      expect(RuleCatalog.fields, contains('settings.uiDensity'));
      expect(RuleCatalog.fieldType('settings.uiDensity'), 'string');
      expect(
        RuleCatalog.snapshot(AppData([], [], [], {}))['settings.uiDensity'],
        'comfortable',
      );
      expect(
        RuleCatalog.snapshot(
          AppData([], [], [], {'uiDensity': 'compact'}),
        )['settings.uiDensity'],
        'compact',
      );
      expect(
        RuleCatalog.snapshot(
          AppData([], [], [], {'uiStyle': 'liquid_glass'}),
        )['settings.uiStyle'],
        'liquid_glass',
      );
      expect(
        RuleCatalog.snapshot(
          AppData([], [], [], {'uiStyle': 'atelier'}),
        )['settings.uiStyle'],
        'atelier',
      );

      final program = RuleCompiler.compile(
        'target == app { if (data.get("settings.uiStyle") == "cupertino") { app.toast("Cupertino active"); } }',
      );
      expect(program['targets'], isNotEmpty);

      expect(
        () => RuleCompiler.compile(
          'target == app { if (data.get("settings.uiStyle") == true) { app.toast("Wrong type"); } }',
        ),
        throwsFormatException,
      );
      expect(
        () => RuleCompiler.compile(
          'target == app { if (data.get("settings.uiStyle") > 1) { app.toast("Wrong type"); } }',
        ),
        throwsFormatException,
      );
    },
  );

  for (final style in UiStyle.values) {
    for (final dark in [false, true]) {
      final mode = dark ? 'dark' : 'light';
      testWidgets('All 6 screens render cleanly under ${style.id} ($mode)', (
        tester,
      ) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(NativeSession.channel, (call) async {
          if (call.method == 'permissionStatus') {
            return {
              'notifications': true,
              'locationPermission': true,
              'exactAlarms': true,
              'overlayPermission': false,
            };
          }
          if (call.method == 'pendingPurchases') return '[]';
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(NativeSession.channel, null),
        );

        final now = DateTime.now();
        final today = dayKey(now);
        final data = (await tester.runAsync(() async {
          await db.pref('uiStyle', style.id);
          await db
              .into(db.sessions)
              .insert(
                Session(
                  id: 's-${style.id}-$mode',
                  kind: 'Work',
                  day: today,
                  started: now
                      .subtract(const Duration(hours: 2))
                      .millisecondsSinceEpoch,
                  ended: now
                      .subtract(const Duration(hours: 1))
                      .millisecondsSinceEpoch,
                  note: 'Style smoke session',
                ),
              );
          await db
              .into(db.entries)
              .insert(
                Entry(
                  id: 'e1-${style.id}-$mode',
                  kind: 'expense',
                  day: today,
                  amount: 1250,
                  currency: 'PHP',
                  category: 'Food',
                  method: 'Cash',
                  note: 'Lunch',
                ),
              );
          await db
              .into(db.entries)
              .insert(
                Entry(
                  id: 'e2-${style.id}-$mode',
                  kind: 'income',
                  day: today,
                  amount: 50000,
                  currency: 'PHP',
                  category: 'Salary',
                  method: 'Cash',
                  note: 'Paycheck',
                ),
              );
          return db.readAll();
        }))!;

        final screens = <String, Widget>{
          'TodayScreen': TodayScreen(data: data, clockNow: () => now),
          'BudgetScreen': BudgetScreen(data: data),
          'HistoryScreen': HistoryScreen(data: data),
          'CalendarScreen': CalendarScreen(data: data),
          'MapScreen': MapScreen(
            data: data,
            tileProvider: _TestTiles(),
            apiKey: 'test-key',
          ),
          'SettingsScreen': SettingsScreen(data: data),
        };

        for (final entry in screens.entries) {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [databaseProvider.overrideWithValue(db)],
              child: MaterialApp(
                key: ValueKey('${style.id}-$mode-${entry.key}'),
                theme: Design.theme(dark, style: style),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: true),
                  child: child!,
                ),
                home: Scaffold(body: entry.value),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          final error = tester.takeException();
          expect(
            error,
            isNull,
            reason: '${entry.key} failed under ${style.id} ($mode): $error',
          );
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(milliseconds: 50));
        }

        await tester.pump(const Duration(seconds: 1));
      });
    }
  }

  testWidgets(
    'SettingsScreen renders without overflow at 320x720 and 1.3x text scale across all styles',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(NativeSession.channel, (call) async {
        if (call.method == 'permissionStatus') {
          return {
            'notifications': false,
            'locationPermission': false,
            'exactAlarms': false,
            'overlayPermission': false,
          };
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(NativeSession.channel, null),
      );

      for (final style in UiStyle.values) {
        final data = (await tester.runAsync(() async {
          await db.pref('uiStyle', style.id);
          return db.readAll();
        }))!;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              key: ValueKey('narrow-settings-${style.id}'),
              theme: Design.theme(true, style: style),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  size: const Size(320, 720),
                  textScaler: const TextScaler.linear(1.3),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: Scaffold(body: SettingsScreen(data: data)),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.scrollUntilVisible(
          find.text('Interface & density'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          tester.takeException(),
          isNull,
          reason: 'Narrow SettingsScreen overflowed under ${style.id}',
        );
        await tester.tap(find.text('Interface & density'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          tester.takeException(),
          isNull,
          reason: 'Narrow Interface sheet overflowed under ${style.id}',
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(milliseconds: 50));
      }

      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'Selecting Cupertino and Atelier persists uiStyle and shows confirmation toast',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(NativeSession.channel, (call) async {
        if (call.method == 'permissionStatus') {
          return {
            'notifications': true,
            'locationPermission': false,
            'exactAlarms': false,
            'overlayPermission': false,
          };
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(NativeSession.channel, null),
      );

      await tester.runAsync(db.readAll);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: Consumer(
            builder: (context, ref, _) {
              final data =
                  ref.watch(dataProvider).value ?? AppData([], [], [], {});
              final style = UiStyle.parse(data.prefs['uiStyle']);
              return MaterialApp(
                theme: Design.theme(false, style: style),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: true),
                  child: child!,
                ),
                home: Scaffold(body: SettingsScreen(data: data)),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Interface & density'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Interface & density'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Interface & density'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Cupertino'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cupertino'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      expect(
        (await tester.runAsync(db.readAll))!.prefs['uiStyle'],
        'cupertino',
      );
      expect(find.text('Interface style updated'), findsOneWidget);

      await tester.tap(find.byTooltip('Dismiss message'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Atelier'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Atelier'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      expect((await tester.runAsync(db.readAll))!.prefs['uiStyle'], 'atelier');
      expect(find.text('Interface style updated'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
