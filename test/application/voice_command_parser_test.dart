import 'package:board_state_companion/application/app_settings_notifier.dart';
import 'package:board_state_companion/application/board_notifier.dart';
import 'package:board_state_companion/application/token_enhancers_notifier.dart';
import 'package:board_state_companion/application/voice_command_parser.dart';
import 'package:board_state_companion/domain/commands/board_command.dart';
import 'package:board_state_companion/domain/models/token_group.dart';
import 'package:board_state_companion/presentation/widgets/voice_command_bar.dart';
import 'package:board_state_companion/services/audio/sound_effect_service.dart';
import 'package:board_state_companion/services/scryfall/scryfall_art_service.dart';
import 'package:board_state_companion/services/voice/speech_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSpeechService implements SpeechService {
  void Function(String transcript, bool isFinal)? _onResult;
  void Function(List<String> alternates)? _onAlternates;
  bool stopCalled = false;
  bool warmedUp = false;
  List<String> lastContextualPhrases = const [];

  @override
  Future<void> warmUp() async {
    warmedUp = true;
  }

  @override
  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function(String errorMessage) onError,
  }) async {
    return true;
  }

  @override
  Future<void> startListening({
    required void Function(String transcript, bool isFinal) onResult,
    void Function(List<String> alternates)? onAlternates,
    List<String> contextualPhrases = const [],
  }) async {
    _onResult = onResult;
    _onAlternates = onAlternates;
    lastContextualPhrases = contextualPhrases;
    stopCalled = false;
  }

  void emitPartial(String transcript, {List<String> alternates = const []}) {
    if (alternates.isNotEmpty) {
      _onAlternates?.call(alternates);
    }
    _onResult?.call(transcript, false);
  }

  @override
  Future<void> stopListening() async {
    stopCalled = true;
  }

  @override
  Future<void> cancelListening() async {}
}

void main() {
  group('parseVoiceCommand — Mass Creation, Keywords & +1/+1 Counters', () {
    test('parses mass creature creation with +1/+1 counters (digits & symbols)',
        () {
      final cmd = parseVoiceCommand(
        'Create 8 1/1 red Goblin tokens with 2 +1/+1 counters',
      ) as CreateTokensCommand;

      expect(cmd.count, 8);
      expect(cmd.name, 'Goblin');
      expect(cmd.isCreature, isTrue);
      expect(cmd.basePower, 1);
      expect(cmd.baseToughness, 1);
      expect(cmd.colors, [MtgColor.red]);
      expect(cmd.plusOneCounters, 2);
      expect(cmd.keywords, isEmpty);
      expect(cmd.source, CommandSource.voice);
    });

    test(
        'parses STT collapsed count and P/T (e.g. "511 goblins" or "5, 1 1 goblins" into 5x 1/1)',
        () {
      for (final phrase in [
        'create 511 goblins',
        'make 5 1/1 goblins',
        'make 511 goblins',
        'make a 511 goblin',
        'make me 511 goblins',
        'can you make 5 1/1 goblins',
        'make 51/1 goblins',
        'make 51 1 goblins',
        'make 5 11 goblins',
        'make 5x 1/1 goblins',
        'make 5 one one goblins',
        'create 5, 1 1 goblins',
        'create 5 1 1 goblins',
        'create 5 11 goblins',
        'create 5, 11 goblins',
        'create 5 1/1 goblins',
        'create five one one goblins',
      ]) {
        final cmd = parseVoiceCommand(phrase) as CreateTokensCommand;
        expect(cmd.count, 5, reason: 'Failed count for: $phrase');
        expect(cmd.name, 'Goblin', reason: 'Failed name for: $phrase');
        expect(cmd.basePower, 1, reason: 'Failed power for: $phrase');
        expect(cmd.baseToughness, 1, reason: 'Failed toughness for: $phrase');
      }

      final eldrazi =
          parseVoiceCommand('create a 10/10 eldrazi') as CreateTokensCommand;
      expect(eldrazi.count, 1);
      expect(eldrazi.name, 'Eldrazi');
      expect(eldrazi.basePower, 10);
      expect(eldrazi.baseToughness, 10);

      final kraken =
          parseVoiceCommand('create a 12/12 kraken') as CreateTokensCommand;
      expect(kraken.count, 1);
      expect(kraken.name, 'Kraken');
      expect(kraken.basePower, 12);
      expect(kraken.baseToughness, 12);

      final swarm500 =
          parseVoiceCommand('create 500 goblins') as CreateTokensCommand;
      expect(swarm500.count, 500);
      expect(swarm500.name, 'Goblin');
      expect(swarm500.basePower, 1);
      expect(swarm500.baseToughness, 1);

      final treefolkPt =
          parseVoiceCommand('create 2 2/5 treefolk') as CreateTokensCommand;
      expect(treefolkPt.count, 2);
      expect(treefolkPt.name, 'Treefolk');
      expect(treefolkPt.basePower, 2);
      expect(treefolkPt.baseToughness, 5);

      final soldiers =
          parseVoiceCommand('create 311 soldiers') as CreateTokensCommand;
      expect(soldiers.count, 3);
      expect(soldiers.name, 'Soldier');
      expect(soldiers.basePower, 1);
      expect(soldiers.baseToughness, 1);

      final knights =
          parseVoiceCommand('create 422 knights') as CreateTokensCommand;
      expect(knights.count, 4);
      expect(knights.name, 'Knight');
      expect(knights.basePower, 2);
      expect(knights.baseToughness, 2);

      final saprolings =
          parseVoiceCommand('create 1011 saprolings') as CreateTokensCommand;
      expect(saprolings.count, 10);
      expect(saprolings.name, 'Saproling');
      expect(saprolings.basePower, 1);
      expect(saprolings.baseToughness, 1);
    });

    test(
        'parses "create a 4 4 angel with hex proof and flying" into 4/4 Angel + keyword bubbles',
        () {
      final cmd = parseVoiceCommand(
        'create a 4 4 angel with hex proof and flying',
      ) as CreateTokensCommand;

      expect(cmd.count, 1);
      expect(cmd.name, 'Angel');
      expect(cmd.isCreature, isTrue);
      expect(cmd.basePower, 4);
      expect(cmd.baseToughness, 4);
      expect(cmd.colors, [MtgColor.white]);
      expect(cmd.keywords, ['Hexproof', 'Flying']);
      expect(cmd.plusOneCounters, 0);
    });

    test('parses combined keywords and +1/+1 counters in either order', () {
      final kwFirst = parseVoiceCommand(
        'Create three 2/2 white Knight tokens with vigilance, first strike and two +1/+1 counters',
      ) as CreateTokensCommand;

      expect(kwFirst.count, 3);
      expect(kwFirst.name, 'Knight');
      expect(kwFirst.basePower, 2);
      expect(kwFirst.baseToughness, 2);
      expect(kwFirst.keywords, ['Vigilance', 'First Strike']);
      expect(kwFirst.plusOneCounters, 2);

      final countersFirst = parseVoiceCommand(
        'Create 2 1/1 Spirit tokens with one +1/+1 counter and flying and lifelink',
      ) as CreateTokensCommand;

      expect(countersFirst.count, 2);
      expect(countersFirst.name, 'Spirit');
      expect(countersFirst.plusOneCounters, 1);
      expect(countersFirst.keywords, ['Flying', 'Lifelink']);
    });

    test('separates fast-speech keyword connectors like "flying in vigilance"', () {
      final inConnector = parseVoiceCommand(
        'create 2 angels with flying in vigilance',
      ) as CreateTokensCommand;
      expect(inConnector.name, 'Angel');
      expect(inConnector.count, 2);
      expect(inConnector.keywords, ['Flying', 'Vigilance']);

      final nConnector = parseVoiceCommand(
        'create 3 angels with flying n vigilance and lifelink',
      ) as CreateTokensCommand;
      expect(nConnector.keywords, ['Flying', 'Vigilance', 'Lifelink']);

      final anConnector = parseVoiceCommand(
        'create an angel with flying an vigilance in haste',
      ) as CreateTokensCommand;
      expect(anConnector.keywords, ['Flying', 'Vigilance', 'Haste']);

      final multiWordKw = parseVoiceCommand(
        'create 2 knights with first strike in vigilance',
      ) as CreateTokensCommand;
      expect(multiWordKw.keywords, ['First Strike', 'Vigilance']);

      final wardKw = parseVoiceCommand(
        'create a 4/4 angel with flying in ward 2',
      ) as CreateTokensCommand;
      expect(wardKw.keywords, ['Flying', 'Ward 2']);

      final noConnector = parseVoiceCommand(
        'create 2 angels with flying vigilance',
      ) as CreateTokensCommand;
      expect(noConnector.keywords, ['Flying', 'Vigilance']);

      final grantIn = parseVoiceCommand(
        'give all angels flying in vigilance',
      ) as UpdateTokenGroupCommand;
      expect(grantIn.tokenName, 'Angel');
      expect(grantIn.keywordsToAdd, ['Flying', 'Vigilance']);

      final deduped = parseVoiceCommand(
        'create an angel with flying and flying',
      ) as CreateTokensCommand;
      expect(deduped.keywords, ['Flying']);

      final customPhrase = parseVoiceCommand(
        'create a knight with protection from red',
      ) as CreateTokensCommand;
      expect(customPhrase.keywords, ['Protection From Red']);
    });

    test('parses Marit Lage variants (20/20, phonetic mishearings, default keywords)', () {
      const phrases = [
        'create a 20/20 Marit Lage',
        'create 1 20 20 Marit Lage',
        'create 20 20 Marit Lage',
        'create a twenty by twenty marit lage',
        'create a 20/20 maarit lage',
        'create a merit lage',
        'create a 20/20 merit large',
      ];
      for (final phrase in phrases) {
        final cmd = parseVoiceCommand(phrase) as CreateTokensCommand;
        expect(cmd.name, 'Marit Lage', reason: 'phrase: $phrase');
        expect(cmd.count, 1, reason: 'phrase: $phrase');
        expect(cmd.basePower, 20, reason: 'phrase: $phrase');
        expect(cmd.baseToughness, 20, reason: 'phrase: $phrase');
        expect(cmd.colors, [MtgColor.black], reason: 'phrase: $phrase');
        expect(
          cmd.keywords,
          containsAll(['Flying', 'Indestructible']),
          reason: 'phrase: $phrase',
        );
      }
    });

    test('extracts keywords anywhere, fuzzy keywords, and conversational tapped phrasing', () {
      final beforeNoun = parseVoiceCommand(
        'create 2 flying vigilance angels',
      ) as CreateTokensCommand;
      expect(beforeNoun.name, 'Angel');
      expect(beforeNoun.count, 2);
      expect(beforeNoun.keywords, ['Flying', 'Vigilance']);

      final theyHave = parseVoiceCommand(
        'create 3 angels they have flying and lifelink',
      ) as CreateTokensCommand;
      expect(theyHave.name, 'Angel');
      expect(theyHave.count, 3);
      expect(theyHave.keywords, ['Flying', 'Lifelink']);

      final fuzzyKw = parseVoiceCommand(
        'create 2 angels with flying in vigilents and indestructable',
      ) as CreateTokensCommand;
      expect(fuzzyKw.keywords, ['Flying', 'Vigilance', 'Indestructible']);

      final enteringTapped = parseVoiceCommand(
        'create 3 treasures entering tapped',
      ) as CreateTokensCommand;
      expect(enteringTapped.name, 'Treasure');
      expect(enteringTapped.count, 3);
      expect(enteringTapped.isTapped, isTrue);

      final kwAndEnteringTapped = parseVoiceCommand(
        'create 2 angels with flying and vigilance entering tapped',
      ) as CreateTokensCommand;
      expect(kwAndEnteringTapped.name, 'Angel');
      expect(kwAndEnteringTapped.isTapped, isTrue);
      expect(kwAndEnteringTapped.keywords, ['Flying', 'Vigilance']);
    });

    test('chains multiple commands in one breath and resolves pronouns', () {
      final chainedPronoun = parseVoiceCommands(
        'make 4 goblins and give them haste',
      );
      expect(chainedPronoun.length, 2);
      final create = chainedPronoun[0] as CreateTokensCommand;
      expect(create.name, 'Goblin');
      expect(create.count, 4);
      final update = chainedPronoun[1] as UpdateTokenGroupCommand;
      expect(update.tokenName, 'Goblin');
      expect(update.keywordsToAdd, ['Haste']);

      final chainedTwoTargets = parseVoiceCommands(
        'make 5 goblins and tap 3 treasures',
      );
      expect(chainedTwoTargets.length, 2);
      expect((chainedTwoTargets[0] as CreateTokensCommand).name, 'Goblin');
      final tap = chainedTwoTargets[1] as SetTappedCommand;
      expect(tap.tokenName, 'Treasure');
      expect(tap.count, 3);
    });

    test(
        'parses spoken words and STT variations ("one one", "plus one plus one")',
        () {
      final cmd = parseVoiceCommand(
        'Make twenty five one one white soldier tokens with three plus one plus one counters on them',
      ) as CreateTokensCommand;

      expect(cmd.count, 25);
      expect(cmd.name, 'Soldier');
      expect(cmd.basePower, 1);
      expect(cmd.baseToughness, 1);
      expect(cmd.colors, [MtgColor.white]);
      expect(cmd.plusOneCounters, 3);
    });

    test('applies Commander presets for Treasures and Zombies when P/T omitted',
        () {
      final treasure = parseVoiceCommand(
        'Create five tapped Treasure tokens',
      ) as CreateTokensCommand;

      expect(treasure.count, 5);
      expect(treasure.name, 'Treasure');
      expect(treasure.isCreature, isFalse);
      expect(treasure.isTapped, isTrue);

      final zombies = parseVoiceCommand(
        'Create six Zombies with a +1/+1 counter',
      ) as CreateTokensCommand;

      expect(zombies.count, 6);
      expect(zombies.name, 'Zombie');
      expect(zombies.isCreature, isTrue);
      expect(zombies.basePower, 2);
      expect(zombies.baseToughness, 2);
      expect(zombies.colors, [MtgColor.black]);
      expect(zombies.plusOneCounters, 1);
    });

    test('handles multicolor creature creation ("2/1 white and black Inkling")',
        () {
      final inkling = parseVoiceCommand(
        'Create four 2 by 1 white and black Inkling creature tokens',
      ) as CreateTokensCommand;

      expect(inkling.count, 4);
      expect(inkling.name, 'Inkling');
      expect(inkling.basePower, 2);
      expect(inkling.baseToughness, 1);
      expect(inkling.colors, containsAll([MtgColor.white, MtgColor.black]));
    });
  });

  group('parseVoiceCommand — Counter Buffs & Saproling STT Mishearings', () {
    test(
        'parses "add 3 1/1 counters to sapralinks" as ModifyCountersCommand (NOT CreateTokensCommand!)',
        () {
      final cmd = parseVoiceCommand(
        'add 3 1/1 counters to sapralinks',
      );

      expect(cmd, isA<ModifyCountersCommand>());
      final buff = cmd! as ModifyCountersCommand;
      expect(buff.delta, 3);
      expect(buff.tokenName, 'Saproling');
      expect(buff.allCreatures, isFalse);
    });

    test('parses "put a +1/+1 counter on sapraling" and "all creatures"', () {
      final sap = parseVoiceCommand(
        'put a +1/+1 counter on the sapraling',
      )! as ModifyCountersCommand;
      expect(sap.delta, 1);
      expect(sap.tokenName, 'Saproling');

      final all = parseVoiceCommand(
        'put two plus one plus one counters on all creatures',
      )! as ModifyCountersCommand;
      expect(all.delta, 2);
      expect(all.allCreatures, isTrue);
      expect(all.tokenName, isNull);
    });
  });

  group('parseVoiceCommand — Mass Tap, Removal & Tabletop Shortcuts', () {
    test('parses "tap all zombies" and "tap all creatures"', () {
      final tapZombies = parseVoiceCommand(
        'tap all zombies',
      )! as SetTappedCommand;
      expect(tapZombies.isTapped, isTrue);
      expect(tapZombies.tokenName, 'Zombie');
      expect(tapZombies.allCreatures, isFalse);

      final tapCreatures = parseVoiceCommand(
        'tap all creatures',
      )! as SetTappedCommand;
      expect(tapCreatures.isTapped, isTrue);
      expect(tapCreatures.allCreatures, isTrue);
      expect(tapCreatures.tokenName, isNull);

      final untapCreatures = parseVoiceCommand(
        'untap all creatures',
      )! as SetTappedCommand;
      expect(untapCreatures.isTapped, isFalse);
      expect(untapCreatures.allCreatures, isTrue);
    });

    test('parses numbered and "all" token removal commands', () {
      final partial = parseVoiceCommand(
        'Remove four Goblin tokens',
      ) as RemoveTokensCommand;
      expect(partial.tokenName, 'Goblin');
      expect(partial.count, 4);

      final wipeType = parseVoiceCommand(
        'Destroy all Soldiers',
      ) as RemoveTokensCommand;
      expect(wipeType.tokenName, 'Soldier');
      expect(wipeType.count, isNull);
    });

    test('parses untap all and board wipe commands', () {
      expect(parseVoiceCommand('Untap all'), isA<UntapAllCommand>());
      expect(parseVoiceCommand('Board wipe'), isA<ClearBoardCommand>());
    });

    test('parses keyword granting and removal commands for all or subset of tokens', () {
      final grantAllGoblins = parseVoiceCommand('give all Goblins Flying')! as UpdateTokenGroupCommand;
      expect(grantAllGoblins.tokenName, 'Goblin');
      expect(grantAllGoblins.allCreatures, isFalse);
      expect(grantAllGoblins.count, isNull);
      expect(grantAllGoblins.keywordsToAdd, contains('Flying'));

      final giveSubset = parseVoiceCommand('give 2 Soldiers Lifelink')! as UpdateTokenGroupCommand;
      expect(giveSubset.tokenName, 'Soldier');
      expect(giveSubset.count, 2);
      expect(giveSubset.keywordsToAdd, contains('Lifelink'));

      final grantAllCreatures = parseVoiceCommand('grant Trample to all creatures')! as UpdateTokenGroupCommand;
      expect(grantAllCreatures.allCreatures, isTrue);
      expect(grantAllCreatures.keywordsToAdd, contains('Trample'));

      final removeKw = parseVoiceCommand('remove Flying from Goblins')! as UpdateTokenGroupCommand;
      expect(removeKw.tokenName, 'Goblin');
      expect(removeKw.keywordsToRemove, contains('Flying'));
    });
  });

  group('VoiceController integration with BoardNotifier', () {
    test('grants keywords to existing tokens via voice command and splits subsets', () {
      final container = ProviderContainer(
        overrides: [
          scryfallArtServiceProvider.overrideWithValue(
            ScryfallArtService(enabled: false),
          ),
          soundEffectServiceProvider.overrideWithValue(
            SoundEffectService(enabledInRuntime: false),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Create 5 Goblins:
      container.read(voiceControllerProvider.notifier).submitPhrase(
            'Create 5 1/1 red Goblin tokens',
          );
      expect(container.read(boardNotifierProvider).totalTokenCount, 5);
      expect(container.read(boardNotifierProvider).tokenGroups.first.keywords, isEmpty);

      // Grant Flying to all Goblins:
      final granted = container.read(voiceControllerProvider.notifier).submitPhrase(
            'give all Goblins Flying',
          );
      expect(granted, isTrue);
      expect(container.read(boardNotifierProvider).tokenGroups.first.keywords, contains('Flying'));

      // Give 2 Goblins Lifelink (splits into 2 with Lifelink + 3 without):
      final split = container.read(voiceControllerProvider.notifier).submitPhrase(
            'give 2 Goblins Lifelink',
          );
      expect(split, isTrue);
      final groups = container.read(boardNotifierProvider).tokenGroups;
      expect(groups.length, 2);
      final withLifelink = groups.firstWhere((g) => g.keywords.contains('Lifelink'));
      expect(withLifelink.count, 2);
      expect(withLifelink.keywords, containsAll(['Flying', 'Lifelink']));
    });
    test(
        'creates Saprolings then buffs existing Saprolings via misheard voice phrase without creating new tokens',
        () {
      final container = ProviderContainer(
        overrides: [
          scryfallArtServiceProvider.overrideWithValue(
            ScryfallArtService(enabled: false),
          ),
          soundEffectServiceProvider.overrideWithValue(
            SoundEffectService(enabledInRuntime: false),
          ),
        ],
      );
      addTearDown(container.dispose);

      final created =
          container.read(voiceControllerProvider.notifier).submitPhrase(
                'Create 4 1/1 green Saproling tokens',
              );
      expect(created, isTrue);
      expect(container.read(boardNotifierProvider).totalTokenCount, 4);

      // Now simulate STT mishearing "add 1/1 counters to sapralinks":
      final buffed =
          container.read(voiceControllerProvider.notifier).submitPhrase(
                'add 2 1/1 counters to sapralinks',
              );
      expect(buffed, isTrue);

      final board = container.read(boardNotifierProvider);
      expect(board.tokenGroups.length, 1);
      expect(board.totalTokenCount, 4);
      expect(board.tokenGroups.single.name, 'Saproling');
      expect(board.tokenGroups.single.plusOneCounters, 2);
      expect(board.tokenGroups.single.powerToughnessLabel, '3/3');
    });

    test(
        'recognizes Merfolk STT mishearings (murtholk, mur folk, mer folk, etc.) across create, buff, tap, and remove',
        () {
      for (final phrase in [
        'create 5 murtholks',
        'create 5 mur folk',
        'create 5 mer folk',
        'create 5 mer-folk',
        'create 5 mur-folk',
        'create 5 murth oak',
        'create 5 murph oak',
        'create 5 norfolk',
        'create 5 north folk',
        'create 5 mirtholks',
        "create 5 merfolk's",
        '5 mur folk',
        '5 murtholks',
      ]) {
        final cmd = parseVoiceCommand(phrase) as CreateTokensCommand;
        expect(cmd.count, 5, reason: 'Failed count for: $phrase');
        expect(cmd.name, 'Merfolk', reason: 'Failed name for: $phrase');
        expect(cmd.isCreature, isTrue, reason: 'Failed isCreature for: $phrase');
        expect(cmd.basePower, 1, reason: 'Failed power for: $phrase');
        expect(cmd.baseToughness, 1, reason: 'Failed toughness for: $phrase');
        expect(cmd.colors, [MtgColor.blue], reason: 'Failed color for: $phrase');
      }

      final tapCmd = parseVoiceCommand('tap all murtholks') as SetTappedCommand;
      expect(tapCmd.tokenName, 'Merfolk');
      expect(tapCmd.isTapped, isTrue);

      final buffCmd =
          parseVoiceCommand('add 2 +1/+1 counters to mur folk') as ModifyCountersCommand;
      expect(buffCmd.tokenName, 'Merfolk');
      expect(buffCmd.delta, 2);

      final removeCmd =
          parseVoiceCommand('remove 3 murtholks') as RemoveTokensCommand;
      expect(removeCmd.tokenName, 'Merfolk');
      expect(removeCmd.count, 3);

      // Other phonetic mishearings & non-false-positive check:
      final treefolk =
          parseVoiceCommand('create 2 tree folk') as CreateTokensCommand;
      expect(treefolk.name, 'Treefolk');
      expect(treefolk.basePower, 2);
      expect(treefolk.baseToughness, 5);

      final custom =
          parseVoiceCommand('create a 2/2 Dragonborn') as CreateTokensCommand;
      expect(custom.name, 'Dragonborn');

      // Custom user-defined voice alias:
      final aliased = parseVoiceCommand(
        'create 3 myrtle',
        customAliases: const {'myrtle': 'merfolk'},
      ) as CreateTokensCommand;
      expect(aliased.name, 'Merfolk');
      expect(aliased.count, 3);
      expect(aliased.colors, [MtgColor.blue]);
    });

    test('supports speech alternates fallback and voice enhancer toggles', () {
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

      // Alternates fallback when top transcript fails to parse:
      final okAlt = container.read(voiceControllerProvider.notifier).submitPhrase(
            'some random noise',
            alternates: const ['create 4 mur folk'],
          );
      expect(okAlt, isTrue);
      expect(container.read(boardNotifierProvider).tokenGroups.single.name, 'Merfolk');
      expect(container.read(boardNotifierProvider).totalTokenCount, 4);

      // Voice enhancer toggles:
      final bannerOn = container
          .read(voiceControllerProvider.notifier)
          .submitPhrase('turn on Banner of Kinship');
      expect(bannerOn, isTrue);
      expect(
        container.read(tokenEnhancersProvider).activePtCardIds,
        contains('banner_of_kinship'),
      );

      final parallelOn = container
          .read(voiceControllerProvider.notifier)
          .submitPhrase('enable Parallel Lives');
      expect(parallelOn, isTrue);
      expect(container.read(tokenEnhancersProvider).effectiveMultiplier, 2);

      final resetAll = container
          .read(voiceControllerProvider.notifier)
          .submitPhrase('reset multipliers');
      expect(resetAll, isTrue);
      expect(container.read(tokenEnhancersProvider).hasAnyActiveEnhancer, isFalse);
    });

    test(
        'scores STT alternates to prefer MTG presets over digit-contaminated names',
        () {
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

      // Even if rank #0 parses with a bogus numeric name ("511 Froblins"),
      // alternate #1 ("create 5 1/1 goblins") wins via MTG alternate scoring.
      final ok = container.read(voiceControllerProvider.notifier).submitPhrase(
            'create 511 froblins',
            alternates: const ['create 5 1/1 goblins'],
          );
      expect(ok, isTrue);
      final group = container.read(boardNotifierProvider).tokenGroups.single;
      expect(group.name, 'Goblin');
      expect(group.count, 5);
      expect(group.basePower, 1);
      expect(group.baseToughness, 1);
    });

    test(
        'auto-commits high-confidence partial transcripts and supports instant hold-to-talk',
        () async {
      final fakeSpeech = _FakeSpeechService();
      final container = ProviderContainer(
        overrides: [
          appSettingsPersistenceEnabledProvider.overrideWithValue(false),
          scryfallArtServiceProvider.overrideWithValue(
            ScryfallArtService(enabled: false),
          ),
          soundEffectServiceProvider.overrideWithValue(
            SoundEffectService(enabledInRuntime: false),
          ),
          speechServiceProvider.overrideWithValue(fakeSpeech),
        ],
      );
      addTearDown(container.dispose);

      final voice = container.read(voiceControllerProvider.notifier);
      await voice.warmUp();
      expect(fakeSpeech.warmedUp, isTrue);

      // Tap-to-listen + partial auto-commit without waiting for isFinal:
      await voice.toggleListening();
      expect(fakeSpeech.lastContextualPhrases, contains('Goblin'));
      expect(container.read(voiceControllerProvider).isListening, isTrue);

      fakeSpeech.emitPartial('make 5 1/1 goblins');
      await Future<void>.delayed(
        VoiceController.partialAutoCommitDelay +
            const Duration(milliseconds: 120),
      );

      expect(fakeSpeech.stopCalled, isTrue);
      expect(container.read(voiceControllerProvider).isListening, isFalse);
      final goblinGroup = container
          .read(boardNotifierProvider)
          .tokenGroups
          .firstWhere((g) => g.name == 'Goblin');
      expect(goblinGroup.count, 5);

      // Hold-to-talk must NOT auto-commit early while held; it commits on release:
      await voice.startHoldToTalk();
      expect(container.read(voiceControllerProvider).isListening, isTrue);
      expect(container.read(voiceControllerProvider).isHoldToTalk, isTrue);

      fakeSpeech.emitPartial('create 3 treasures');
      await Future<void>.delayed(
        VoiceController.partialAutoCommitDelay +
            const Duration(milliseconds: 120),
      );
      expect(container.read(voiceControllerProvider).isListening, isTrue);
      expect(
        container
            .read(boardNotifierProvider)
            .tokenGroups
            .where((g) => g.name == 'Treasure'),
        isEmpty,
      );

      await voice.finishHoldToTalk();
      expect(fakeSpeech.stopCalled, isTrue);
      expect(container.read(voiceControllerProvider).isListening, isFalse);
      expect(container.read(voiceControllerProvider).isHoldToTalk, isFalse);
      final treasureGroup = container
          .read(boardNotifierProvider)
          .tokenGroups
          .firstWhere((g) => g.name == 'Treasure');
      expect(treasureGroup.count, 3);
    });

    test('incomplete partial like "create" does not auto-commit or error early', () async {
      final fakeSpeech = _FakeSpeechService();
      final container = ProviderContainer(
        overrides: [
          appSettingsPersistenceEnabledProvider.overrideWithValue(false),
          scryfallArtServiceProvider.overrideWithValue(
            ScryfallArtService(enabled: false),
          ),
          soundEffectServiceProvider.overrideWithValue(
            SoundEffectService(enabledInRuntime: false),
          ),
          speechServiceProvider.overrideWithValue(fakeSpeech),
        ],
      );
      addTearDown(container.dispose);

      final voice = container.read(voiceControllerProvider.notifier);
      await voice.toggleListening();
      expect(container.read(voiceControllerProvider).isListening, isTrue);

      // Pause after saying just "create" — must stay listening without error:
      fakeSpeech.emitPartial('create');
      await Future<void>.delayed(
        VoiceController.partialAutoCommitDelay +
            const Duration(milliseconds: 120),
      );
      expect(container.read(voiceControllerProvider).isListening, isTrue);
      expect(container.read(voiceControllerProvider).isError, isFalse);
      expect(container.read(voiceControllerProvider).feedbackMessage, isNull);
      expect(fakeSpeech.stopCalled, isFalse);

      // Continue the sentence — now it auto-commits cleanly:
      fakeSpeech.emitPartial('create 5 1/1 goblins');
      await Future<void>.delayed(
        VoiceController.partialAutoCommitDelay +
            const Duration(milliseconds: 120),
      );
      expect(container.read(voiceControllerProvider).isListening, isFalse);
      expect(container.read(voiceControllerProvider).isError, isFalse);
      final goblinGroup = container
          .read(boardNotifierProvider)
          .tokenGroups
          .firstWhere((g) => g.name == 'Goblin');
      expect(goblinGroup.count, 5);
    });

    test('resolves pronoun follow-ups and passes dynamic board/deck contextual phrases', () async {
      final fakeSpeech = _FakeSpeechService();
      final container = ProviderContainer(
        overrides: [
          appSettingsPersistenceEnabledProvider.overrideWithValue(false),
          scryfallArtServiceProvider.overrideWithValue(
            ScryfallArtService(enabled: false),
          ),
          soundEffectServiceProvider.overrideWithValue(
            SoundEffectService(enabledInRuntime: false),
          ),
          speechServiceProvider.overrideWithValue(fakeSpeech),
        ],
      );
      addTearDown(container.dispose);

      final voice = container.read(voiceControllerProvider.notifier);
      expect(voice.submitPhrase('create 4 goblins'), isTrue);
      expect(voice.submitPhrase('give them flying'), isTrue);
      expect(voice.submitPhrase('buff them by 2'), isTrue);

      final goblins = container
          .read(boardNotifierProvider)
          .tokenGroups
          .firstWhere((g) => g.name == 'Goblin');
      expect(goblins.count, 4);
      expect(goblins.keywords, contains('Flying'));
      expect(goblins.plusOneCounters, 2);

      // Add a custom token directly on board to ensure dynamic contextual phrases include it:
      container.read(boardNotifierProvider.notifier).dispatch(
            CreateTokensCommand(
              name: 'Reliquary Construct',
              count: 1,
              basePower: 3,
              baseToughness: 3,
              colors: const [MtgColor.colorless],
            ),
          );
      await voice.toggleListening();
      expect(fakeSpeech.lastContextualPhrases, contains('Reliquary Construct'));
      expect(fakeSpeech.lastContextualPhrases, contains('Goblin'));
    });

    testWidgets('Teach button saves custom voice alias and re-runs failed phrase', (tester) async {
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
              body: VoiceCommandBar(onOpenManualCreate: () {}),
            ),
          ),
        ),
      );

      // Trigger an unrecognized phrase:
      container.read(voiceControllerProvider.notifier).submitPhrase('glorb');
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('voice-teach-alias-button')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('voice-teach-alias-button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('teach-alias-target-input')),
        'create 1 20/20 marit lage',
      );
      await tester.tap(find.byKey(const ValueKey('teach-alias-save-button')));
      await tester.pumpAndSettle();

      expect(
        container.read(appSettingsProvider).customVoiceAliases['glorb'],
        'create 1 20/20 marit lage',
      );
      expect(
        container
            .read(boardNotifierProvider)
            .tokenGroups
            .any((g) => g.name == 'Marit Lage'),
        isTrue,
      );

      // Drain the 3s feedback auto-dismiss timer cleanly:
      await tester.pump(VoiceController.feedbackAutoDismissDuration);
    });
  });
}
