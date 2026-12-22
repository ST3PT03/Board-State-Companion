import 'dart:typed_data';

import 'package:board_state_companion/application/app_settings_notifier.dart';
import 'package:board_state_companion/application/board_notifier.dart';
import 'package:board_state_companion/application/board_reducer.dart';
import 'package:board_state_companion/application/pod_room_notifier.dart';
import 'package:board_state_companion/application/token_enhancers_notifier.dart';
import 'package:board_state_companion/application/voice_command_parser.dart';
import 'package:board_state_companion/core/features/app_features.dart';
import 'package:board_state_companion/domain/commands/board_command.dart';
import 'package:board_state_companion/domain/models/board_state.dart';
import 'package:board_state_companion/domain/models/token_group.dart';
import 'package:board_state_companion/presentation/board_screen.dart';
import 'package:board_state_companion/presentation/commander_hud_page.dart';
import 'package:board_state_companion/presentation/hints_screen.dart';
import 'package:board_state_companion/presentation/settings_screen.dart';
import 'package:board_state_companion/presentation/splash_screen.dart';
import 'package:board_state_companion/presentation/widgets/combat_breakdown_sheet.dart';
import 'package:board_state_companion/presentation/widgets/create_token_sheet.dart';
import 'package:board_state_companion/presentation/widgets/directional_sheet.dart';
import 'package:board_state_companion/presentation/widgets/living_token_art_layer.dart';
import 'package:board_state_companion/presentation/widgets/token_enhancer_sheet.dart';
import 'package:board_state_companion/services/audio/sound_effect_service.dart';
import 'package:board_state_companion/services/scryfall/scryfall_art_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  setUp(() {
    AppFeatures.enableDeckSaving = true;
    AppFeatures.enableHoloCosmetics = false;
    AppFeatures.enableStackManagement = true;
    AppFeatures.enableMiniHud = true;
    AppFeatures.enableTokenEnhancers = true;
  });

  group('Stress: Layout & RenderFlex Overflow', () {
    Future<List<FlutterErrorDetails>> pumpWithCapturedFlutterErrors(
      WidgetTester tester, {
      required Size size,
      required Widget child,
      ProviderContainer? container,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final errors = <FlutterErrorDetails>[];
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (details) {
        errors.add(details);
      };

      try {
        final app = MaterialApp(home: child);
        await tester.pumpWidget(
          container != null
              ? UncontrolledProviderScope(container: container, child: app)
              : ProviderScope(
                  overrides: [
                    appSettingsPersistenceEnabledProvider
                        .overrideWithValue(false),
                    scryfallArtServiceProvider.overrideWithValue(
                      ScryfallArtService(enabled: false),
                    ),
                    soundEffectServiceProvider.overrideWithValue(
                      SoundEffectService(enabledInRuntime: false),
                    ),
                  ],
                  child: app,
                ),
        );
        await tester.pumpAndSettle();
      } finally {
        FlutterError.onError = oldHandler;
      }
      return errors;
    }

    testWidgets(
        'BoardScreen on 320x568 narrow phone with 6 overloaded stacks & all multipliers active',
        (tester) async {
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

      final board = container.read(boardNotifierProvider.notifier);
      final enhancers = container.read(tokenEnhancersProvider.notifier);

      for (final c in kKnownEnhancerCards) {
        enhancers.toggleCard(c.id);
      }
      for (final c in kKnownPtMultiplierCards) {
        enhancers.togglePtCard(c.id);
      }
      enhancers.setCustomAnthemBonus(power: 5, toughness: 5);

      const longKeywords = [
        'Flying',
        'Hexproof',
        'Trample',
        'Lifelink',
        'Deathtouch',
        'Vigilance',
      ];

      board.dispatch(
        CreateTokensCommand(
          name: 'Phyrexian Myr Construct Warrior',
          count: 999999,
          basePower: 4,
          baseToughness: 4,
          colors: const [MtgColor.white, MtgColor.blue, MtgColor.black],
          keywords: longKeywords,
          plusOneCounters: 99,
          isTapped: true,
        ),
      );
      board.dispatch(
        CreateTokensCommand(
          name: 'Merfolk',
          count: 150,
          basePower: 1,
          baseToughness: 1,
          colors: const [MtgColor.blue],
          keywords: const ['Hexproof', 'Islandwalk'],
        ),
      );
      board.dispatch(
        CreateTokensCommand(
          name: 'Goblin',
          count: 42,
          basePower: 1,
          baseToughness: 1,
          colors: const [MtgColor.red],
          isTapped: true,
        ),
      );
      board.dispatch(
        CreateTokensCommand(
          name: 'Treasure',
          count: 88,
          isCreature: false,
        ),
      );
      board.dispatch(
        CreateTokensCommand(
          name: 'Eldrazi Spawn',
          count: 25,
          basePower: 0,
          baseToughness: 1,
        ),
      );
      board.dispatch(
        CreateTokensCommand(
          name: 'Angel',
          count: 12,
          basePower: 4,
          baseToughness: 4,
          colors: const [MtgColor.white],
          keywords: const ['Flying', 'Vigilance'],
        ),
      );

      final errors = await pumpWithCapturedFlutterErrors(
        tester,
        size: const Size(320, 568),
        container: container,
        child: const BoardScreen(),
      );

      expect(
        errors,
        isEmpty,
        reason: errors.map((e) => e.exceptionAsString()).join('\n---\n'),
      );
    });

    testWidgets(
        'BoardScreen on 360x640 phone with overloaded stacks & all multipliers active',
        (tester) async {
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

      final board = container.read(boardNotifierProvider.notifier);
      final enhancers = container.read(tokenEnhancersProvider.notifier);
      for (final c in kKnownPtMultiplierCards) {
        enhancers.togglePtCard(c.id);
      }

      for (var i = 0; i < 6; i++) {
        board.dispatch(
          CreateTokensCommand(
            name: 'Phyrexian Myr Construct Warrior $i',
            count: 500,
            basePower: 3,
            baseToughness: 3,
            keywords: const ['Flying', 'Trample', 'Lifelink', 'Menace'],
            plusOneCounters: 12,
            isTapped: i.isEven,
          ),
        );
      }

      final errors = await pumpWithCapturedFlutterErrors(
        tester,
        size: const Size(360, 640),
        container: container,
        child: const BoardScreen(),
      );

      expect(
        errors,
        isEmpty,
        reason: errors.map((e) => e.exceptionAsString()).join('\n---\n'),
      );
    });

    testWidgets(
        'TokenEnhancerSheet on 320x568 with Banner, Shared Animosity, Custom Anthem & 6 creature types',
        (tester) async {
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

      final board = container.read(boardNotifierProvider.notifier);
      for (final typeName in [
        'Merfolk',
        'Goblin',
        'Soldier',
        'Zombie',
        'Saproling',
        'Phyrexian Myr Construct',
      ]) {
        board.dispatch(CreateTokensCommand(name: typeName, count: 10));
      }

      final enhancers = container.read(tokenEnhancersProvider.notifier);
      enhancers.togglePtCard(
        'banner_of_kinship',
        currentGroups: container.read(boardNotifierProvider).tokenGroups,
      );
      enhancers.togglePtCard(
        'shared_animosity',
        currentGroups: container.read(boardNotifierProvider).tokenGroups,
      );
      enhancers.setCustomAnthemBonus(power: 3, toughness: 3);

      final errors = await pumpWithCapturedFlutterErrors(
        tester,
        size: const Size(320, 568),
        container: container,
        child: const Scaffold(body: TokenEnhancerSheet()),
      );

      expect(
        errors,
        isEmpty,
        reason: errors.map((e) => e.exceptionAsString()).join('\n---\n'),
      );
    });

    testWidgets(
        'SettingsScreen on 320x568 with multiple custom voice aliases',
        (tester) async {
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

      final settings = container.read(appSettingsProvider.notifier);
      settings.setCustomVoiceAlias('myrtle', 'Merfolk');
      settings.setCustomVoiceAlias('long misheard phrase here', 'Phyrexian');
      settings.setCustomVoiceAlias('norfolk', 'Merfolk');

      final errors = await pumpWithCapturedFlutterErrors(
        tester,
        size: const Size(320, 568),
        container: container,
        child: const SettingsScreen(),
      );

      expect(
        errors,
        isEmpty,
        reason: errors.map((e) => e.exceptionAsString()).join('\n---\n'),
      );
    });
  });

  group('Stress: Extreme Math & Reducer Edge Cases', () {
    test('all 7 token doublers (192x) + CreateTokensCommand(count: 10000)', () {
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

      final enhancers = container.read(tokenEnhancersProvider.notifier);
      for (final c in kKnownEnhancerCards) {
        enhancers.toggleCard(c.id);
      }
      expect(container.read(tokenEnhancersProvider).effectiveMultiplier, 192);

      container.read(boardNotifierProvider.notifier).dispatch(
            CreateTokensCommand(name: 'Merfolk', count: 1000),
          );
      expect(
        container.read(boardNotifierProvider).totalTokenCount,
        192000,
      );

      container.read(boardNotifierProvider.notifier).dispatch(
            CreateTokensCommand(name: 'Merfolk', count: 10000),
          );
      expect(
        container.read(boardNotifierProvider).totalTokenCount,
        kMaxTokenStackCount,
      );
    });

    test('CreateTokensCommand with count: 0 and count: -5', () {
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

      final board = container.read(boardNotifierProvider.notifier);
      expect(
        () => board.dispatch(CreateTokensCommand(name: 'Goblin', count: 0)),
        returnsNormally,
      );
      expect(
        () => board.dispatch(CreateTokensCommand(name: 'Goblin', count: -5)),
        returnsNormally,
      );
    });

    test('ModifyCountersCommand(delta: -100) removes 1/1 creature cleanly', () {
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

      final board = container.read(boardNotifierProvider.notifier);
      board.dispatch(CreateTokensCommand(name: 'Goblin', count: 5));
      board.dispatch(ModifyCountersCommand(tokenName: 'Goblin', delta: -100));

      expect(container.read(boardNotifierProvider).tokenGroups, isEmpty);
    });

    test('Unnatural Growth with -1/-1 counters on a 1/1 creature', () {
      final container = ProviderContainer(
        overrides: [
          appSettingsPersistenceEnabledProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      final enhancers = container.read(tokenEnhancersProvider.notifier);
      enhancers.togglePtCard('unnatural_growth');
      final group = TokenGroup(
        id: 'g1',
        name: 'Goblin',
        basePower: 1,
        baseToughness: 1,
        plusOneCounters: -1,
      );
      final pt = container
          .read(tokenEnhancersProvider)
          .effectivePtFor(group, [group]);
      expect(pt.power, 0);
      expect(pt.toughness, 0);
    });

    test('rapid 50-command dispatch + 35 undo calls + UntapAll consolidation', () {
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

      final board = container.read(boardNotifierProvider.notifier);
      for (var i = 0; i < 50; i++) {
        board.dispatch(
          CreateTokensCommand(
            name: 'Merfolk',
            count: 1,
            isTapped: i.isEven,
          ),
        );
      }
      expect(container.read(boardNotifierProvider).totalTokenCount, 50);

      board.dispatch(UntapAllCommand());
      final consolidated = container.read(boardNotifierProvider);
      expect(consolidated.tokenGroups.length, 1);
      expect(consolidated.tokenGroups.single.hasSummoningSickness, isFalse);
      expect(consolidated.tokenGroups.single.isTapped, isFalse);

      var undoneCount = 0;
      for (var i = 0; i < 35; i++) {
        if (board.undo()) undoneCount++;
      }
      expect(undoneCount, 30); // _maxUndoHistory == 30
    });
  });

  group('Stress: Adversarial Voice Parser Inputs', () {
    test('handles empty, punctuation-only, zero, huge numbers, and ambiguous phrases', () {
      expect(parseVoiceCommand(''), isNull);
      expect(parseVoiceCommand('...'), isNull);
      expect(parseVoiceCommand('---'), isNull);
      expect(parseVoiceCommand("'s"), isNull);

      expect(parseVoiceCommand('create 0 goblins'), isNotNull);
      expect(parseVoiceCommand('remove 0 goblins'), isNull);
      expect(parseVoiceCommand('tap 0 goblins'), isNull);
      expect(
        parseVoiceCommand('create 999999999999999999999999 goblins'),
        isNull,
      );

      expect(parseVoiceEnhancerToggle('turn on'), isNull);
      expect(parseVoiceEnhancerToggle('turn off'), isNull);
      expect(parseVoiceEnhancerToggle('enable banner')?.cardId, 'banner_of_kinship');
      expect(parseVoiceEnhancerToggle('disable banner')?.enable, isFalse);

      // Should not mistake "Parallel Lives" for a token creature buff:
      final cmd = parseVoiceCommand('add 2 +1/+1 counters to Parallel Lives');
      expect(cmd, isA<ModifyCountersCommand>());

      // Custom alias with regex metacharacters:
      final regexAlias = parseVoiceCommand(
        'create 3 a+b(c)',
        customAliases: const {'a+b(c)': 'Merfolk'},
      );
      expect(regexAlias, isA<CreateTokensCommand>());
      expect((regexAlias as CreateTokensCommand).name, 'Merfolk');
    });
  });

  group('Stress: Corrupt / Partial Persistence JSON', () {
    test('handles empty/partial/invalid JSON payloads safely', () {
      final board = BoardState.fromJson(const {});
      expect(board.playerId, 'local-player-1');
      expect(board.tokenGroups, isEmpty);

      final enhancers = TokenEnhancersState.fromJson(const {});
      expect(enhancers.effectiveMultiplier, 1);
      expect(enhancers.hasActivePtModifiers, isFalse);

      final settings = AppSettingsState.fromJson({
        'customVoiceAliases': {'': 'bad', 'ok': 123, 'myrtle': 'Merfolk'},
      });
      expect(settings.customVoiceAliases, {'myrtle': 'Merfolk'});

      expect(
        () => TokenGroup.fromJson({
          'id': 'x',
          'name': 'Goblin',
          'count': -5,
        }),
        returnsNormally,
      );
    });
  });

  group('Tabletop Upgrades: Combat Breakdown, Reorder, Offline Art, Splash & Guide', () {
    test('computeCombatDamageSummary tracks Attacking, Flying, Trample, Lifelink & Double Strike', () {
      final angel = TokenGroup(
        id: 'a1',
        name: 'Angel',
        count: 2,
        basePower: 4,
        baseToughness: 4,
        keywords: const ['Flying', 'Lifelink'],
        isTapped: true,
      );
      final beast = TokenGroup(
        id: 'b1',
        name: 'Beast',
        count: 3,
        basePower: 3,
        baseToughness: 3,
        keywords: const ['Trample', 'Double Strike'],
        isTapped: false,
      );
      final enhancers = const TokenEnhancersState(
        customPowerBonus: 1,
        customToughnessBonus: 1,
      );

      final summary = computeCombatDamageSummary([angel, beast], enhancers);
      // Angel: 2 * (4+1) = 10 dmg (Tapped/Attacking, Flying, Lifelink)
      // Beast: 3 * (3+1) * 2 (Double Strike) = 24 dmg (Ready, Trample, Double Strike)
      expect(summary.totalPower, 34);
      expect(summary.attackingPower, 10);
      expect(summary.readyPower, 24);
      expect(summary.keywordPower['Flying'], 10);
      expect(summary.keywordPower['Lifelink'], 10);
      expect(summary.keywordPower['Trample'], 24);
      expect(summary.keywordPower['Double Strike'], 24);
    });

    test('BoardNotifier.reorderGroups reorders stacks deterministically', () {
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
      notifier.dispatch(CreateTokensCommand(name: 'Merfolk', count: 1));
      notifier.dispatch(CreateTokensCommand(name: 'Goblin', count: 1));
      notifier.dispatch(CreateTokensCommand(name: 'Angel', count: 1));

      notifier.reorderGroups(0, 3); // move Merfolk to end
      final names = container
          .read(boardNotifierProvider)
          .tokenGroups
          .map((g) => g.name)
          .toList();
      expect(names, ['Goblin', 'Angel', 'Merfolk']);
    });

    test('ScryfallArtService downloads and caches preferred variant bytes offline', () async {
      final fakeBytes = Uint8List.fromList([137, 80, 78, 71, 1, 2, 3, 4]);
      final client = MockClient((request) async {
        if (request.url.host == 'cards.scryfall.io') {
          return http.Response.bytes(fakeBytes, 200);
        }
        return http.Response('not found', 404);
      });

      final service = ScryfallArtService(
        client: client,
        enabled: true,
        minRequestSpacing: Duration.zero,
      );
      addTearDown(service.dispose);

      const url = 'https://cards.scryfall.io/art_crop/front/merfolk-ixalan.jpg';
      final ok = await service.downloadAndCacheVariant(
        tokenName: 'Merfolk',
        imageUrl: url,
      );
      expect(ok, isTrue);
      expect(service.cachedImageCount, 1);
      expect(service.peekCachedBytes(url), fakeBytes);

      final merfolk = TokenGroup(id: 'm1', name: 'Merfolk');
      expect(service.peekCached(merfolk), url);
    });

    testWidgets('SplashScreen and HintsScreen render cleanly on 320x568 without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final errors = <FlutterErrorDetails>[];
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (details) => errors.add(details);

      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appSettingsPersistenceEnabledProvider.overrideWithValue(false),
            ],
            child: const MaterialApp(
              home: SplashScreen(duration: Duration(hours: 1)),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appSettingsPersistenceEnabledProvider.overrideWithValue(false),
            ],
            child: const MaterialApp(home: HintsScreen()),
          ),
        );
        await tester.pumpAndSettle();
      } finally {
        FlutterError.onError = oldHandler;
      }

      expect(errors, isEmpty);
      expect(find.text('Touch & Swipe Gestures'), findsOneWidget);
      expect(find.text('Voice Command Guide'), findsOneWidget);
    });

    test('resolveParticleTheme maps creature types and colors accurately', () {
      expect(
        resolveParticleTheme(
          TokenGroup(id: '1', name: 'Merfolk', colors: const [MtgColor.blue]),
        ),
        TokenParticleTheme.waterBubbles,
      );
      expect(
        resolveParticleTheme(
          TokenGroup(id: '2', name: 'Goblin', colors: const [MtgColor.red]),
        ),
        TokenParticleTheme.fireEmbers,
      );
      expect(
        resolveParticleTheme(
          TokenGroup(id: '3', name: 'Angel', colors: const [MtgColor.white]),
        ),
        TokenParticleTheme.goldenMotes,
      );
      expect(
        resolveParticleTheme(
          TokenGroup(id: '4', name: 'Treasure', isCreature: false),
        ),
        TokenParticleTheme.goldenMotes,
      );
      expect(
        resolveParticleTheme(
          TokenGroup(id: '5', name: 'Saproling', colors: const [MtgColor.green]),
        ),
        TokenParticleTheme.forestSpores,
      );
      expect(
        resolveParticleTheme(
          TokenGroup(id: '6', name: 'Zombie', colors: const [MtgColor.black]),
        ),
        TokenParticleTheme.necroticMist,
      );
      expect(
        resolveParticleTheme(
          TokenGroup(id: '7', name: 'Eldrazi', colors: const [MtgColor.colorless]),
        ),
        TokenParticleTheme.aetherShards,
      );
    });

    test('AppSettingsNotifier.setAnimatedTokenArt toggles and round-trips JSON', () {
      final container = ProviderContainer(
        overrides: [
          appSettingsPersistenceEnabledProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(appSettingsProvider).animatedTokenArt, isTrue);
      container.read(appSettingsProvider.notifier).setAnimatedTokenArt(false);
      expect(container.read(appSettingsProvider).animatedTokenArt, isFalse);

      final roundTripped = AppSettingsState.fromJson(
        container.read(appSettingsProvider).toJson(),
      );
      expect(roundTripped.animatedTokenArt, isFalse);
    });

    testWidgets('LivingTokenArtMotion and TokenParticleOverlay animate cleanly', (tester) async {
      final merfolk = TokenGroup(
        id: 'm1',
        name: 'Merfolk',
        colors: const [MtgColor.blue],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 240,
              height: 300,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const LivingTokenArtMotion(
                    enabled: true,
                    animateInTests: true,
                    child: ColoredBox(color: Colors.indigo),
                  ),
                  TokenParticleOverlay(
                    group: merfolk,
                    isTapped: false,
                    animateInTests: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(LivingTokenArtMotion), findsOneWidget);
      expect(find.byType(TokenParticleOverlay), findsOneWidget);
    });
  });

  group('Directional Sheets', () {
    Future<void> verifyDirectionalSheetCase(
      WidgetTester tester, {
      required SheetEdge edge,
      required Widget Function() builder,
      required Type expectedWidgetType,
    }) async {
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
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    key: const ValueKey('open-directional-sheet-btn'),
                    onPressed: () => showDirectionalSheet<void>(
                      context: ctx,
                      edge: edge,
                      builder: (_) => builder(),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('open-directional-sheet-btn')));
      await tester.pumpAndSettle();

      FlutterError.onError = oldOnError;
      expect(find.byType(expectedWidgetType), findsOneWidget);
      expect(
        errors,
        isEmpty,
        reason: errors.map((e) => e.exceptionAsString()).join('\n---\n'),
      );

      // Pop dialog cleanly
      Navigator.of(tester.element(find.byType(expectedWidgetType))).pop();
      await tester.pumpAndSettle();
    }

    testWidgets('SheetEdge.top renders CombatBreakdownSheet without overflow on 360x640', (
      tester,
    ) async {
      await verifyDirectionalSheetCase(
        tester,
        edge: SheetEdge.top,
        builder: () => const CombatBreakdownSheet(),
        expectedWidgetType: CombatBreakdownSheet,
      );
    });

    testWidgets('SheetEdge.left renders TokenEnhancerSheet without overflow on 360x640', (
      tester,
    ) async {
      await verifyDirectionalSheetCase(
        tester,
        edge: SheetEdge.left,
        builder: () => const TokenEnhancerSheet(),
        expectedWidgetType: TokenEnhancerSheet,
      );
    });

    testWidgets('SheetEdge.right renders CreateTokenSheet without overflow on 360x640', (
      tester,
    ) async {
      await verifyDirectionalSheetCase(
        tester,
        edge: SheetEdge.right,
        builder: () => CreateTokenSheet(onCreate: (_) {}),
        expectedWidgetType: CreateTokenSheet,
      );
    });

    testWidgets('showDirectionalSheet dismisses only on opposite-direction swipe', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Future<void> checkEdge(
        SheetEdge edge,
        Offset wrongSwipe,
        Offset dismissSwipe,
      ) async {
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
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Center(
                    child: ElevatedButton(
                      key: const ValueKey('open-swipe-test-sheet'),
                      onPressed: () => showDirectionalSheet<void>(
                        context: ctx,
                        edge: edge,
                        builder: (_) => const SizedBox(
                          key: ValueKey('swipe-test-sheet-body'),
                          width: 300,
                          height: 300,
                          child: Center(child: Text('Sheet')),
                        ),
                      ),
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const ValueKey('open-swipe-test-sheet')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('swipe-test-sheet-body')), findsOneWidget);

        // Wrong-direction swipe must NOT close the sheet:
        await tester.drag(
          find.byKey(const ValueKey('swipe-test-sheet-body')),
          wrongSwipe,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('swipe-test-sheet-body')), findsOneWidget);

        // Opposite-direction swipe MUST close the sheet:
        await tester.drag(
          find.byKey(const ValueKey('swipe-test-sheet-body')),
          dismissSwipe,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('swipe-test-sheet-body')), findsNothing);
      }

      await checkEdge(SheetEdge.left, const Offset(140, 0), const Offset(-140, 0));
      await checkEdge(SheetEdge.right, const Offset(-140, 0), const Offset(140, 0));
      await checkEdge(SheetEdge.top, const Offset(0, 140), const Offset(0, -140));
      await checkEdge(SheetEdge.bottom, const Offset(0, -140), const Offset(0, 140));
    });
  });

  group('CommanderHudPage full-screen layout and gestures', () {
    testWidgets('renders without overflow on 320x568 and 840x700, adjusts life, and pops on swipe right', (
      tester,
    ) async {
      for (final size in [const Size(320, 568), const Size(840, 700)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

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

        final errors = <FlutterErrorDetails>[];
        final oldOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        try {
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: const MaterialApp(
                home: BoardScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Tap compact CommanderMiniHud life summary -> opens CommanderHudPage:
          await tester.tap(find.text('40'));
          await tester.pumpAndSettle();
          expect(find.byType(CommanderHudPage), findsOneWidget);

          // Adjust life with +5 and -1:
          await tester.tap(find.byKey(const ValueKey('commander-page-life-plus-5')));
          await tester.pump();
          expect(find.text('45'), findsOneWidget);
          expect(find.byKey(const ValueKey('commander-page-life-delta')), findsOneWidget);

          await tester.tap(find.byKey(const ValueKey('commander-page-life-minus')));
          await tester.pump();
          expect(find.text('44'), findsOneWidget);

          // Let transient delta timer expire cleanly:
          await tester.pump(const Duration(milliseconds: 1600));
          expect(find.byKey(const ValueKey('commander-page-life-delta')), findsNothing);

          // Add 3 opponents -> 4-player Lotus quadrant grid + center hub button:
          for (var i = 0; i < 3; i++) {
            await tester.tap(find.byKey(const ValueKey('lotus-add-player-btn')));
            await tester.pumpAndSettle();
          }
          expect(find.byKey(const ValueKey('lotus-center-hub-btn')), findsOneWidget);

          // Manually added opponent shows Poison, Energy, and Rad pills and updates counts:
          final firstOpp = container.read(podRoomProvider).remotePlayers.first;
          expect(find.byKey(ValueKey('lotus-opp-poison-${firstOpp.id}')), findsOneWidget);
          expect(find.byKey(ValueKey('lotus-opp-energy-${firstOpp.id}')), findsOneWidget);
          expect(find.byKey(ValueKey('lotus-opp-rad-${firstOpp.id}')), findsOneWidget);

          await tester.ensureVisible(
            find.byKey(ValueKey('lotus-opp-energy-${firstOpp.id}')),
          );
          await tester.tap(find.byKey(ValueKey('lotus-opp-energy-${firstOpp.id}')));
          await tester.ensureVisible(
            find.byKey(ValueKey('lotus-opp-rad-${firstOpp.id}')),
          );
          await tester.tap(find.byKey(ValueKey('lotus-opp-rad-${firstOpp.id}')));
          await tester.pump();
          final updatedOpp = container
              .read(podRoomProvider)
              .remotePlayers
              .firstWhere((p) => p.id == firstOpp.id);
          expect(updatedOpp.energy, 1);
          expect(updatedOpp.rad, 1);

          // Switch through all tabletop seating orientation modes with zero overflow:
          for (final mode in [
            TabletopSeatingMode.acrossTable,
            TabletopSeatingMode.facingSides,
            TabletopSeatingMode.aroundTable,
            TabletopSeatingMode.upright,
          ]) {
            await tester.tap(find.byKey(const ValueKey('lotus-layout-picker-btn')));
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.byKey(ValueKey('seating-mode-${mode.name}')),
            );
            await tester.tap(find.byKey(ValueKey('seating-mode-${mode.name}')));
            await tester.pumpAndSettle();
            expect(container.read(tabletopSeatingModeProvider), mode);
          }

          // Swipe right anywhere on CommanderHudPage -> returns to BoardScreen:
          await tester.drag(find.byType(CommanderHudPage), const Offset(150, 0));
          await tester.pumpAndSettle();
          expect(find.byType(CommanderHudPage), findsNothing);
          expect(find.byType(BoardScreen), findsOneWidget);
        } finally {
          FlutterError.onError = oldOnError;
        }
        expect(
          errors,
          isEmpty,
          reason: 'Errors on $size:\n${errors.map((e) => e.exceptionAsString()).join('\n---\n')}',
        );
      }

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });
  });
}
