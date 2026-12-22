import 'package:board_state_companion/application/app_settings_notifier.dart';
import 'package:board_state_companion/application/board_notifier.dart';
import 'package:board_state_companion/core/theme/app_theme.dart';
import 'package:board_state_companion/domain/commands/board_command.dart';
import 'package:board_state_companion/domain/models/token_group.dart';
import 'package:board_state_companion/main.dart';
import 'package:board_state_companion/presentation/board_screen.dart';
import 'package:board_state_companion/presentation/settings_screen.dart';
import 'package:board_state_companion/presentation/widgets/playmat_theme_widgets.dart';
import 'package:board_state_companion/services/audio/sound_effect_service.dart';
import 'package:board_state_companion/services/scryfall/scryfall_art_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('AppThemePalette exposes all four playmat themes with correct styles', () {
    expect(AppThemePalette.values.length, 4);
    expect(
      AppThemePalette.gildedObsidian.playmatStyle,
      PlaymatStyle.neopreneBronze,
    );
    expect(
      AppThemePalette.planarDaylight.playmatStyle,
      PlaymatStyle.linenOldBorder,
    );
    expect(
      AppThemePalette.aetherpunkCyber.playmatStyle,
      PlaymatStyle.carbonMatrix,
    );
    expect(
      AppThemePalette.orbitalAlloy.playmatStyle,
      PlaymatStyle.orbitalAlloy,
    );
    expect(AppThemePalette.gildedObsidian.isDark, isTrue);
    expect(AppThemePalette.aetherpunkCyber.isDark, isTrue);
    expect(AppThemePalette.planarDaylight.isDark, isFalse);
    expect(AppThemePalette.orbitalAlloy.isDark, isFalse);
  });

  test('setThemeMode(light) preserves orbitalAlloy when already selected', () {
    final container = ProviderContainer(
      overrides: [
        appSettingsPersistenceEnabledProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(appSettingsProvider.notifier);
    notifier.setThemePalette(AppThemePalette.orbitalAlloy);
    notifier.setThemeMode(ThemeMode.light);

    expect(
      container.read(appSettingsProvider).themePalette,
      AppThemePalette.orbitalAlloy,
    );
  });

  testWidgets(
    'All 4 playmat themes can be selected in SettingsScreen and render on BoardScreen (320x568)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final container = ProviderContainer(
        overrides: [
          appSettingsPersistenceEnabledProvider.overrideWithValue(false),
          scryfallArtServiceProvider.overrideWithValue(
            ScryfallArtService(enabled: false),
          ),
          soundEffectServiceProvider.overrideWithValue(
            SoundEffectService(enabledInRuntime: false),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Add a token card so TokenCardFrameOverlay renders under every theme
      container.read(boardNotifierProvider.notifier).dispatch(
            CreateTokensCommand(
              name: 'Goblin',
              count: 3,
              isCreature: true,
              basePower: 1,
              baseToughness: 1,
              colors: const [MtgColor.red],
              keywords: const ['Haste'],
            ),
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BoardStateCompanionApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      for (final palette in AppThemePalette.values) {
        final option = find.byKey(ValueKey('theme-palette-${palette.id}'));
        await tester.ensureVisible(option);
        await tester.pumpAndSettle();
        await tester.tap(option);
        await tester.pumpAndSettle();
        expect(container.read(appSettingsProvider).themePalette, palette);
      }

      // Render BoardScreen across every palette at narrow 320x568 width
      for (final palette in AppThemePalette.values) {
        container.read(appSettingsProvider.notifier).setThemePalette(palette);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const BoardStateCompanionApp(home: BoardScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(PlaymatBackground), findsWidgets);
        expect(find.byType(TokenCardFrameOverlay), findsWidgets);
      }
    },
  );
}
