import 'dart:async';

import 'package:board_state_companion/application/board_notifier.dart';
import 'package:board_state_companion/application/board_reducer.dart';
import 'package:board_state_companion/domain/commands/board_command.dart';
import 'package:board_state_companion/domain/models/board_state.dart';
import 'package:board_state_companion/domain/models/token_group.dart';
import 'package:board_state_companion/services/audio/sound_effect_service.dart';
import 'package:board_state_companion/services/hardware_sync/sync_transport.dart';
import 'package:board_state_companion/services/scryfall/scryfall_art_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSyncTransport implements SyncTransport {
  final StreamController<BoardCommand> controller =
      StreamController<BoardCommand>.broadcast();
  final List<(BoardCommand, BoardState)> published = [];

  @override
  Stream<BoardCommand> get incomingCommands => controller.stream;

  @override
  Future<void> publishUpdate({
    required BoardCommand command,
    required BoardState state,
  }) async {
    published.add((command, state));
  }

  @override
  Future<void> dispose() async {
    await controller.close();
  }
}

void main() {
  var nextId = 0;
  String nextTestId() => 'id-${++nextId}';

  setUp(() {
    nextId = 0;
  });

  group('applyBoardCommand (MTG Stack Engine)', () {
    test('creates tokens and merges identical creations into one stack', () {
      var board = BoardState.initial();

      board = applyBoardCommand(
        board,
        CreateTokensCommand(
          name: 'Soldier',
          count: 4,
          colors: const [MtgColor.white],
          plusOneCounters: 1,
        ),
        generateId: nextTestId,
      );

      board = applyBoardCommand(
        board,
        CreateTokensCommand(
          name: 'soldier',
          count: 3,
          colors: const [MtgColor.white],
          plusOneCounters: 1,
        ),
        generateId: nextTestId,
      );

      expect(board.tokenGroups.length, 1);
      expect(board.tokenGroups.single.count, 7);
      expect(board.tokenGroups.single.effectivePower, 2);
      expect(board.totalTokenCount, 7);
    });

    test('tapping 1 token splits stack, and UntapAll re-merges cleanly', () {
      var board = BoardState(
        playerId: 'p1',
        playerName: 'Player 1',
        tokenGroups: [
          TokenGroup(
            id: 'soldiers-main',
            name: 'Soldier',
            colors: const [MtgColor.white],
            count: 10,
            assignedPuckId: 'omni-puck-1',
          ),
        ],
      );

      // Tap 1 individual Soldier out of 10:
      board = applyBoardCommand(
        board,
        SetTappedCommand(groupId: 'soldiers-main', isTapped: true, count: 1),
        generateId: nextTestId,
      );

      expect(board.tokenGroups.length, 2);
      expect(board.tokenGroups[0].id, 'soldiers-main');
      expect(board.tokenGroups[0].count, 9);
      expect(board.tokenGroups[0].isTapped, isFalse);
      expect(board.tokenGroups[0].assignedPuckId, 'omni-puck-1');

      expect(board.tokenGroups[1].count, 1);
      expect(board.tokenGroups[1].isTapped, isTrue);
      expect(board.tokenGroups[1].assignedPuckId, isNull);

      // Tap 2 more Soldiers -> should merge into the existing tapped sibling stack (3 total):
      board = applyBoardCommand(
        board,
        SetTappedCommand(groupId: 'soldiers-main', isTapped: true, count: 2),
        generateId: nextTestId,
      );

      expect(board.tokenGroups.length, 2);
      expect(board.tokenGroups[0].count, 7);
      expect(board.tokenGroups[1].count, 3);
      expect(board.untappedTokenCount, 7);

      // Untap step -> merges all 10 back into 'soldiers-main' with 'omni-puck-1' preserved!
      board = applyBoardCommand(
        board,
        UntapAllCommand(),
        generateId: nextTestId,
      );

      expect(board.tokenGroups.length, 1);
      expect(board.tokenGroups.single.id, 'soldiers-main');
      expect(board.tokenGroups.single.count, 10);
      expect(board.tokenGroups.single.assignedPuckId, 'omni-puck-1');
    });

    test(
        'mass tap by creature name or allCreatures taps creatures and leaves Treasures untapped',
        () {
      var board = BoardState(
        playerId: 'p1',
        playerName: 'Player 1',
        tokenGroups: [
          TokenGroup(
            id: 'zombies',
            name: 'Zombie',
            count: 4,
            basePower: 2,
            baseToughness: 2,
          ),
          TokenGroup(
            id: 'soldiers',
            name: 'Soldier',
            count: 3,
          ),
          TokenGroup(
            id: 'treasures',
            name: 'Treasure',
            isCreature: false,
            count: 5,
          ),
        ],
      );

      // "Tap all Zombies":
      board = applyBoardCommand(
        board,
        SetTappedCommand(tokenName: 'Zombies', isTapped: true),
        generateId: nextTestId,
      );
      expect(board.findById('zombies')?.isTapped, isTrue);
      expect(board.findById('soldiers')?.isTapped, isFalse);
      expect(board.findById('treasures')?.isTapped, isFalse);

      // "Tap all creatures":
      board = applyBoardCommand(
        board,
        SetTappedCommand(allCreatures: true, isTapped: true),
        generateId: nextTestId,
      );
      expect(board.findById('zombies')?.isTapped, isTrue);
      expect(board.findById('soldiers')?.isTapped, isTrue);
      expect(board.findById('treasures')?.isTapped, isFalse);
    });

    test(
        'ModifyCountersCommand fuzzy-matches phonetic mishearings ("Sapralinks" -> "Saproling")',
        () {
      var board = applyBoardCommand(
        BoardState.initial(),
        CreateTokensCommand(
          name: 'Saproling',
          count: 3,
          colors: const [MtgColor.green],
        ),
        generateId: nextTestId,
      );

      board = applyBoardCommand(
        board,
        ModifyCountersCommand(
          tokenName: 'Sapralinks',
          delta: 1,
          source: CommandSource.voice,
        ),
        generateId: nextTestId,
      );

      expect(board.tokenGroups.length, 1);
      expect(board.tokenGroups.single.name, 'Saproling');
      expect(board.tokenGroups.single.count, 3);
      expect(board.tokenGroups.single.plusOneCounters, 1);
    });

    test('buffing 1 token in a stack splits it; 0 toughness removes creature',
        () {
      var board = applyBoardCommand(
        BoardState.initial(),
        CreateTokensCommand(
          name: 'Saproling',
          count: 5,
          colors: const [MtgColor.green],
        ),
        generateId: nextTestId,
      );

      final baseId = board.tokenGroups.single.id;

      // Put a +1/+1 counter on 1 Saproling:
      board = applyBoardCommand(
        board,
        ModifyCountersCommand(groupId: baseId, delta: 1, count: 1),
        generateId: nextTestId,
      );

      expect(board.tokenGroups.length, 2);
      expect(board.tokenGroups[0].count, 4);
      expect(board.tokenGroups[0].powerToughnessLabel, '1/1');
      expect(board.tokenGroups[1].count, 1);
      expect(board.tokenGroups[1].powerToughnessLabel, '2/2');

      // Apply -1/-1 to the 4 unbuffed 1/1 Saprolings -> 0/0 creatures die (rule 704.5f):
      board = applyBoardCommand(
        board,
        ModifyCountersCommand(groupId: baseId, delta: -1),
        generateId: nextTestId,
      );

      expect(board.tokenGroups.length, 1);
      expect(board.tokenGroups.single.powerToughnessLabel, '2/2');
      expect(board.totalTokenCount, 1);
    });

    test('voice-style removal by plural token name prioritizes tapped/unbuffed',
        () {
      var board = BoardState(
        playerId: 'p1',
        playerName: 'Player 1',
        tokenGroups: [
          TokenGroup(
            id: 'g-buffed',
            name: 'Goblin',
            count: 3,
            plusOneCounters: 2,
            isTapped: false,
          ),
          TokenGroup(
            id: 'g-tapped',
            name: 'Goblin',
            count: 2,
            plusOneCounters: 0,
            isTapped: true,
          ),
          TokenGroup(
            id: 'g-plain',
            name: 'Goblin',
            count: 4,
            plusOneCounters: 0,
            isTapped: false,
          ),
        ],
      );

      // "Remove 4 Goblins" -> removes all 2 tapped first, then 2 from plain stack:
      board = applyBoardCommand(
        board,
        RemoveTokensCommand(
          tokenName: 'Goblins',
          count: 4,
          source: CommandSource.voice,
        ),
        generateId: nextTestId,
      );

      expect(board.findById('g-tapped'), isNull);
      expect(board.findById('g-plain')?.count, 2);
      expect(board.findById('g-buffed')?.count, 3);
    });
  });

  group('BoardNotifier & Hardware SyncTransport', () {
    test('processes incoming hardware commands, publishes updates, and undoes',
        () async {
      final fakeTransport = _FakeSyncTransport();
      final container = ProviderContainer(
        overrides: [
          syncTransportProvider.overrideWithValue(fakeTransport),
          scryfallArtServiceProvider.overrideWithValue(
            ScryfallArtService(enabled: false),
          ),
          soundEffectServiceProvider.overrideWithValue(
            SoundEffectService(enabledInRuntime: false),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Initialize notifier:
      expect(container.read(boardNotifierProvider).totalTokenCount, 0);

      final notifier = container.read(boardNotifierProvider.notifier);
      notifier.dispatch(
        CreateTokensCommand(
          name: 'Zombie',
          count: 4,
          basePower: 2,
          baseToughness: 2,
        ),
      );

      final zombieId =
          container.read(boardNotifierProvider).tokenGroups.single.id;
      expect(container.read(boardNotifierProvider).totalTokenCount, 4);
      expect(fakeTransport.published.length, 1);
      expect(notifier.canUndo, isTrue);

      // Simulate an incoming BLE event from an ESP32-S3 Omni-Puck:
      fakeTransport.controller.add(
        ModifyCountersCommand(
          groupId: zombieId,
          delta: 1,
          source: CommandSource.omniPuck,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        container
            .read(boardNotifierProvider)
            .tokenGroups
            .single
            .powerToughnessLabel,
        '3/3',
      );
      expect(fakeTransport.published.length, 2);

      // Undo reverts the puck counter buff:
      expect(notifier.undo(), isTrue);
      expect(
        container
            .read(boardNotifierProvider)
            .tokenGroups
            .single
            .powerToughnessLabel,
        '2/2',
      );
    });
  });
}
