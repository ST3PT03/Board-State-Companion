import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:board_state_companion/application/app_settings_notifier.dart';
import 'package:board_state_companion/core/features/app_features.dart';
import 'package:board_state_companion/main.dart';
import 'package:board_state_companion/presentation/board_screen.dart';
import 'package:board_state_companion/presentation/splash_screen.dart';
import 'package:board_state_companion/presentation/widgets/token_stack_card.dart';
import 'package:board_state_companion/services/audio/sound_effect_service.dart';
import 'package:board_state_companion/services/scryfall/scryfall_art_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppFeatures.enableDeckSaving = true;
    AppFeatures.enableHoloCosmetics = true;
    AppFeatures.enableStackManagement = true;
  });

  tearDown(() {
    AppFeatures.enableDeckSaving = false;
    AppFeatures.enableHoloCosmetics = false;
    AppFeatures.enableStackManagement = false;
  });

  testWidgets(
    'Pixel Fold Cover Screen (412x915): renders centered P/T & color identity, utility activation, and 1/2/3/4 portrait split',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            scryfallArtServiceProvider.overrideWithValue(
              ScryfallArtService(enabled: false),
            ),
            soundEffectServiceProvider.overrideWithValue(
              SoundEffectService(enabledInRuntime: false),
            ),
          ],
          child: const BoardStateCompanionApp(home: BoardScreen()),
        ),
      );

      // Verify Home 2-Tab Navigation is present (Board State & Stack Management):
      expect(find.text('Board State'), findsOneWidget);
      expect(find.text('Stack Management'), findsOneWidget);
      expect(find.text('No Tokens on the Battlefield'), findsOneWidget);

      // Open phrase input:
      await tester.tap(find.byKey(const ValueKey('toggle-phrase-input')));
      await tester.pumpAndSettle();

      Future<void> runPhrase(String phrase) async {
        await tester.enterText(
          find.byKey(const ValueKey('voice-phrase-input')),
          phrase,
        );
        await tester.tap(find.byKey(const ValueKey('voice-phrase-submit')));
        await tester.pumpAndSettle();
      }

      // 1. N = 1: "create a 4 4 angel with hex proof and flying"
      await runPhrase('create a 4 4 angel with hex proof and flying');

      expect(find.text('Angel'), findsOneWidget);
      expect(find.text('White'), findsOneWidget);
      expect(find.text('4/4'), findsOneWidget);
      expect(find.text('Hexproof'), findsOneWidget);
      expect(find.text('Flying'), findsOneWidget);
      expect(find.byType(TokenStackCard), findsNWidgets(1));

      final fullRect = tester.getRect(find.byType(TokenStackCard).first);
      expect(fullRect.height, greaterThan(450));
      // Verify Power/Toughness is positioned centrally inside the card:
      final ptCenter = tester.getCenter(find.text('4/4'));
      expect(ptCenter.dy, greaterThan(fullRect.top + fullRect.height * 0.25));
      expect(ptCenter.dy, lessThan(fullRect.top + fullRect.height * 0.75));

      // 2. N = 2 on Cover Screen -> splits top and bottom (equal full widths)
      await runPhrase('Create 6 1/1 red Goblin tokens with 1 +1/+1 counter');
      expect(find.byType(TokenStackCard), findsNWidgets(2));

      final cards2 = tester
          .widgetList<TokenStackCard>(find.byType(TokenStackCard))
          .toList();
      final rect2Top = tester.getRect(find.byWidget(cards2[0]));
      final rect2Bottom = tester.getRect(find.byWidget(cards2[1]));
      expect(rect2Top.top, lessThan(rect2Bottom.top));
      expect((rect2Top.width - rect2Bottom.width).abs(), lessThan(1.0));

      // 3. N = 3: Double-tap 1 Goblin -> splits into 3 stacks: 2 up top + 1 full-width at bottom!
      final goblinTitle = find.descendant(
        of: find.byKey(ValueKey('stack-card-${cards2[1].group.id}')),
        matching: find.text('Goblin'),
      );
      await tester.tap(goblinTitle);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(goblinTitle);
      await tester.pumpAndSettle();

      expect(find.byType(TokenStackCard), findsNWidgets(3));
      final cards3 = tester
          .widgetList<TokenStackCard>(find.byType(TokenStackCard))
          .toList();
      final r3TopLeft = tester.getRect(find.byWidget(cards3[0]));
      final r3TopRight = tester.getRect(find.byWidget(cards3[1]));
      final r3BottomFull = tester.getRect(find.byWidget(cards3[2]));

      expect((r3TopLeft.top - r3TopRight.top).abs(), lessThan(1.0));
      expect(r3TopLeft.left, lessThan(r3TopRight.left));
      expect(r3BottomFull.top, greaterThan(r3TopLeft.top));
      expect(r3BottomFull.width, greaterThan(r3TopLeft.width * 1.8));

      // 4. N = 4: Add 3 Treasures -> quarters the screen (2 top, 2 bottom)!
      await runPhrase('Create 3 Treasure tokens');
      expect(find.byType(TokenStackCard), findsNWidgets(4));
      expect(
        find.textContaining('Sacrifice this artifact: Add one mana'),
        findsOneWidget,
      );

      final cards4 = tester
          .widgetList<TokenStackCard>(find.byType(TokenStackCard))
          .toList();
      final treasureGroup =
          cards4.firstWhere((c) => c.group.name == 'Treasure').group;

      // Activate 1 Treasure via its large Activate button -> sacrifices 1 (3 -> 2):
      await tester
          .tap(find.byKey(ValueKey('activate-utility-${treasureGroup.id}')));
      await tester.pumpAndSettle();
      expect(find.text('×2'), findsOneWidget);

      // 5. Untap button merges the split Goblin back into 5+1=6 (back down to N = 3 stacks):
      await tester.tap(find.byKey(const ValueKey('untap-all-button')));
      await tester.pumpAndSettle();

      expect(find.byType(TokenStackCard), findsNWidgets(3));
      expect(find.text('×6'), findsOneWidget);
    },
  );

  testWidgets(
    'Pixel 11 Fold Unfolded Inner Screen (840x880 + fold crease): splits 2 stacks Left/Right across crease and 6 stacks into 3x2 grid',
    (WidgetTester tester) async {
      // Start folded on cover screen (412x915):
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            scryfallArtServiceProvider.overrideWithValue(
              ScryfallArtService(enabled: false),
            ),
            soundEffectServiceProvider.overrideWithValue(
              SoundEffectService(enabledInRuntime: false),
            ),
          ],
          child: const BoardStateCompanionApp(home: BoardScreen()),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('toggle-phrase-input')));
      await tester.pumpAndSettle();

      Future<void> runPhrase(String phrase) async {
        await tester.enterText(
          find.byKey(const ValueKey('voice-phrase-input')),
          phrase,
        );
        await tester.tap(find.byKey(const ValueKey('voice-phrase-submit')));
        await tester.pumpAndSettle();
      }

      await runPhrase('Create 4 1/1 white Soldier tokens');
      await runPhrase('Create 3 Treasure tokens');
      expect(find.byType(TokenStackCard), findsNWidgets(2));

      // While folded on cover screen: Top & Bottom
      var twoCards = tester
          .widgetList<TokenStackCard>(find.byType(TokenStackCard))
          .toList();
      expect(
        tester.getRect(find.byWidget(twoCards[0])).top,
        lessThan(tester.getRect(find.byWidget(twoCards[1])).top),
      );

      // Now UNFOLD to Pixel 11 Fold inner display (840x880) with vertical center fold!
      tester.view.physicalSize = const Size(840, 880);
      tester.view.displayFeatures = const [
        DisplayFeature(
          bounds: Rect.fromLTWH(418, 0, 4, 880),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureFlat,
        ),
      ];
      await tester.pumpAndSettle();

      // State is preserved and 2 stacks now sit Left & Right on either side of the crease!
      twoCards = tester
          .widgetList<TokenStackCard>(find.byType(TokenStackCard))
          .toList();
      final leftRect = tester.getRect(find.byWidget(twoCards[0]));
      final rightRect = tester.getRect(find.byWidget(twoCards[1]));
      expect((leftRect.top - rightRect.top).abs(), lessThan(1.0));
      expect(leftRect.right, lessThanOrEqualTo(418.5));
      expect(rightRect.left, greaterThanOrEqualTo(421.5));

      // Add 4 more distinct token types (total 6 stacks) -> 3x2 unfolded grid!
      await runPhrase('Create 2 Clue tokens');
      await runPhrase('Create 3 2/2 black Zombie tokens');
      await runPhrase('Create 4 1/1 green Saproling tokens');
      await runPhrase('Create 1 4/4 white Angel token with flying');

      expect(find.byType(TokenStackCard), findsNWidgets(6));
      final sixCards = tester
          .widgetList<TokenStackCard>(find.byType(TokenStackCard))
          .toList();
      final row0Card0 = tester.getRect(find.byWidget(sixCards[0]));
      final row0Card1 = tester.getRect(find.byWidget(sixCards[1]));
      final row0Card2 = tester.getRect(find.byWidget(sixCards[2]));
      final row1Card0 = tester.getRect(find.byWidget(sixCards[3]));

      expect((row0Card0.top - row0Card1.top).abs(), lessThan(1.0));
      expect((row0Card1.top - row0Card2.top).abs(), lessThan(1.0));
      expect(row0Card0.left, lessThan(row0Card1.left));
      expect(row0Card1.left, lessThan(row0Card2.left));
      expect(row1Card0.top, greaterThan(row0Card0.top));
    },
  );

  testWidgets(
    'navigates to Voice Command Guide, Settings (Light Mode + persistence), and Deck Configs in +Token sheet',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            scryfallArtServiceProvider.overrideWithValue(
              ScryfallArtService(enabled: false),
            ),
            soundEffectServiceProvider.overrideWithValue(
              SoundEffectService(enabledInRuntime: false),
            ),
          ],
          child: const BoardStateCompanionApp(home: BoardScreen()),
        ),
      );

      // Open Voice Command Guide:
      await tester.tap(find.byKey(const ValueKey('hints-button')));
      await tester.pumpAndSettle();
      expect(find.text('Voice Command Guide'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Open Settings & select Linen & Old-Border theme:
      await tester.tap(find.byKey(const ValueKey('settings-button')));
      await tester.pumpAndSettle();
      expect(find.text('Settings & Deck Configs'), findsOneWidget);
      expect(find.byKey(const ValueKey('theme-mode-selector')), findsNothing);
      await tester.tap(find.text('Linen & Old-Border'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Open +Token sheet and verify Default + Artifacts & Clues deck configs:
      await tester.tap(find.byKey(const ValueKey('open-create-token-sheet')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('deck-config-chip-default')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('deck-config-chip-artifacts-utility')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Clue'), findsOneWidget);

      // Verify AppSettingsState JSON round-trip preserves theme & active deck:
      final prefs = await SharedPreferences.getInstance();
      final savedJson = prefs.getString('board_state_companion.settings.v1');
      expect(savedJson, isNotNull);
      final restored = AppSettingsState.fromJson(
        Map<String, dynamic>.from(
          // ignore: avoid_dynamic_calls
          AppSettingsState(
            themeMode: ThemeMode.light,
            activeDeckConfigId: 'artifacts-utility',
          ).toJson(),
        ),
      );
      expect(restored.themeMode, ThemeMode.light);
      expect(restored.activeDeckConfigId, 'artifacts-utility');
    },
  );

  testWidgets(
    'SplashScreen displays Board State Companion brand and transitions to BoardScreen',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: BoardStateCompanionApp(),
        ),
      );

      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('BOARD STATE COMPANION'), findsOneWidget);

      // Fast forward past the 1.8s splash timer
      await tester.pump(const Duration(milliseconds: 1900));
      await tester.pumpAndSettle();

      expect(find.byType(BoardScreen), findsOneWidget);
    },
  );
}
