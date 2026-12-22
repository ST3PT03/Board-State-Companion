import 'dart:math' as math;

import 'package:board_state_companion/application/app_settings_notifier.dart';
import 'package:board_state_companion/application/board_notifier.dart';
import 'package:board_state_companion/application/commander_hud_notifier.dart';
import 'package:board_state_companion/application/pod_room_notifier.dart';
import 'package:board_state_companion/application/stack_manager_notifier.dart';
import 'package:board_state_companion/application/token_enhancers_notifier.dart';
import 'package:board_state_companion/core/features/app_features.dart';
import 'package:board_state_companion/domain/commands/board_command.dart';
import 'package:board_state_companion/domain/models/player_counter_type.dart';
import 'package:board_state_companion/domain/models/token_group.dart';
import 'package:board_state_companion/presentation/board_screen.dart';
import 'package:board_state_companion/presentation/widgets/commander_mini_hud.dart';
import 'package:board_state_companion/presentation/widgets/token_enhancer_sheet.dart';
import 'package:board_state_companion/presentation/widgets/token_stack_card.dart';
import 'package:board_state_companion/presentation/widgets/trigger_doubler_sheet.dart';
import 'package:board_state_companion/presentation/widgets/voice_command_bar.dart';
import 'package:board_state_companion/services/audio/sound_effect_service.dart';
import 'package:board_state_companion/services/scryfall/scryfall_art_service.dart';
import 'package:board_state_companion/services/voice/speech_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    AppFeatures.enableHoloCosmetics = false;
    AppFeatures.enableMiniHud = true;
    AppFeatures.enableTokenEnhancers = true;
  });

  group('Tabletop Settings Defaults & Persistence', () {
    test('defaults and resetToDefaults behave cleanly', () {
      final container = ProviderContainer(
        overrides: [
          appSettingsPersistenceEnabledProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      final settings = container.read(appSettingsProvider);
      expect(settings.keepScreenAwake, isTrue);
      expect(settings.hapticFeedbackEnabled, isTrue);
      expect(settings.defaultStartingLife, 40);

      final notifier = container.read(appSettingsProvider.notifier);
      notifier.setKeepScreenAwake(false);
      notifier.setHapticFeedbackEnabled(false);
      notifier.setDefaultStartingLife(20);

      final updated = container.read(appSettingsProvider);
      expect(updated.keepScreenAwake, isFalse);
      expect(updated.hapticFeedbackEnabled, isFalse);
      expect(updated.defaultStartingLife, 20);

      // CommanderHudNotifier respects defaultStartingLife on resetGame:
      container.read(commanderHudProvider.notifier).resetGame();
      expect(container.read(commanderHudProvider).life, 20);

      // resetToDefaults restores all defaults cleanly:
      notifier.resetToDefaults();
      final reset = container.read(appSettingsProvider);
      expect(reset.keepScreenAwake, isTrue);
      expect(reset.hapticFeedbackEnabled, isTrue);
      expect(reset.defaultStartingLife, 40);
    });

    testWidgets('minimised HUD bar shows all opponents health pills without overflow on 360px', (
      tester,
    ) async {
      final errors = <FlutterErrorDetails>[];
      final oldOnError = FlutterError.onError;
      FlutterError.onError = errors.add;
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;

      addTearDown(() {
        FlutterError.onError = oldOnError;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer(
        overrides: [
          appSettingsPersistenceEnabledProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      final podNotifier = container.read(podRoomProvider.notifier);
      podNotifier.addLocalOpponent(name: 'Alex');
      podNotifier.addLocalOpponent(name: 'Sam');
      podNotifier.addLocalOpponent(name: 'Jordan');

      final opps = container.read(podRoomProvider).remotePlayers;
      podNotifier.adjustOpponentLife(opps[0].id, -2); // 38
      podNotifier.adjustOpponentLife(opps[1].id, -22); // 18
      podNotifier.adjustOpponentLife(opps[2].id, -40); // 0

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: CommanderMiniHud(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      FlutterError.onError = oldOnError;
      expect(errors, isEmpty);
      expect(find.byKey(const ValueKey('expanded-hud-panel')), findsNothing);
      for (final opp in opps) {
        expect(
          find.byKey(ValueKey('hud-opponent-life-${opp.id}')),
          findsOneWidget,
        );
      }
      expect(find.text('Alex'), findsOneWidget);
      expect(find.text('38'), findsOneWidget);
      expect(find.text('Sam'), findsOneWidget);
      expect(find.text('18'), findsOneWidget);
      expect(find.text('Jordan'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(ValueKey('hud-opponent-life-${opps[2].id}')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
    });
  });

  group('Token Stack Card Double Tap', () {
    Future<BoardCommand?> pumpCardAndDoubleTap(
      WidgetTester tester,
      TokenGroup token,
    ) async {
      BoardCommand? dispatched;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 400,
                child: TokenStackCard(
                  group: token,
                  onDispatch: (cmd) => dispatched = cmd,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text(token.name), findsOneWidget);
      await tester.tap(find.text(token.name));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text(token.name));
      await tester.pumpAndSettle();
      return dispatched;
    }

    Future<BoardCommand?> pumpCardAndLongPress(
      WidgetTester tester,
      TokenGroup token,
    ) async {
      BoardCommand? dispatched;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 400,
                child: TokenStackCard(
                  group: token,
                  onDispatch: (cmd) => dispatched = cmd,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text(token.name), findsOneWidget);
      await tester.longPress(find.text(token.name));
      await tester.pumpAndSettle();
      return dispatched;
    }

    testWidgets('double tapping untapped stack taps 1 token', (tester) async {
      final token = TokenGroup(
        id: 'test-stack-1',
        name: 'Goblin',
        count: 5,
        isCreature: true,
        basePower: 1,
        baseToughness: 1,
        isTapped: false,
      );

      final dispatched = await pumpCardAndDoubleTap(tester, token);
      expect(dispatched, isA<SetTappedCommand>());
      final cmd = dispatched as SetTappedCommand;
      expect(cmd.groupId, 'test-stack-1');
      expect(cmd.isTapped, isTrue);
      expect(cmd.count, 1);
    });

    testWidgets('double tapping untapped single token taps that token', (
      tester,
    ) async {
      final token = TokenGroup(
        id: 'test-single-1',
        name: 'Soldier',
        count: 1,
        isCreature: true,
        basePower: 1,
        baseToughness: 1,
        isTapped: false,
      );

      final dispatched = await pumpCardAndDoubleTap(tester, token);
      expect(dispatched, isA<SetTappedCommand>());
      final cmd = dispatched as SetTappedCommand;
      expect(cmd.groupId, 'test-single-1');
      expect(cmd.isTapped, isTrue);
      expect(cmd.count, 1);
    });

    testWidgets('double tapping tapped single token untaps that token', (
      tester,
    ) async {
      final token = TokenGroup(
        id: 'test-single-tapped',
        name: 'Soldier',
        count: 1,
        isCreature: true,
        basePower: 1,
        baseToughness: 1,
        isTapped: true,
      );

      final dispatched = await pumpCardAndDoubleTap(tester, token);
      expect(dispatched, isA<SetTappedCommand>());
      final cmd = dispatched as SetTappedCommand;
      expect(cmd.groupId, 'test-single-tapped');
      expect(cmd.isTapped, isFalse);
      expect(cmd.count, 1);
    });

    testWidgets('double tapping tapped multi-token stack untaps 1 token', (
      tester,
    ) async {
      final token = TokenGroup(
        id: 'test-stack-tapped',
        name: 'Goblin',
        count: 5,
        isCreature: true,
        basePower: 1,
        baseToughness: 1,
        isTapped: true,
      );

      final dispatched = await pumpCardAndDoubleTap(tester, token);
      expect(dispatched, isA<SetTappedCommand>());
      final cmd = dispatched as SetTappedCommand;
      expect(cmd.groupId, 'test-stack-tapped');
      expect(cmd.isTapped, isFalse);
      expect(cmd.count, 1);
    });

    testWidgets('double tapping open card artwork away from title taps untapped token', (
      tester,
    ) async {
      final token = TokenGroup(
        id: 'test-open-art-untapped',
        name: 'Angel',
        count: 1,
        isCreature: true,
        basePower: 4,
        baseToughness: 4,
        isTapped: false,
      );

      BoardCommand? dispatched;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 400,
                child: TokenStackCard(
                  group: token,
                  onDispatch: (cmd) => dispatched = cmd,
                ),
              ),
            ),
          ),
        ),
      );

      final artSpot =
          tester.getTopLeft(find.byType(TokenStackCard)) + const Offset(220, 90);
      await tester.tapAt(artSpot);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(artSpot);
      await tester.pumpAndSettle();

      expect(dispatched, isA<SetTappedCommand>());
      final cmd = dispatched as SetTappedCommand;
      expect(cmd.groupId, 'test-open-art-untapped');
      expect(cmd.isTapped, isTrue);
      expect(cmd.count, 1);
    });

    testWidgets('double tapping open card artwork on tapped single token untaps it', (
      tester,
    ) async {
      final token = TokenGroup(
        id: 'test-open-art-tapped',
        name: 'Angel',
        count: 1,
        isCreature: true,
        basePower: 4,
        baseToughness: 4,
        isTapped: true,
      );

      BoardCommand? dispatched;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 400,
                child: TokenStackCard(
                  group: token,
                  onDispatch: (cmd) => dispatched = cmd,
                ),
              ),
            ),
          ),
        ),
      );

      final artSpot =
          tester.getTopLeft(find.byType(TokenStackCard)) + const Offset(220, 90);
      await tester.tapAt(artSpot);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(artSpot);
      await tester.pumpAndSettle();

      expect(dispatched, isA<SetTappedCommand>());
      final cmd = dispatched as SetTappedCommand;
      expect(cmd.groupId, 'test-open-art-tapped');
      expect(cmd.isTapped, isFalse);
      expect(cmd.count, 1);
    });

    testWidgets('fast double clicking Buff 1 does not trigger card double-tap', (
      tester,
    ) async {
      final token = TokenGroup(
        id: 'test-fast-buff',
        name: 'Angel',
        count: 1,
        isCreature: true,
        basePower: 4,
        baseToughness: 4,
        isTapped: false,
      );

      final dispatched = <BoardCommand>[];
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 400,
                child: TokenStackCard(
                  group: token,
                  onDispatch: dispatched.add,
                ),
              ),
            ),
          ),
        ),
      );

      final buffButton = find.byKey(const ValueKey('buff-one-test-fast-buff'));
      expect(buffButton, findsOneWidget);
      await tester.tap(buffButton);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(buffButton);
      await tester.pumpAndSettle();

      expect(dispatched, hasLength(2));
      expect(dispatched, everyElement(isA<ModifyCountersCommand>()));
    });

    test('computeTappedCardTransform keeps rotated card inside bounds at any aspect ratio', () {
      const cases = <(double w, double h)>[
        (400, 400),
        (1000, 410),
        (180, 400),
        (1200, 260),
      ];

      for (final (w, h) in cases) {
        final t = computeTappedCardTransform(w, h);
        expect(t.turns, greaterThan(0));
        expect(t.scale, inInclusiveRange(0.75, 0.94));

        final angleRad = t.turns * 2 * math.pi;
        final rotW = (w * math.cos(angleRad) + h * math.sin(angleRad)) * t.scale;
        final rotH = (w * math.sin(angleRad) + h * math.cos(angleRad)) * t.scale;

        expect(rotW, lessThanOrEqualTo(w));
        expect(rotH, lessThanOrEqualTo(h));
      }
    });

    testWidgets('long-pressing tapped stack untaps entire stack', (
      tester,
    ) async {
      final token = TokenGroup(
        id: 'test-stack-hold',
        name: 'Goblin',
        count: 5,
        isCreature: true,
        basePower: 1,
        baseToughness: 1,
        isTapped: true,
      );

      final dispatched = await pumpCardAndLongPress(tester, token);
      expect(dispatched, isA<SetTappedCommand>());
      final cmd = dispatched as SetTappedCommand;
      expect(cmd.groupId, 'test-stack-hold');
      expect(cmd.isTapped, isFalse);
      expect(cmd.count, isNull);
    });

    testWidgets('long-pressing tapped single token untaps that token', (
      tester,
    ) async {
      final token = TokenGroup(
        id: 'test-single-hold',
        name: 'Soldier',
        count: 1,
        isCreature: true,
        basePower: 1,
        baseToughness: 1,
        isTapped: true,
      );

      final dispatched = await pumpCardAndLongPress(tester, token);
      expect(dispatched, isA<SetTappedCommand>());
      final cmd = dispatched as SetTappedCommand;
      expect(cmd.groupId, 'test-single-hold');
      expect(cmd.isTapped, isFalse);
      expect(cmd.count, isNull);
    });

    testWidgets('long-pressing untapped stack taps entire stack', (tester) async {
      final token = TokenGroup(
        id: 'test-stack-untapped-hold',
        name: 'Elf',
        count: 3,
        isCreature: true,
        basePower: 1,
        baseToughness: 1,
        isTapped: false,
      );

      final dispatched = await pumpCardAndLongPress(tester, token);
      expect(dispatched, isA<SetTappedCommand>());
      final cmd = dispatched as SetTappedCommand;
      expect(cmd.groupId, 'test-stack-untapped-hold');
      expect(cmd.isTapped, isTrue);
      expect(cmd.count, isNull);
    });

    testWidgets('tapping SICK badge dispatches UpdateTokenGroupCommand clearing summoning sickness', (
      tester,
    ) async {
      final token = TokenGroup(
        id: 'test-sick-chip',
        name: 'Angel',
        count: 2,
        isCreature: true,
        basePower: 4,
        baseToughness: 4,
        hasSummoningSickness: true,
      );

      BoardCommand? dispatched;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 400,
                child: TokenStackCard(
                  group: token,
                  onDispatch: (cmd) => dispatched = cmd,
                ),
              ),
            ),
          ),
        ),
      );

      final chipFinder = find.byKey(const ValueKey('clear-sick-test-sick-chip'));
      expect(chipFinder, findsOneWidget);
      await tester.tap(chipFinder);
      await tester.pumpAndSettle();

      expect(dispatched, isA<UpdateTokenGroupCommand>());
      final cmd = dispatched as UpdateTokenGroupCommand;
      expect(cmd.groupId, 'test-sick-chip');
      expect(cmd.hasSummoningSickness, isFalse);
    });

    test('summoning sickness can be omitted on creation, cleared by Haste, and disabled globally', () {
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

      final notifier = container.read(boardNotifierProvider.notifier);

      // 1. Default creature enters sick:
      notifier.dispatch(
        CreateTokensCommand(
          name: 'Knight',
          count: 1,
          isCreature: true,
        ),
      );
      expect(
        container.read(boardNotifierProvider).tokenGroups.single.hasSummoningSickness,
        isTrue,
      );

      // 2. Granting Haste clears summoning sickness:
      final knightId = container.read(boardNotifierProvider).tokenGroups.single.id;
      notifier.dispatch(
        UpdateTokenGroupCommand(
          groupId: knightId,
          keywordsToAdd: const ['Haste'],
        ),
      );
      expect(
        container.read(boardNotifierProvider).tokenGroups.single.hasSummoningSickness,
        isFalse,
      );

      // 3. Explicit hasSummoningSickness: false enters ready:
      notifier.dispatch(
        CreateTokensCommand(
          name: 'Soldier',
          count: 2,
          isCreature: true,
          hasSummoningSickness: false,
        ),
      );
      final soldier = container
          .read(boardNotifierProvider)
          .tokenGroups
          .firstWhere((g) => g.name == 'Soldier');
      expect(soldier.hasSummoningSickness, isFalse);

      // 4. Disabling global trackSummoningSickness spawns new creatures ready:
      container
          .read(appSettingsProvider.notifier)
          .setTrackSummoningSickness(false);
      notifier.dispatch(
        CreateTokensCommand(
          name: 'Beast',
          count: 1,
          isCreature: true,
        ),
      );
      final beast = container
          .read(boardNotifierProvider)
          .tokenGroups
          .firstWhere((g) => g.name == 'Beast');
      expect(beast.hasSummoningSickness, isFalse);
    });

    testWidgets('voice activity feedback banner auto-dismisses after a few seconds', (
      tester,
    ) async {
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

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: VoiceCommandBar(onOpenManualCreate: () {}),
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('voice-feedback-banner')), findsNothing);

      container
          .read(voiceControllerProvider.notifier)
          .submitPhrase('Create 2 Goblin tokens');
      await tester.pump();

      expect(
        find.byKey(const ValueKey('voice-feedback-banner')),
        findsOneWidget,
      );
      expect(find.textContaining('Created 2x'), findsOneWidget);

      await tester.pump(VoiceController.feedbackAutoDismissDuration);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('voice-feedback-banner')), findsNothing);
    });

    testWidgets('long-holding on battlefield untaps all creatures while keeping tapped Treasures tapped', (tester) async {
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

      // Spawn a tapped Goblin creature and a tapped Treasure artifact:
      final boardNotifier = container.read(boardNotifierProvider.notifier);
      boardNotifier.dispatch(
        CreateTokensCommand(
          name: 'Goblin',
          count: 3,
          isCreature: true,
          isTapped: true,
        ),
      );
      boardNotifier.dispatch(
        CreateTokensCommand(
          name: 'Treasure',
          count: 2,
          isCreature: false,
          isTapped: true,
        ),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: BoardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Long-hold on the battlefield:
      await tester.longPress(
        find.byKey(const ValueKey('battlefield-long-press-untap')),
      );
      await tester.pumpAndSettle();

      final groups = container.read(boardNotifierProvider).tokenGroups;
      final goblin = groups.firstWhere((g) => g.name == 'Goblin');
      final treasure = groups.firstWhere((g) => g.name == 'Treasure');
      expect(goblin.isTapped, isFalse);
      expect(treasure.isTapped, isTrue);
      expect(find.text('Untapped all creatures'), findsOneWidget);
    });
  });

  group('Token Enhancers & Doubler Multipliers', () {
    test('computes correct multiplicative scaling for iconic MTG cards', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(tokenEnhancersProvider.notifier);
      expect(container.read(tokenEnhancersProvider).effectiveMultiplier, 1);
      expect(container.read(tokenEnhancersProvider).doublesCounters, isFalse);

      // 1. Parallel Lives (2x)
      notifier.toggleCard('parallel_lives');
      expect(container.read(tokenEnhancersProvider).effectiveMultiplier, 2);
      expect(container.read(tokenEnhancersProvider).summaryLabel, contains('Parallel Lives'));

      // 2. Anointed Procession (2x * 2x = 4x)
      notifier.toggleCard('anointed_procession');
      expect(container.read(tokenEnhancersProvider).effectiveMultiplier, 4);

      // 3. Doubling Season (4x * 2x = 8x, plus doubles counters)
      notifier.toggleCard('doubling_season');
      expect(container.read(tokenEnhancersProvider).effectiveMultiplier, 8);
      expect(container.read(tokenEnhancersProvider).doublesCounters, isTrue);

      // 4. Reset
      notifier.reset();
      expect(container.read(tokenEnhancersProvider).effectiveMultiplier, 1);

      // 5. Ojer Taq (3x) + Parallel Lives (2x) = 6x
      notifier.toggleCard('ojer_taq');
      notifier.toggleCard('parallel_lives');
      expect(container.read(tokenEnhancersProvider).effectiveMultiplier, 6);
      expect(container.read(tokenEnhancersProvider).calculationFormula, contains('6x'));

      // 6. All 7 Iconic Doublers active simultaneously:
      // 2 * 2 * 2 * 2 * 3 * 2 * 2 = 192x (uncapped past 16x/64x)
      for (final card in kKnownEnhancerCards) {
        if (!container.read(tokenEnhancersProvider).activeCardIds.contains(card.id)) {
          notifier.toggleCard(card.id);
        }
      }
      expect(container.read(tokenEnhancersProvider).effectiveMultiplier, 192);
      expect(container.read(tokenEnhancersProvider).calculationFormula, contains('192x'));

      // 7. Large custom multiplier presets (e.g. 256x)
      notifier.setCustomMultiplier(256);
      expect(container.read(tokenEnhancersProvider).effectiveMultiplier, 256);
    });

    test('computes Power/Toughness multipliers for Banner of Kinship, Shared Animosity, Coat of Arms, Craterhoof, and Unnatural Growth', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final merfolk = TokenGroup(
        id: 'm1',
        name: 'Merfolk',
        count: 5,
        isCreature: true,
        basePower: 1,
        baseToughness: 1,
      );
      final goblin = TokenGroup(
        id: 'g1',
        name: 'Goblin',
        count: 2,
        isCreature: true,
        basePower: 1,
        baseToughness: 1,
      );
      final treasure = TokenGroup(
        id: 't1',
        name: 'Treasure',
        count: 4,
        isCreature: false,
      );
      final board = [merfolk, goblin, treasure];

      final notifier = container.read(tokenEnhancersProvider.notifier);

      // 1. Banner of Kinship auto-selects top creature type (Merfolk, 5)
      notifier.togglePtCard('banner_of_kinship', currentGroups: board);
      var state = container.read(tokenEnhancersProvider);
      expect(state.hasActivePtModifiers, isTrue);
      expect(state.bannerChosenType, 'Merfolk');
      expect(state.bannerFellowshipCounters, 5);
      expect(state.effectivePtFor(merfolk, board), (power: 6, toughness: 6));
      expect(state.effectivePtFor(goblin, board), (power: 1, toughness: 1));
      expect(state.effectivePtFor(treasure, board), (power: 1, toughness: 1));

      // Adjust fellowship counters + switch to All Creatures:
      notifier.setBannerFellowshipCounters(7);
      state = container.read(tokenEnhancersProvider);
      expect(state.effectivePtFor(merfolk, board), (power: 8, toughness: 8));
      notifier.setBannerChosenType(null, currentGroups: board);
      state = container.read(tokenEnhancersProvider);
      expect(state.effectivePtFor(goblin, board), (power: 8, toughness: 8));

      // 2. Shared Animosity: +(N-1)/+0 for each other creature of same type
      notifier.reset();
      notifier.togglePtCard('shared_animosity', currentGroups: board);
      state = container.read(tokenEnhancersProvider);
      expect(state.effectivePtFor(merfolk, board), (power: 5, toughness: 1));
      expect(state.effectivePtFor(goblin, board), (power: 2, toughness: 1));

      // 3. Coat of Arms: +(N-1)/+(N-1)
      notifier.reset();
      notifier.togglePtCard('coat_of_arms', currentGroups: board);
      state = container.read(tokenEnhancersProvider);
      expect(state.effectivePtFor(merfolk, board), (power: 5, toughness: 5));
      expect(state.effectivePtFor(goblin, board), (power: 2, toughness: 2));

      // 4. Craterhoof Behemoth: +totalCreatures/+totalCreatures (5+2 = +7/+7)
      notifier.reset();
      notifier.togglePtCard('craterhoof_behemoth', currentGroups: board);
      state = container.read(tokenEnhancersProvider);
      expect(state.effectivePtFor(merfolk, board), (power: 8, toughness: 8));
      expect(state.effectivePtFor(goblin, board), (power: 8, toughness: 8));

      // 5. Unnatural Growth (2x P/T) stacked with Shared Animosity:
      // Merfolk: (1 + 4) * 2 = 10 power, 1 * 2 = 2 toughness -> 10/2
      notifier.reset();
      notifier.togglePtCard('shared_animosity', currentGroups: board);
      notifier.togglePtCard('unnatural_growth', currentGroups: board);
      state = container.read(tokenEnhancersProvider);
      expect(state.effectivePtFor(merfolk, board), (power: 10, toughness: 2));

      // 6. Shared Animosity "attackingOnly" only counts tapped creatures:
      notifier.reset();
      final tappedMerfolk = merfolk.copyWith(isTapped: true, count: 3);
      final untappedMerfolk = merfolk.copyWith(id: 'm2', isTapped: false, count: 2);
      final mixedBoard = [tappedMerfolk, untappedMerfolk];
      notifier.togglePtCard('shared_animosity', currentGroups: mixedBoard);
      notifier.setSharedAnimosityAttackingOnly(true);
      state = container.read(tokenEnhancersProvider);
      expect(
        state.effectivePtFor(tappedMerfolk, mixedBoard),
        (power: 3, toughness: 1),
      );
      expect(
        state.effectivePtFor(untappedMerfolk, mixedBoard),
        (power: 1, toughness: 1),
      );

      // 7. Custom Lord / Anthem (+2/+1) scoped to Merfolk:
      notifier.reset();
      notifier.setCustomAnthemBonus(power: 2, toughness: 1);
      notifier.setCustomAnthemType('Merfolk');
      state = container.read(tokenEnhancersProvider);
      expect(state.effectivePtFor(merfolk, board), (power: 3, toughness: 2));
      expect(state.effectivePtFor(goblin, board), (power: 1, toughness: 1));
    });

    test('BoardNotifier automatically multiplies created tokens when enhancer is active', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Set 4x multiplier (e.g. 2 doublers)
      container.read(tokenEnhancersProvider.notifier).setCustomMultiplier(4);
      expect(container.read(tokenEnhancersProvider).effectiveMultiplier, 4);

      // Dispatch command to create 1 Treasure:
      container.read(boardNotifierProvider.notifier).dispatch(
            CreateTokensCommand(
              name: 'Treasure',
              count: 1,
              isCreature: false,
            ),
          );

      // Should automatically have created 4 Treasures!
      final state = container.read(boardNotifierProvider);
      expect(state.tokenGroups.length, 1);
      expect(state.tokenGroups.first.name, 'Treasure');
      expect(state.tokenGroups.first.count, 4);
    });
  });

  group('Commander Mini-HUD', () {
    test('manages Life, Poison, Commander Tax, and Turn transitions', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(commanderHudProvider.notifier);
      final initial = container.read(commanderHudProvider);

      expect(initial.life, 40);
      expect(initial.poison, 0);
      expect(initial.commanderTax, 0);
      expect(initial.turn, 1);

      // Adjust life:
      notifier.adjustLife(-3);
      expect(container.read(commanderHudProvider).life, 37);

      // Poison:
      notifier.adjustPoison(2);
      expect(container.read(commanderHudProvider).poison, 2);

      // Cast Commander (+2 tax):
      notifier.castCommander();
      expect(container.read(commanderHudProvider).commanderTax, 2);

      // Next Turn:
      notifier.nextTurn();
      expect(container.read(commanderHudProvider).turn, 2);

      // Reset:
      notifier.resetGame();
      expect(container.read(commanderHudProvider).life, 40);
      expect(container.read(commanderHudProvider).poison, 0);
      expect(container.read(commanderHudProvider).commanderTax, 0);

      // Player-specific extra counters (Energy, Rad, Experience, Monarch):
      notifier.adjustCounter(PlayerCounterType.energy, 3);
      notifier.adjustCounter(PlayerCounterType.rad, 2);
      notifier.adjustCounter(PlayerCounterType.experience, 1);
      notifier.adjustCounter(PlayerCounterType.monarch, 1);

      expect(container.read(commanderHudProvider).valueOf(PlayerCounterType.energy), 3);
      expect(container.read(commanderHudProvider).valueOf(PlayerCounterType.rad), 2);
      expect(container.read(commanderHudProvider).valueOf(PlayerCounterType.experience), 1);
      expect(container.read(commanderHudProvider).valueOf(PlayerCounterType.monarch), 1);
      expect(container.read(commanderHudProvider).formattedValueOf(PlayerCounterType.monarch), 'YES');

      // Toggling player counters in AppSettingsNotifier:
      final settingsNotifier = container.read(appSettingsProvider.notifier);
      settingsNotifier.togglePlayerCounter(PlayerCounterType.experience, true);
      expect(
        container.read(appSettingsProvider).enabledPlayerCounters.contains(PlayerCounterType.experience),
        isTrue,
      );
      settingsNotifier.togglePlayerCounter(PlayerCounterType.rad, false);
      expect(
        container.read(appSettingsProvider).enabledPlayerCounters.contains(PlayerCounterType.rad),
        isFalse,
      );
    });

    testWidgets('CommanderMiniHud renders compact summary bar and opens full HUD on tap', (tester) async {
      var openedFullHud = false;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: CommanderMiniHud(
                onOpenFullHud: () => openedFullHud = true,
              ),
            ),
          ),
        ),
      );

      // Shows compact health summary bar with no inline dropdown panel:
      expect(find.text('40'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
      expect(find.byKey(const ValueKey('expanded-hud-panel')), findsNothing);
      expect(find.byKey(const ValueKey('hud-reset-button')), findsNothing);
      expect(find.byKey(const ValueKey('pod-room-toggle-button')), findsNothing);

      // Tapping anywhere on the bar invokes onOpenFullHud:
      await tester.tap(find.byKey(const ValueKey('hud-toggle-bar')));
      await tester.pumpAndSettle();
      expect(openedFullHud, isTrue);
      expect(find.byKey(const ValueKey('expanded-hud-panel')), findsNothing);
    });

    testWidgets('TokenEnhancerSheet allows toggling MTG doubler cards', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: TokenEnhancerSheet(),
            ),
          ),
        ),
      );

      expect(find.text('Token Enhancers & Doublers'), findsOneWidget);
      expect(find.text('Parallel Lives'), findsOneWidget);
      expect(find.text('Doubling Season'), findsOneWidget);
      expect(find.text('Anointed Procession'), findsOneWidget);

      // Tap Parallel Lives:
      await tester.tap(find.text('Parallel Lives'));
      await tester.pumpAndSettle();

      expect(find.text('2x'), findsWidgets);
      expect(find.text('Reset (1x)'), findsOneWidget);

      // Power / Toughness Multipliers section is visible and interactive:
      expect(find.text('POWER / TOUGHNESS MULTIPLIERS'), findsOneWidget);
      expect(find.text('Banner of Kinship'), findsOneWidget);
      expect(find.text('Shared Animosity'), findsOneWidget);

      await tester.ensureVisible(find.text('Banner of Kinship'));
      await tester.tap(find.text('Banner of Kinship'));
      await tester.pumpAndSettle();
      expect(find.text('Fellowship Counters:'), findsOneWidget);

      // Tapping Reset (1x) resets both doublers and P/T modifiers immediately:
      await tester.ensureVisible(
        find.byKey(const ValueKey('reset-enhancers-button')),
      );
      await tester.tap(find.byKey(const ValueKey('reset-enhancers-button')));
      await tester.pumpAndSettle();
      expect(find.text('Standard 1x (No doubler on board)'), findsOneWidget);
      expect(find.text('Reset (1x)'), findsNothing);
      expect(find.text('Fellowship Counters:'), findsNothing);
    });
  });

  group('Stack Management & Trigger Doublers (Ulalek / Echoes / Roaming Throne)', () {
    test('computes trigger multipliers and resolves Ulalek {C}{C} stack copies accurately', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(stackManagerProvider.notifier);

      // Toggle Ulalek + Echoes of Eternity + Roaming Throne:
      notifier.toggleTriggerDoubler('ulalek');
      notifier.toggleTriggerDoubler('echoes_of_eternity');
      notifier.toggleTriggerDoubler('roaming_throne');

      final stateWithDoublers = container.read(stackManagerProvider);
      expect(stateWithDoublers.isUlalekActive, isTrue);
      expect(stateWithDoublers.isEchoesActive, isTrue);
      // 1 base + 1 (Echoes) + 1 (Roaming Throne) = 3x triggers!
      expect(stateWithDoublers.effectiveTriggerMultiplier, 3);
      expect(stateWithDoublers.autoSpellCopiesCount, 1);

      // Cast an Eldrazi spell with a cast trigger:
      notifier.castSpellCombo(
        spellName: 'Ulamog',
        castTriggerText: 'Exile two target permanents',
      );

      final afterCast = container.read(stackManagerProvider);
      // Spells: 1 original + 1 Echoes copy = 2 total spells:
      expect(afterCast.totalSpellsOnStack, 2);
      // Top of stack is an Ulalek trigger:
      expect(afterCast.items.last.kind, StackItemKind.ulalekTrigger);

      // Verify each item has its creating engine/doubler clearly tracked in sourceEngine:
      final sources = afterCast.items.map((i) => i.sourceEngine).toSet();
      expect(sources, contains('Echoes of Eternity'));
      expect(sources, contains('Roaming Throne'));
      expect(sources, contains('Ulalek, Fused Atrocity'));
      expect(sources, contains('Original Spell'));

      // Test drag reordering (e.g. moving visual top item down):
      final topTitleBefore = afterCast.items.last.title;
      notifier.reorderVisualStack(0, 2);
      final afterReorder = container.read(stackManagerProvider);
      expect(afterReorder.items.last.title, isNot(equals(topTitleBefore)));

      // Pay {C}{C} to resolve Ulalek trigger -> copies all spells & other abilities!
      notifier.resolveUlalekCopyAll();

      final afterUlalek = container.read(stackManagerProvider);
      // Original 2 spells were copied -> now 4 spells on stack!
      expect(afterUlalek.totalSpellsOnStack, 4);
      expect(afterUlalek.resolvedCountThisTurn, 1);
      // All cloned copies explicitly cite Ulalek as their creating source:
      final clonedCopies = afterUlalek.items.where((i) => i.sourceEngine == 'Ulalek {C}{C} (Stack Copy)');
      expect(clonedCopies, isNotEmpty);
    });

    testWidgets('hides Stack Management tab when staged for future update (default)', (tester) async {
      AppFeatures.enableStackManagement = false;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsPersistenceEnabledProvider.overrideWithValue(false),
            scryfallArtServiceProvider.overrideWithValue(
              ScryfallArtService(enabled: false),
            ),
            soundEffectServiceProvider.overrideWithValue(
              SoundEffectService(enabledInRuntime: false),
            ),
          ],
          child: const MaterialApp(
            home: BoardScreen(),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('home-tab-board-state')), findsNothing);
      expect(find.byKey(const ValueKey('home-tab-stack-management')), findsNothing);
      expect(find.text('+3 Treasures'), findsOneWidget);
    });

    testWidgets('2-Tab Home switches between Board State and Stack Management while preserving state', (tester) async {
      AppFeatures.enableStackManagement = true;
      addTearDown(() => AppFeatures.enableStackManagement = false);

      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsPersistenceEnabledProvider.overrideWithValue(false),
            scryfallArtServiceProvider.overrideWithValue(
              ScryfallArtService(enabled: false),
            ),
            soundEffectServiceProvider.overrideWithValue(
              SoundEffectService(enabledInRuntime: false),
            ),
          ],
          child: const MaterialApp(
            home: BoardScreen(),
          ),
        ),
      );

      // 1. Starts on Board State tab: spawn 3 Treasures
      expect(find.byKey(const ValueKey('home-tab-board-state')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-tab-stack-management')), findsOneWidget);
      await tester.tap(find.text('+3 Treasures'));
      await tester.pumpAndSettle();
      expect(find.text('Treasure'), findsOneWidget);

      // 2. Switch to Stack Management tab:
      await tester.tap(find.byKey(const ValueKey('home-tab-stack-management')));
      await tester.pumpAndSettle();
      expect(find.text('The Stack is Clear'), findsOneWidget);

      // Open Trigger Doublers checklist and toggle Ulalek:
      await tester.tap(find.byKey(const ValueKey('open-trigger-doublers-button')));
      await tester.pumpAndSettle();
      expect(find.byType(TriggerDoublerSheet), findsOneWidget);
      final ulalekFinder = find.byKey(const ValueKey('trigger-doubler-ulalek'));
      expect(ulalekFinder, findsOneWidget);
      await tester.ensureVisible(ulalekFinder);
      await tester.tap(ulalekFinder);
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(TriggerDoublerSheet))).pop();
      await tester.pumpAndSettle();

      // Push an Eldrazi spell combo onto the stack:
      await tester.tap(find.byKey(const ValueKey('stack-add-eldrazi-combo-btn')));
      await tester.pumpAndSettle();
      expect(find.text('TOP OF STACK • RESOLVES NEXT'), findsOneWidget);
      expect(find.text('Ulalek, Fused Atrocity Trigger'), findsOneWidget);

      // 3. Switch back to Board State tab -> Treasure tokens are still there!
      await tester.tap(find.byKey(const ValueKey('home-tab-board-state')));
      await tester.pumpAndSettle();
      expect(find.text('Treasure'), findsOneWidget);

      // 4. Switch back to Stack Management tab -> Stack items are still there!
      await tester.tap(find.byKey(const ValueKey('home-tab-stack-management')));
      await tester.pumpAndSettle();
      expect(find.text('Ulalek, Fused Atrocity Trigger'), findsOneWidget);
    });
  });
}
