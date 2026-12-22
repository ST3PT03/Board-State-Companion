import 'package:board_state_companion/application/pod_room_notifier.dart';
import 'package:board_state_companion/domain/models/pod_player.dart';
import 'package:board_state_companion/presentation/widgets/pod_table_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PodPlayer domain model', () {
    test('default player is not defeated at 40 life and 0 poison', () {
      const player = PodPlayer(id: 'p1', name: 'Alice');
      expect(player.life, 40);
      expect(player.poison, 0);
      expect(player.isDefeated, isFalse);
    });

    test('player is defeated when life drops to 0 or below', () {
      const player = PodPlayer(id: 'p1', name: 'Alice', life: 0);
      expect(player.isDefeated, isTrue);

      const negativeLifePlayer = PodPlayer(id: 'p1', name: 'Alice', life: -3);
      expect(negativeLifePlayer.isDefeated, isTrue);
    });

    test('player is defeated when poison counters reach 10', () {
      const player = PodPlayer(id: 'p1', name: 'Alice', poison: 10);
      expect(player.isDefeated, isTrue);
    });

    test('player is defeated when single commander deals 21 combat damage', () {
      const player = PodPlayer(
        id: 'p1',
        name: 'Alice',
        commanderDamageReceivedFrom: {'p2': 21},
      );
      expect(player.isDefeated, isTrue);

      const safePlayer = PodPlayer(
        id: 'p1',
        name: 'Alice',
        commanderDamageReceivedFrom: {'p2': 18, 'p3': 12},
      );
      expect(safePlayer.isDefeated, isFalse);
    });

    test('toJson and fromJson serialize accurately', () {
      const original = PodPlayer(
        id: 'p123',
        name: 'Bob',
        commanderName: 'Atraxa',
        life: 34,
        poison: 3,
        commanderTax: 4,
        commanderDamageReceivedFrom: {'p999': 14},
        isHost: true,
      );

      final json = original.toJson();
      final reconstructed = PodPlayer.fromJson(json);

      expect(reconstructed.id, original.id);
      expect(reconstructed.name, original.name);
      expect(reconstructed.commanderName, original.commanderName);
      expect(reconstructed.life, original.life);
      expect(reconstructed.poison, original.poison);
      expect(reconstructed.commanderTax, original.commanderTax);
      expect(reconstructed.commanderDamageReceivedFrom['p999'], 14);
      expect(reconstructed.isHost, isTrue);
    });
  });

  group('PodRoomNotifier', () {
    test('initializes with default local player at 40 life', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final state = container.read(podRoomProvider);
      expect(state.isConnected, isFalse);
      expect(state.localPlayer?.life, 40);
      expect(state.players.length, 1);
    });

    test('syncFromHud updates local player life, poison, and tax', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(podRoomProvider.notifier);
      notifier.syncFromHud(life: 35, poison: 2, commanderTax: 4);

      final state = container.read(podRoomProvider);
      expect(state.localPlayer?.life, 35);
      expect(state.localPlayer?.poison, 2);
      expect(state.localPlayer?.commanderTax, 4);
    });

    test('addLocalOpponent and recordCommanderDamageFrom assigns damage under that player', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(podRoomProvider.notifier);
      notifier.addLocalOpponent(name: 'Sarah', commanderName: 'Atraxa');

      final stateAfterAdd = container.read(podRoomProvider);
      expect(stateAfterAdd.remotePlayers.length, 1);
      final opp = stateAfterAdd.remotePlayers.first;
      expect(opp.name, 'Sarah');
      expect(opp.commanderName, 'Atraxa');

      // Record 7 commander damage from Sarah to local player:
      notifier.recordCommanderDamageFrom(opp.id, 7);

      final stateAfterDmg = container.read(podRoomProvider);
      final local = stateAfterDmg.localPlayer;
      expect(local?.commanderDamageReceivedFrom[opp.id], 7);
      expect(local?.life, 33); // 40 - 7 = 33
    });
  });

  group('PodTableView Widget', () {
    testWidgets('displays prompt to add opponents when roster is empty', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            themeMode: ThemeMode.dark,
            home: Scaffold(
              body: PodTableView(),
            ),
          ),
        ),
      );

      expect(find.text('Track Commander Damage & Opponents'), findsOneWidget);
      expect(find.text('+ Add Opponent'), findsOneWidget);
    });

    testWidgets('renders opponent card and commander damage controls directly under opponent', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(podRoomProvider.notifier);
      notifier.addLocalOpponent(name: 'Urza Player', commanderName: 'Urza');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: PodTableView()),
            ),
          ),
        ),
      );

      expect(find.text('Urza Player'), findsOneWidget);
      expect(find.text('Urza'), findsOneWidget);
      expect(find.text('Commander Damage to You:'), findsOneWidget);
      expect(find.text('0 / 21 fatal'), findsOneWidget);

      // Tap +1 commander damage directly under that opponent:
      await tester.tap(find.text('+1'));
      await tester.pumpAndSettle();

      expect(find.text('1 / 21 fatal'), findsOneWidget);
      expect(find.text('1'), findsWidgets);
    });
  });
}
