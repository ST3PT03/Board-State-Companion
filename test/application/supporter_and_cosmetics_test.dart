import 'package:board_state_companion/application/app_settings_notifier.dart';
import 'package:board_state_companion/core/features/app_features.dart';
import 'package:board_state_companion/domain/models/card_finish.dart';
import 'package:board_state_companion/domain/models/token_group.dart';
import 'package:board_state_companion/presentation/settings_screen.dart';
import 'package:board_state_companion/presentation/widgets/grant_keyword_sheet.dart';
import 'package:board_state_companion/presentation/widgets/holo_card_overlay.dart';
import 'package:board_state_companion/presentation/widgets/supporter_pass_dialog.dart';
import 'package:board_state_companion/presentation/widgets/supporter_thank_you_dialog.dart';
import 'package:board_state_companion/presentation/widgets/token_stack_card.dart';
import 'package:board_state_companion/services/billing/billing_service.dart';
import 'package:board_state_companion/services/scryfall/scryfall_art_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppFeatures.enableHoloCosmetics = false;
    AppFeatures.enableDeckSaving = false;
    AppFeatures.enableSupporterTipJar = true;
  });

  tearDown(() {
    AppFeatures.enableHoloCosmetics = false;
    AppFeatures.enableDeckSaving = false;
    AppFeatures.enableSupporterTipJar = false;
  });

  group('100% Free Unlimited Decks & Optional Support Model (AppSettingsNotifier)', () {
    test('all users have unlimited deck slots with zero paywalls', () {
      final container = ProviderContainer(
        overrides: [
          appSettingsPersistenceEnabledProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(appSettingsProvider.notifier);
      final initial = container.read(appSettingsProvider);

      expect(initial.isSupporter, isFalse);
      expect(initial.canCreateMoreDecks, isTrue);

      // Create multiple custom decks without restriction:
      expect(notifier.createDeckConfig('Chatterfang'), isNotNull);
      expect(notifier.createDeckConfig('Korvold'), isNotNull);
      expect(notifier.createDeckConfig('Krenko'), isNotNull);
      expect(notifier.createDeckConfig('Adrix & Nev'), isNotNull);
      expect(container.read(appSettingsProvider).canCreateMoreDecks, isTrue);
    });

    test('CardFinish enum round-trips through AppSettingsState JSON', () {
      const stateFoil = AppSettingsState(
        cardFinish: CardFinish.prismaticFoil,
        isSupporter: true,
      );

      final json = stateFoil.toJson();
      expect(json['cardFinish'], 'prismaticFoil');
      expect(json['isSupporter'], true);

      final restored = AppSettingsState.fromJson(json);
      expect(restored.cardFinish, CardFinish.prismaticFoil);
      expect(restored.isSupporter, true);
    });
  });

  group('Packaged Feature Staging (AppFeatures)', () {
    testWidgets('TokenStackCard remains Matte when Holo is staged for future update', (tester) async {
      AppFeatures.enableHoloCosmetics = false;

      final token = TokenGroup(
        id: 'tok-1',
        name: 'Angel',
        basePower: 4,
        baseToughness: 4,
        colors: const [MtgColor.white],
        count: 2,
        finish: CardFinish.prismaticFoil,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsPersistenceEnabledProvider.overrideWithValue(false),
            scryfallArtServiceProvider.overrideWithValue(
              ScryfallArtService(enabled: false),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 340,
                height: 380,
                child: TokenStackCard(
                  group: token,
                  onDispatch: (_) {},
                ),
              ),
            ),
          ),
        ),
      );

      // Staged mode: no foil overlay or chip rendered
      expect(find.byType(HoloCardOverlay), findsNothing);
      expect(find.text('FOIL'), findsNothing);
    });

    testWidgets('TokenStackCard activates HoloCardOverlay when enableHoloCosmetics flag is turned on', (tester) async {
      AppFeatures.enableHoloCosmetics = true;

      final token = TokenGroup(
        id: 'tok-1',
        name: 'Angel',
        basePower: 4,
        baseToughness: 4,
        colors: const [MtgColor.white],
        count: 2,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsPersistenceEnabledProvider.overrideWithValue(false),
            scryfallArtServiceProvider.overrideWithValue(
              ScryfallArtService(enabled: false),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 340,
                height: 380,
                child: TokenStackCard(
                  group: token,
                  onDispatch: (_) {},
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(HoloCardOverlay), findsNothing);
      expect(find.text('FOIL'), findsNothing);

      // Switch finish to Prismatic Foil:
      final element = tester.element(find.byType(TokenStackCard));
      final container = ProviderScope.containerOf(element);
      container.read(appSettingsProvider.notifier).setCardFinish(CardFinish.prismaticFoil);
      await tester.pump();

      expect(find.byType(HoloCardOverlay), findsOneWidget);
      expect(find.text('FOIL'), findsOneWidget);

      // Switch finish to Gilded Gold:
      container.read(appSettingsProvider.notifier).setCardFinish(CardFinish.gildedGold);
      await tester.pump();

      expect(find.byType(HoloCardOverlay), findsOneWidget);
      expect(find.text('GOLD'), findsOneWidget);
    });

    testWidgets('GrantKeywordSheet locks/hides card finish options when Holo is staged for future update', (tester) async {
      AppFeatures.enableHoloCosmetics = false;

      final token = TokenGroup(
        id: 'tok-kw-1',
        name: 'Zombie',
        count: 3,
        isCreature: true,
        basePower: 2,
        baseToughness: 2,
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData.light(),
            home: Scaffold(
              body: GrantKeywordSheet(
                group: token,
                onDispatch: (_) {},
              ),
            ),
          ),
        ),
      );

      // Card finish section should NOT be present when staged:
      expect(find.text('CARD FINISH & FOIL SKIN (THIS STACK)'), findsNothing);
      expect(find.text('🌈 Prismatic'), findsNothing);
      expect(find.text('✨ Gold Foil'), findsNothing);

      // Keywords and ability chips are present and readable:
      expect(find.text('GRANT MTG KEYWORDS & ABILITIES'), findsOneWidget);
      expect(find.text('Deathtouch'), findsOneWidget);
      expect(find.text('Flying'), findsOneWidget);
    });

    testWidgets('GrantKeywordSheet adheres to Light Theme with readable text and chips', (tester) async {
      final token = TokenGroup(
        id: 'tok-kw-light',
        name: 'Goblin',
        count: 1,
        isCreature: true,
        basePower: 1,
        baseToughness: 1,
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData.light(),
            home: Scaffold(
              body: GrantKeywordSheet(
                group: token,
                onDispatch: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Goblin Token Stack'), findsOneWidget);
      final textWidget = tester.widget<Text>(find.text('Goblin Token Stack'));
      // In light theme, text is onSurface (dark), not hardcoded white:
      expect(textWidget.style?.color, isNot(Colors.white));

      // Ability chips are rendered with proper styling:
      final hasteChip = tester.widget<FilterChip>(
        find.ancestor(
          of: find.text('Haste'),
          matching: find.byType(FilterChip),
        ),
      );
      expect(hasteChip.labelStyle?.color, isNot(Colors.white));
    });

    testWidgets('SettingsScreen displays optional donation banner and opens SupporterPassDialog', (tester) async {
      tester.view.physicalSize = const Size(800, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsPersistenceEnabledProvider.overrideWithValue(false),
          ],
          child: const MaterialApp(
            home: SettingsScreen(),
          ),
        ),
      );

      expect(find.text('Support Board State Companion'), findsOneWidget);
      expect(
        find.text(
          '100% Free Forever • Ad-Free & Offline First • Support Indie Dev',
        ),
        findsOneWidget,
      );

      // Tap donation banner:
      await tester.tap(find.text('Support Board State Companion'));
      await tester.pumpAndSettle();

      // Verify simplified one-liner and bullet copy with no Phase 2 / Omni-Puck:
      expect(
        find.text(
          'Every feature, every update, every option, is free, and it always will be. '
          'If you enjoy the app and want to support us, choose from the options below... Thanks!',
        ),
        findsOneWidget,
      );
      expect(find.text('100% Free Forever'), findsOneWidget);
      expect(find.text('Ad-Free & Offline First'), findsOneWidget);
      expect(find.text('Supports Indie Dev'), findsOneWidget);
      expect(find.textContaining('Phase 2'), findsNothing);
      expect(find.textContaining('Omni-Puck'), findsNothing);

      // SupporterPassDialog opens with monthly subscriptions (£1/£5), one-time support (£4/£10), and Restore Purchases:
      expect(find.byType(SupporterPassDialog), findsOneWidget);
      expect(find.byKey(const ValueKey('iap-tier-sub-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('iap-tier-sub-5')), findsOneWidget);
      expect(find.byKey(const ValueKey('iap-tier-coffee-4')), findsOneWidget);
      expect(find.byKey(const ValueKey('iap-tier-support-10')), findsOneWidget);
      expect(find.byKey(const ValueKey('restore-purchases-btn')), findsOneWidget);
      expect(find.text('£1 / mo'), findsOneWidget);
      expect(find.text('£5 / mo'), findsOneWidget);
      expect(find.text('£4'), findsOneWidget);
      expect(find.text('£10'), findsOneWidget);

      // Toggle badge preview:
      final switchFinder = find.byKey(const ValueKey('supporter-dev-switch'));
      await tester.ensureVisible(switchFinder);
      await tester.pumpAndSettle();
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();

      // Close modal:
      final maybeLaterFinder = find.text('Maybe Later');
      await tester.ensureVisible(maybeLaterFinder);
      await tester.pumpAndSettle();
      await tester.tap(maybeLaterFinder);
      await tester.pumpAndSettle();

      // Now SettingsScreen shows supporter badge:
      expect(find.text('Supporter Badge Active ❤️'), findsOneWidget);

      // Verify Vibrant Theme Palette selector and Legal/Privacy sheet in Settings:
      final kamigawaTheme = find.byKey(const ValueKey('theme-palette-aetherpunkCyber'));
      await tester.ensureVisible(kamigawaTheme);
      await tester.pumpAndSettle();
      await tester.tap(kamigawaTheme);
      await tester.pumpAndSettle();

      final legalBtn = find.byKey(const ValueKey('open-legal-privacy-button'));
      await tester.scrollUntilVisible(
        legalBtn,
        250.0,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // Verify Settings footer shows the updated version number:
      final versionFinder = find.byKey(const ValueKey('settings-app-version'));
      await tester.scrollUntilVisible(
        versionFinder,
        200.0,
        scrollable: find.byType(Scrollable).first,
      );
      expect(versionFinder, findsOneWidget);
      expect(find.text('Board State Companion • v1.0.5'), findsOneWidget);

      await tester.ensureVisible(legalBtn);
      await tester.pumpAndSettle();
      await tester.tap(legalBtn);
      await tester.pumpAndSettle();

      expect(find.text('Legal, Privacy & Fan Content'), findsOneWidget);
      expect(find.text('1. Unofficial MTG Fan Content Notice'), findsOneWidget);
      expect(find.text('2. Privacy Policy & Permissions'), findsOneWidget);
      expect(find.text('3. Terms of Use ("As-Is" Personal Release)'), findsOneWidget);
    });

    testWidgets(
        'SupporterPassDialog opens confetti Thank You popup on completed purchase',
        (tester) async {
      final container = ProviderContainer(
        overrides: [
          appSettingsPersistenceEnabledProvider.overrideWithValue(false),
          billingEnabledProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: SupporterPassDialog(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Simulate a completed Buy a Coffee purchase:
      container
          .read(billingProvider.notifier)
          .triggerPurchaseCelebration(BillingProductIds.unlockCoffee4);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(SupporterThankYouDialog), findsOneWidget);
      expect(
        find.byKey(const ValueKey('thank-you-confetti-paint')),
        findsOneWidget,
      );
      expect(find.text('Thank You!'), findsOneWidget);
      expect(
        find.textContaining('Thanks for the coffee!'),
        findsOneWidget,
      );
      expect(
        find.text('Your Supporter Badge is now active.'),
        findsOneWidget,
      );

      // Dismiss cleanly:
      await tester.tap(find.byKey(const ValueKey('thank-you-dismiss-button')));
      await tester.pumpAndSettle();
      expect(find.byType(SupporterThankYouDialog), findsNothing);
    });
  });
}
