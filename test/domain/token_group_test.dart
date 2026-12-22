import 'package:board_state_companion/domain/commands/board_command.dart';
import 'package:board_state_companion/domain/models/board_state.dart';
import 'package:board_state_companion/domain/models/token_group.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TokenGroup', () {
    test('computes effective power/toughness with +1/+1 counters', () {
      final goblin = TokenGroup(
        id: 'g1',
        name: 'Goblin',
        basePower: 1,
        baseToughness: 1,
        colors: const [MtgColor.red],
        count: 5,
        plusOneCounters: 2,
      );

      expect(goblin.effectivePower, 3);
      expect(goblin.effectiveToughness, 3);
      expect(goblin.powerToughnessLabel, '3/3');
    });

    test('normalizes color order and case for mergeKey & canMergeWith', () {
      final stackA = TokenGroup(
        id: 'a',
        name: '  Elf Warrior ',
        basePower: 2,
        baseToughness: 2,
        colors: const [MtgColor.green, MtgColor.white],
        count: 3,
        plusOneCounters: 1,
      );

      final stackB = TokenGroup(
        id: 'b',
        name: 'elf warrior',
        basePower: 2,
        baseToughness: 2,
        colors: const [MtgColor.white, MtgColor.green],
        count: 2,
        plusOneCounters: 1,
      );

      final tappedStack = stackB.copyWith(isTapped: true);

      expect(stackA.mergeKey, stackB.mergeKey);
      expect(stackA.canMergeWith(stackB), isTrue);
      expect(stackA.canMergeWith(tappedStack), isFalse);
    });

    test('prevents merging stacks bound to two different Omni-Pucks', () {
      final puckOneStack = TokenGroup(
        id: '1',
        name: 'Soldier',
        assignedPuckId: 'omni-puck-01',
      );
      final unboundSplit = TokenGroup(
        id: '2',
        name: 'Soldier',
      );
      final puckTwoStack = TokenGroup(
        id: '3',
        name: 'Soldier',
        assignedPuckId: 'omni-puck-02',
      );

      // Unbound split token can merge back into its puck-bound parent stack:
      expect(puckOneStack.canMergeWith(unboundSplit), isTrue);
      // Two distinct physical pucks tracking separate stacks stay separate:
      expect(puckOneStack.canMergeWith(puckTwoStack), isFalse);
    });

    test('round-trips TokenGroup and BoardState through JSON', () {
      final originalState = BoardState(
        playerId: 'p1',
        playerName: 'Commander Player',
        tokenGroups: [
          TokenGroup(
            id: 't1',
            name: 'Saproling',
            basePower: 1,
            baseToughness: 1,
            colors: const [MtgColor.green],
            count: 8,
            plusOneCounters: 3,
          ),
          TokenGroup(
            id: 't2',
            name: 'Treasure',
            isCreature: false,
            count: 4,
            isTapped: true,
            assignedPuckId: 'puck-alpha',
          ),
        ],
      );

      final json = originalState.toJson();
      final restored = BoardState.fromJson(json);

      expect(restored, originalState);
      expect(restored.totalTokenCount, 12);
      expect(restored.untappedTokenCount, 8);
      expect(restored.findById('t2')?.assignedPuckId, 'puck-alpha');
    });
  });

  group('BoardCommand serialization', () {
    test('round-trips CreateTokensCommand and ModifyCountersCommand', () {
      final create = CreateTokensCommand(
        name: 'Zombie',
        count: 6,
        basePower: 2,
        baseToughness: 2,
        colors: const [MtgColor.black],
        plusOneCounters: 1,
        source: CommandSource.voice,
      );

      final decodedCreate =
          BoardCommand.fromJson(create.toJson()) as CreateTokensCommand;
      expect(decodedCreate.name, 'Zombie');
      expect(decodedCreate.count, 6);
      expect(decodedCreate.basePower, 2);
      expect(decodedCreate.plusOneCounters, 1);
      expect(decodedCreate.colors, [MtgColor.black]);
      expect(decodedCreate.source, CommandSource.voice);

      final buff = ModifyCountersCommand(
        groupId: 'z1',
        delta: 1,
        count: 1,
        source: CommandSource.omniPuck,
      );

      final decodedBuff =
          BoardCommand.fromJson(buff.toJson()) as ModifyCountersCommand;
      expect(decodedBuff.groupId, 'z1');
      expect(decodedBuff.delta, 1);
      expect(decodedBuff.count, 1);
      expect(decodedBuff.source, CommandSource.omniPuck);
    });
  });
}
