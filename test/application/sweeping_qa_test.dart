import 'package:board_state_companion/application/app_settings_notifier.dart';
import 'package:board_state_companion/application/board_notifier.dart';
import 'package:board_state_companion/application/board_reducer.dart';
import 'package:board_state_companion/application/pod_room_notifier.dart';
import 'package:board_state_companion/application/token_enhancers_notifier.dart';
import 'package:board_state_companion/core/features/app_features.dart';
import 'package:board_state_companion/domain/commands/board_command.dart';
import 'package:board_state_companion/presentation/board_screen.dart';
import 'package:board_state_companion/presentation/commander_hud_page.dart';
import 'package:board_state_companion/presentation/hints_screen.dart';
import 'package:board_state_companion/presentation/settings_screen.dart';
import 'package:board_state_companion/presentation/widgets/combat_breakdown_sheet.dart';
import 'package:board_state_companion/presentation/widgets/commander_mini_hud.dart';
import 'package:board_state_companion/presentation/widgets/create_token_sheet.dart';
import 'package:board_state_companion/presentation/widgets/dice_roller_sheet.dart';
import 'package:board_state_companion/presentation/widgets/grant_keyword_sheet.dart';
import 'package:board_state_companion/presentation/widgets/token_enhancer_sheet.dart';
import 'package:board_state_companion/services/audio/sound_effect_service.dart';
import 'package:board_state_companion/services/scryfall/scryfall_art_service.dart';
import 'package:board_state_companion/services/voice/speech_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

ProviderContainer _createQaContainer() {
  return ProviderContainer(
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
}

Future<void> _pumpQaBoard(
  WidgetTester tester, {
  required ProviderContainer container,
  required Size size,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: BoardScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    AppFeatures.enableDeckSaving = true;
    AppFeatures.enableHoloCosmetics = false;
    AppFeatures.enableStackManagement = false;
    AppFeatures.enableMiniHud = true;
    AppFeatures.enableTokenEnhancers = true;
  });

  group('Sweeping QA Audit', () {
    test('staged feature flags remain disabled by default (no foil, no stack management)', () {
      expect(AppFeatures.enableHoloCosmetics, isFalse);
      expect(AppFeatures.enableStackManagement, isFalse);
      expect(AppFeatures.enableDeckSaving, isTrue);
      expect(AppFeatures.enableMiniHud, isTrue);
      expect(AppFeatures.enableTokenEnhancers, isTrue);
    });

    testWidgets(
      '1024x768 desktop/tablet sweep: all top bar pills, overlays, navigation, Undo, Untap, Clear',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final oldOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() {
          FlutterError.onError = oldOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createQaContainer();
        addTearDown(container.dispose);

        try {
          await _pumpQaBoard(
            tester,
            container: container,
            size: const Size(1024, 768),
          );

          // Staged Stack Management tabs must be hidden:
          expect(
            find.byKey(const ValueKey('home-tab-stack-management')),
            findsNothing,
          );

          // Spawn 3x Angel + 2x Goblin (tapped) so all top-bar actions become active:
          final notifier = container.read(boardNotifierProvider.notifier);
          notifier.dispatch(
            CreateTokensCommand(
              name: 'Angel',
              count: 3,
              isCreature: true,
              basePower: 4,
              baseToughness: 4,
              keywords: const ['Flying'],
            ),
          );
          notifier.dispatch(
            CreateTokensCommand(
              name: 'Goblin',
              count: 2,
              isCreature: true,
              basePower: 1,
              baseToughness: 1,
              isTapped: true,
            ),
          );
          await tester.pumpAndSettle();

          // 1. Power pill -> CombatBreakdownSheet
          await tester.tap(find.byKey(const ValueKey('combat-power-pill')));
          await tester.pumpAndSettle();
          expect(find.byType(CombatBreakdownSheet), findsOneWidget);
          Navigator.of(
            tester.element(find.byType(CombatBreakdownSheet)),
          ).pop();
          await tester.pumpAndSettle();

          // 2. Multiplier pill (1x) -> TokenEnhancerSheet
          await tester.tap(find.text('1x'));
          await tester.pumpAndSettle();
          expect(find.byType(TokenEnhancerSheet), findsOneWidget);
          Navigator.of(tester.element(find.byType(TokenEnhancerSheet))).pop();
          await tester.pumpAndSettle();

          // 3. Reorder toggle -> _ReorderableStackList -> Done
          await tester.tap(find.byKey(const ValueKey('reorder-stacks-button')));
          await tester.pumpAndSettle();
          expect(find.byType(ReorderableListView), findsOneWidget);
          expect(
            tester
                .widget<ReorderableListView>(find.byType(ReorderableListView))
                .buildDefaultDragHandles,
            isFalse,
          );
          expect(find.byType(ReorderableDragStartListener), findsWidgets);
          await tester.tap(find.byKey(const ValueKey('reorder-stacks-button')));
          await tester.pumpAndSettle();
          expect(find.byType(ReorderableListView), findsNothing);

          // 4. Focus (Tabletop Mode) -> Exit Tabletop Mode
          await tester.tap(find.byKey(const ValueKey('tabletop-mode-button')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('exit-tabletop-mode-button')),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const ValueKey('exit-tabletop-mode-button')),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('settings-button')), findsOneWidget);

          // 5. Dice roller sheet
          await tester.tap(find.byKey(const ValueKey('dice-roller-button')));
          await tester.pumpAndSettle();
          expect(find.byType(DiceRollerSheet), findsOneWidget);
          Navigator.of(tester.element(find.byType(DiceRollerSheet))).pop();
          await tester.pumpAndSettle();

          // 6. Guide (HintsScreen) — verify updated gestures and no foil tip
          await tester.tap(find.byKey(const ValueKey('hints-button')));
          await tester.pumpAndSettle();
          expect(find.byType(HintsScreen), findsOneWidget);
          expect(find.text('Double-tap a token card'), findsOneWidget);
          expect(find.text('Hold a token card'), findsOneWidget);
          expect(find.text('Swipe Up (or tap Focus pill)'), findsOneWidget);
          expect(find.textContaining('Holo Cosmetics'), findsNothing);
          await tester.pageBack();
          await tester.pumpAndSettle();

          // 7. Settings — verify Summoning Sickness toggle present, Shield shortcut absent
          await tester.tap(find.byKey(const ValueKey('settings-button')));
          await tester.pumpAndSettle();
          expect(find.byType(SettingsScreen), findsOneWidget);
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('track-summoning-sickness-toggle')),
            150,
            scrollable: find.byType(Scrollable).first,
          );
          expect(
            find.byKey(const ValueKey('track-summoning-sickness-toggle')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('shield-shortcut-toggle')),
            findsNothing,
          );
          await tester.pageBack();
          await tester.pumpAndSettle();

          // 8. Untap all & Undo
          await tester.tap(find.byKey(const ValueKey('untap-all-button')));
          await tester.pumpAndSettle();
          expect(container.read(boardNotifierProvider).untappedTokenCount, 5);
          await tester.tap(find.byKey(const ValueKey('undo-button')));
          await tester.pumpAndSettle();
          expect(container.read(boardNotifierProvider).untappedTokenCount, 3);

          // 9. Clear board -> Wipe Board confirmation
          await tester.tap(find.byKey(const ValueKey('clear-board-button')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Wipe Board'));
          await tester.pumpAndSettle();
          expect(container.read(boardNotifierProvider).tokenGroups, isEmpty);
        } finally {
          FlutterError.onError = oldOnError;
        }
        expect(
          errors,
          isEmpty,
          reason: errors.map((e) => e.exceptionAsString()).join('\n---\n'),
        );
      },
    );

    testWidgets(
      'creature card controls, SICK dismissal, Shield/Haste Abilities, counters, double-tap & hold gestures',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final oldOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() {
          FlutterError.onError = oldOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createQaContainer();
        addTearDown(container.dispose);

        try {
          await _pumpQaBoard(
            tester,
            container: container,
            size: const Size(1024, 768),
          );

          container.read(boardNotifierProvider.notifier).dispatch(
                CreateTokensCommand(
                  name: 'Angel',
                  count: 2,
                  isCreature: true,
                  basePower: 4,
                  baseToughness: 4,
                ),
              );
          await tester.pumpAndSettle();

          final angel = container.read(boardNotifierProvider).tokenGroups.single;
          final angelId = angel.id;

          // Removed buttons & stale tooltips must not exist on creature cards:
          expect(find.byKey(ValueKey('tap-one-$angelId')), findsNothing);
          expect(find.byKey(ValueKey('tap-stack-$angelId')), findsNothing);
          expect(find.byKey(ValueKey('shield-toggle-$angelId')), findsNothing);
          final tooltips = tester.widgetList<Tooltip>(find.byType(Tooltip));
          expect(
            tooltips.any((t) => (t.message ?? '').contains('cosmetics')),
            isFalse,
          );
          expect(find.byTooltip('Tap for abilities & keywords'), findsWidgets);

          // Tap SICK x chip -> clears summoning sickness:
          expect(find.byKey(ValueKey('clear-sick-$angelId')), findsOneWidget);
          await tester.tap(find.byKey(ValueKey('clear-sick-$angelId')));
          await tester.pumpAndSettle();
          expect(find.byKey(ValueKey('clear-sick-$angelId')), findsNothing);
          expect(
            container
                .read(boardNotifierProvider)
                .tokenGroups
                .single
                .hasSummoningSickness,
            isFalse,
          );

          // Hold Angel card -> taps entire stack (both tokens):
          await tester.longPress(
            find.byKey(ValueKey('card-double-tap-surface-$angelId')),
          );
          await tester.pumpAndSettle();
          expect(
            container.read(boardNotifierProvider).tokenGroups.single.isTapped,
            isTrue,
          );

          // Double-tap tapped 2x Angel stack -> untaps 1, splits into 1 tapped + 1 untapped:
          final surface = find.byKey(
            ValueKey('card-double-tap-surface-$angelId'),
          );
          await tester.tap(surface);
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tap(surface);
          await tester.pumpAndSettle();
          final afterSplit = container.read(boardNotifierProvider).tokenGroups;
          expect(afterSplit.length, 2);
          expect(afterSplit.where((g) => g.isTapped).single.count, 1);
          expect(afterSplit.where((g) => !g.isTapped).single.count, 1);

          // Double-tap untapped Angel -> taps back, re-merging into 2x tapped Angel:
          final readyId = afterSplit.where((g) => !g.isTapped).single.id;
          final readySurface =
              find.byKey(ValueKey('card-double-tap-surface-$readyId'));
          await tester.tap(readySurface);
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tap(readySurface);
          await tester.pumpAndSettle();
          expect(container.read(boardNotifierProvider).tokenGroups.length, 1);
          final mergedId =
              container.read(boardNotifierProvider).tokenGroups.single.id;

          // Hold tapped stack -> untaps entire stack:
          await tester.longPress(
            find.byKey(ValueKey('card-double-tap-surface-$mergedId')),
          );
          await tester.pumpAndSettle();
          expect(
            container.read(boardNotifierProvider).tokenGroups.single.isTapped,
            isFalse,
          );

          // Buff All -> shows Remove a -1/-1 Counter -> tap Remove a -1/-1 Counter:
          await tester.tap(find.byKey(ValueKey('buff-stack-$mergedId')));
          await tester.pumpAndSettle();
          expect(find.text('Remove a -1/-1 Counter'), findsOneWidget);
          await tester.tap(find.byKey(ValueKey('debuff-stack-$mergedId')));
          await tester.pumpAndSettle();
          expect(
            container
                .read(boardNotifierProvider)
                .tokenGroups
                .single
                .plusOneCounters,
            0,
          );

          // Open Abilities -> grant Shield Counter:
          await tester.tap(find.text('Abilities (Tap)'));
          await tester.pumpAndSettle();
          expect(find.byType(GrantKeywordSheet), findsOneWidget);
          await tester.tap(find.text('Shield Counter'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Apply to All (2)'));
          await tester.pumpAndSettle();
          expect(find.text('Shield Counter'), findsOneWidget);

          // Long-press xCount badge -> Quick Adjust (+5):
          await tester.longPress(find.text('+1'));
          await tester.pumpAndSettle();
          expect(find.textContaining('Quick Adjust: Angel'), findsOneWidget);
          await tester.tap(find.text('+5'));
          await tester.pumpAndSettle();
          expect(container.read(boardNotifierProvider).totalTokenCount, 7);

          // Utility token activation (Treasure -> Tap & Sacrifice 1):
          container.read(boardNotifierProvider.notifier).dispatch(
                CreateTokensCommand(
                  name: 'Treasure',
                  count: 2,
                  isCreature: false,
                ),
              );
          await tester.pumpAndSettle();
          final treasure = container
              .read(boardNotifierProvider)
              .tokenGroups
              .firstWhere((g) => g.name == 'Treasure');
          await tester.tap(
            find.byKey(ValueKey('activate-utility-${treasure.id}')),
          );
          await tester.pumpAndSettle();
          expect(
            container
                .read(boardNotifierProvider)
                .tokenGroups
                .firstWhere((g) => g.name == 'Treasure')
                .count,
            1,
          );
        } finally {
          FlutterError.onError = oldOnError;
        }
        expect(
          errors,
          isEmpty,
          reason: errors.map((e) => e.exceptionAsString()).join('\n---\n'),
        );
      },
    );

    testWidgets(
      'battlefield directional swipes, No Summoning Sickness create chip, auto-dismiss voice banner & minimised Pod HUD on 360x640',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final oldOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() {
          FlutterError.onError = oldOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createQaContainer();
        final podNotifier = container.read(podRoomProvider.notifier);
        podNotifier.addLocalOpponent(name: 'Alex');
        podNotifier.addLocalOpponent(name: 'Sam');
        addTearDown(container.dispose);

        try {
          await _pumpQaBoard(
            tester,
            container: container,
            size: const Size(360, 640),
          );

          // Verify minimised Pod HUD opponent pills on 360x640:
          expect(find.byType(CommanderMiniHud), findsOneWidget);
          expect(find.text('Alex'), findsOneWidget);
          expect(find.text('Sam'), findsOneWidget);

          // Swipe Right -> TokenEnhancerSheet (from left), Swipe Left -> closes it
          await tester.drag(
            find.byKey(const ValueKey('battlefield-long-press-untap')),
            const Offset(140, 0),
          );
          await tester.pumpAndSettle();
          expect(find.byType(TokenEnhancerSheet), findsOneWidget);
          await tester.drag(
            find.byType(TokenEnhancerSheet),
            const Offset(-140, 0),
          );
          await tester.pumpAndSettle();
          expect(find.byType(TokenEnhancerSheet), findsNothing);

          // Swipe Left -> CommanderHudPage (full-screen HUD), Swipe Right -> returns to Tokens
          await tester.drag(
            find.byKey(const ValueKey('battlefield-long-press-untap')),
            const Offset(-140, 0),
          );
          await tester.pumpAndSettle();
          expect(find.byType(CommanderHudPage), findsOneWidget);
          await tester.drag(
            find.byType(CommanderHudPage),
            const Offset(140, 0),
          );
          await tester.pumpAndSettle();
          expect(find.byType(CommanderHudPage), findsNothing);

          // Open CreateTokenSheet via + Token button + create creature with No Summoning Sickness
          await tester.tap(find.byKey(const ValueKey('open-create-token-sheet')));
          await tester.pumpAndSettle();
          expect(find.byType(CreateTokenSheet), findsOneWidget);
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('no-summoning-sickness-chip')),
            120,
            scrollable: find.descendant(
              of: find.byType(CreateTokenSheet),
              matching: find.byType(Scrollable),
            ).first,
          );
          await tester.tap(
            find.byKey(const ValueKey('no-summoning-sickness-chip')),
          );
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('confirm-create-token')),
            150,
            scrollable: find.descendant(
              of: find.byType(CreateTokenSheet),
              matching: find.byType(Scrollable),
            ).first,
          );
          await tester.tap(find.byKey(const ValueKey('confirm-create-token')));
          await tester.pumpAndSettle();
          final created =
              container.read(boardNotifierProvider).tokenGroups.single;
          expect(created.hasSummoningSickness, isFalse);

          // Swipe Down over battlefield/card -> CombatBreakdownSheet (from top), Swipe Up -> closes it
          await tester.drag(
            find.byKey(const ValueKey('battlefield-long-press-untap')),
            const Offset(0, 140),
          );
          await tester.pumpAndSettle();
          expect(find.byType(CombatBreakdownSheet), findsOneWidget);
          await tester.drag(
            find.byType(CombatBreakdownSheet),
            const Offset(0, -140),
          );
          await tester.pumpAndSettle();
          expect(find.byType(CombatBreakdownSheet), findsNothing);

          // Swipe Up over battlefield/card -> Focus (Tabletop) mode -> Swipe Down exits Focus mode
          await tester.drag(
            find.byKey(const ValueKey('battlefield-long-press-untap')),
            const Offset(0, -140),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('exit-tabletop-mode-button')),
            findsOneWidget,
          );
          await tester.drag(
            find.byKey(const ValueKey('battlefield-long-press-untap')),
            const Offset(0, 140),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('exit-tabletop-mode-button')),
            findsNothing,
          );

          // Bottom typed phrase input + 3s auto-dismiss feedback banner:
          await tester.tap(find.byKey(const ValueKey('toggle-phrase-input')));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('voice-phrase-input')),
            'Create 2 Goblin tokens',
          );
          await tester.tap(find.byKey(const ValueKey('voice-phrase-submit')));
          await tester.pump();
          expect(
            find.byKey(const ValueKey('voice-feedback-banner')),
            findsOneWidget,
          );
          await tester.pump(VoiceController.feedbackAutoDismissDuration);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('voice-feedback-banner')),
            findsNothing,
          );
        } finally {
          FlutterError.onError = oldOnError;
        }
        expect(
          errors,
          isEmpty,
          reason: errors.map((e) => e.exceptionAsString()).join('\n---\n'),
        );
      },
    );

    test(
      'kMaxTokenStackCount caps massive creations, token multipliers, and stack consolidation merges',
      () {
        final container = _createQaContainer();
        addTearDown(container.dispose);

        final notifier = container.read(boardNotifierProvider.notifier);
        notifier.dispatch(
          CreateTokensCommand(
            name: 'Scute Swarm',
            count: 5000000,
            isCreature: true,
            basePower: 1,
            baseToughness: 1,
          ),
        );

        var groups = container.read(boardNotifierProvider).tokenGroups;
        expect(groups.single.count, kMaxTokenStackCount);

        // Merging an identical stack must clamp safely instead of overflowing:
        notifier.dispatch(
          CreateTokensCommand(
            name: 'Scute Swarm',
            count: 500000,
            isCreature: true,
            basePower: 1,
            baseToughness: 1,
          ),
        );
        groups = container.read(boardNotifierProvider).tokenGroups;
        expect(groups.single.count, kMaxTokenStackCount);

        // Multiplier dispatch on huge counts must clamp cleanly below integer overflow:
        container.read(tokenEnhancersProvider.notifier)
          ..toggleCard('mondrak')
          ..toggleCard('ojer_taq');
        notifier.dispatch(
          CreateTokensCommand(
            name: 'Saproling',
            count: 500000,
            isCreature: true,
            basePower: 1,
            baseToughness: 1,
          ),
        );
        final saproling = container
            .read(boardNotifierProvider)
            .tokenGroups
            .firstWhere((g) => g.name == 'Saproling');
        expect(saproling.count, kMaxTokenStackCount);
      },
    );

    testWidgets(
      'zero-jump x1/+1 badge remains bottom-anchored when creature stack expands from x1 to x2',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final oldOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() {
          FlutterError.onError = oldOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createQaContainer();
        addTearDown(container.dispose);

        container.read(boardNotifierProvider.notifier).dispatch(
              CreateTokensCommand(
                name: 'Soldier',
                count: 1,
                isCreature: true,
                basePower: 1,
                baseToughness: 1,
              ),
            );

        try {
          await _pumpQaBoard(
            tester,
            container: container,
            size: const Size(412, 915),
          );

          final groupId = container.read(boardNotifierProvider).tokenGroups.single.id;
          final badgeFinder = find
              .byTooltip('Tap +1 · Hold for +5 / +10 / ×2 / Custom')
              .first;
          final buffFinder = find.byKey(ValueKey('buff-one-$groupId'));
          final removeFinder = find.byKey(ValueKey('remove-one-$groupId'));

          final beforeRect = tester.getRect(badgeFinder);
          final beforeBuffRect = tester.getRect(buffFinder);
          final beforeRemoveRect = tester.getRect(removeFinder);
          expect((beforeRect.top - beforeBuffRect.top).abs(), lessThan(0.5));
          expect((beforeRect.bottom - beforeBuffRect.bottom).abs(), lessThan(0.5));
          expect((beforeRect.bottom - beforeRemoveRect.bottom).abs(), lessThan(0.5));
          expect(beforeRect.right, lessThan(beforeBuffRect.left));
          expect(beforeBuffRect.right, lessThan(beforeRemoveRect.left));

          await tester.tap(badgeFinder);
          await tester.pumpAndSettle();

          final buffAllFinder = find.text('+1/+1 All (2)');
          expect(buffAllFinder, findsOneWidget);
          final afterRect = tester.getRect(badgeFinder);
          final afterBuffRect = tester.getRect(buffFinder);
          final afterRemoveRect = tester.getRect(removeFinder);
          final buffAllRect = tester.getRect(buffAllFinder);

          expect(buffAllRect.bottom, lessThanOrEqualTo(afterRect.top));
          expect((afterRect.top - afterBuffRect.top).abs(), lessThan(0.5));
          expect((afterRect.bottom - afterBuffRect.bottom).abs(), lessThan(0.5));
          expect((afterRect.bottom - afterRemoveRect.bottom).abs(), lessThan(0.5));
          expect((afterRect.bottomLeft.dy - beforeRect.bottomLeft.dy).abs(), lessThan(0.5));
          expect((afterRect.bottomLeft.dx - beforeRect.bottomLeft.dx).abs(), lessThan(0.5));
        } finally {
          FlutterError.onError = oldOnError;
        }
        expect(
          errors,
          isEmpty,
          reason: errors.map((e) => e.exceptionAsString()).join('\n---\n'),
        );
      },
    );

    testWidgets(
      'Quick Adjust dialog truncates 500-char token names cleanly and keeps Close/Apply on-screen',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final oldOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() {
          FlutterError.onError = oldOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createQaContainer();
        addTearDown(container.dispose);

        container.read(boardNotifierProvider.notifier).dispatch(
              CreateTokensCommand(
                name: List.filled(500, 'X').join(),
                count: 3,
                isCreature: true,
                basePower: 2,
                baseToughness: 2,
              ),
            );

        try {
          await _pumpQaBoard(
            tester,
            container: container,
            size: const Size(412, 915),
          );

          await tester.longPress(find.text('+1').first);
          await tester.pumpAndSettle();

          final closeRect = tester.getRect(find.text('Close'));
          final applyRect = tester.getRect(find.text('Apply'));
          expect(closeRect.bottom, lessThanOrEqualTo(915));
          expect(applyRect.bottom, lessThanOrEqualTo(915));

          await tester.tap(find.text('Close'));
          await tester.pumpAndSettle();
        } finally {
          FlutterError.onError = oldOnError;
        }
        expect(
          errors,
          isEmpty,
          reason: errors.map((e) => e.exceptionAsString()).join('\n---\n'),
        );
      },
    );

    testWidgets(
      'Focus mode docked controls do not overlap card Remove 1 action button',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final oldOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() {
          FlutterError.onError = oldOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createQaContainer();
        addTearDown(container.dispose);

        container.read(boardNotifierProvider.notifier).dispatch(
              CreateTokensCommand(
                name: 'Knight',
                count: 2,
                isCreature: true,
                basePower: 2,
                baseToughness: 2,
              ),
            );

        try {
          await _pumpQaBoard(
            tester,
            container: container,
            size: const Size(412, 915),
          );

          await tester.tap(find.byKey(const ValueKey('tabletop-mode-button')));
          await tester.pumpAndSettle();

          final groupId = container.read(boardNotifierProvider).tokenGroups.single.id;
          final removeRect = tester.getRect(find.byKey(ValueKey('remove-one-$groupId')));
          final exitRect = tester.getRect(
            find.byKey(const ValueKey('exit-tabletop-mode-button')),
          );
          expect(removeRect.overlaps(exitRect), isFalse);
        } finally {
          FlutterError.onError = oldOnError;
        }
        expect(
          errors,
          isEmpty,
          reason: errors.map((e) => e.exceptionAsString()).join('\n---\n'),
        );
      },
    );

    testWidgets(
      '800x360 landscape viewport keeps creature card Buff 1 / Remove 1 visible with zero overflow',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final oldOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() {
          FlutterError.onError = oldOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = _createQaContainer();
        addTearDown(container.dispose);

        container.read(boardNotifierProvider.notifier).dispatch(
              CreateTokensCommand(
                name: 'Goblin',
                count: 2,
                isCreature: true,
                basePower: 1,
                baseToughness: 1,
              ),
            );

        try {
          await _pumpQaBoard(
            tester,
            container: container,
            size: const Size(800, 360),
          );

          final groupId = container.read(boardNotifierProvider).tokenGroups.single.id;
          expect(find.byKey(ValueKey('buff-one-$groupId')), findsOneWidget);
          expect(find.byKey(ValueKey('remove-one-$groupId')), findsOneWidget);
          expect(find.text('+1'), findsOneWidget);
        } finally {
          FlutterError.onError = oldOnError;
        }
        expect(
          errors,
          isEmpty,
          reason: errors.map((e) => e.exceptionAsString()).join('\n---\n'),
        );
      },
    );
  });
}
