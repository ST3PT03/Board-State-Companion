import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/models/player_counter_type.dart';
import 'app_settings_notifier.dart';

@immutable
class CommanderHudState {
  const CommanderHudState({
    this.life = 40,
    this.poison = 0,
    this.commanderDamage = 0,
    this.commanderTax = 0,
    this.turn = 1,
    this.extraCounters = const {},
  });

  final int life;
  final int poison;
  final int commanderDamage;
  final int commanderTax;
  final int turn;

  /// Values for additional player counters (Energy, Rad, Experience, Storm,
  /// Tickets, Ring Temptation, Monarch, Initiative, City's Blessing).
  final Map<PlayerCounterType, int> extraCounters;

  /// Returns the current value for any [PlayerCounterType].
  int valueOf(PlayerCounterType type) {
    return switch (type) {
      PlayerCounterType.poison => poison,
      PlayerCounterType.commanderTax => commanderTax,
      _ => extraCounters[type] ?? 0,
    };
  }

  /// Formatted display string for a [PlayerCounterType] in the HUD.
  String formattedValueOf(PlayerCounterType type) {
    final val = valueOf(type);
    if (type.isToggleStatus) {
      return val > 0 ? 'YES' : 'OFF';
    }
    if (type == PlayerCounterType.commanderTax) {
      return '+$val';
    }
    if (type == PlayerCounterType.ringTemptation) {
      return '$val/4';
    }
    return '$val';
  }

  /// Whether player has lethal poison (>= 10).
  bool get isPoisonLethal => poison >= 10;

  /// Whether player has received lethal Commander Damage (>= 21).
  bool get isCommanderDamageLethal => commanderDamage >= 21;

  /// Whether life is 0 or below.
  bool get isLifeZero => life <= 0;

  CommanderHudState copyWith({
    int? life,
    int? poison,
    int? commanderDamage,
    int? commanderTax,
    int? turn,
    Map<PlayerCounterType, int>? extraCounters,
  }) {
    return CommanderHudState(
      life: life ?? this.life,
      poison: poison ?? this.poison,
      commanderDamage: commanderDamage ?? this.commanderDamage,
      commanderTax: commanderTax ?? this.commanderTax,
      turn: turn ?? this.turn,
      extraCounters: extraCounters ??
          Map<PlayerCounterType, int>.unmodifiable(this.extraCounters),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CommanderHudState &&
        other.life == life &&
        other.poison == poison &&
        other.commanderDamage == commanderDamage &&
        other.commanderTax == commanderTax &&
        other.turn == turn &&
        mapEquals(other.extraCounters, extraCounters);
  }

  @override
  int get hashCode => Object.hash(
        life,
        poison,
        commanderDamage,
        commanderTax,
        turn,
        Object.hashAllUnordered(
          extraCounters.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

final commanderHudProvider =
    NotifierProvider<CommanderHudNotifier, CommanderHudState>(
  CommanderHudNotifier.new,
);

class CommanderHudNotifier extends Notifier<CommanderHudState> {
  @override
  CommanderHudState build() {
    final startingLife = ref.read(appSettingsProvider).defaultStartingLife;
    return CommanderHudState(life: startingLife);
  }

  void _hapticTick() {
    if (!ref.read(appSettingsProvider).hapticFeedbackEnabled) return;
    unawaited(HapticFeedback.selectionClick().catchError((_) {}));
  }

  void adjustLife(int delta) {
    _hapticTick();
    state = state.copyWith(life: state.life + delta);
  }

  void setLife(int newLife) {
    state = state.copyWith(life: newLife);
  }

  void adjustPoison(int delta) {
    _hapticTick();
    final next = (state.poison + delta).clamp(0, 20);
    state = state.copyWith(poison: next);
  }

  void adjustCommanderDamage(int delta) {
    _hapticTick();
    final next = (state.commanderDamage + delta).clamp(0, 99);
    state = state.copyWith(commanderDamage: next);
  }

  void castCommander() {
    _hapticTick();
    state = state.copyWith(commanderTax: state.commanderTax + 2);
  }

  void adjustCommanderTax(int delta) {
    _hapticTick();
    final next = (state.commanderTax + delta).clamp(0, 50);
    state = state.copyWith(commanderTax: next);
  }

  /// Adjusts any [PlayerCounterType] by [steps] * `type.step` (or toggles boolean statuses).
  void adjustCounter(PlayerCounterType type, int steps) {
    switch (type) {
      case PlayerCounterType.poison:
        adjustPoison(steps * type.step);
      case PlayerCounterType.commanderTax:
        adjustCommanderTax(steps * type.step);
      default:
        _hapticTick();
        final current = state.extraCounters[type] ?? 0;
        final int next;
        if (type.isToggleStatus) {
          next = steps > 0 ? (current > 0 ? 0 : 1) : 0;
        } else {
          next = (current + steps * type.step).clamp(0, type.maxValue);
        }
        final updated = Map<PlayerCounterType, int>.from(state.extraCounters);
        if (next == 0) {
          updated.remove(type);
        } else {
          updated[type] = next;
        }
        state = state.copyWith(extraCounters: updated);
    }
  }

  void nextTurn() {
    _hapticTick();
    state = state.copyWith(turn: state.turn + 1);
  }

  void resetGame({int? startingLifeOverride}) {
    final startingLife = startingLifeOverride ??
        ref.read(appSettingsProvider).defaultStartingLife;
    state = CommanderHudState(
      life: startingLife,
      poison: 0,
      commanderDamage: 0,
      commanderTax: 0,
      turn: 1,
      extraCounters: const {},
    );
  }
}

