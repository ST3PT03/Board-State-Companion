/// Pod Player model representing a player at the Commander table.
class PodPlayer {
  const PodPlayer({
    required this.id,
    required this.name,
    this.commanderName = 'Commander',
    this.life = 40,
    this.poison = 0,
    this.commanderTax = 0,
    this.energy = 0,
    this.rad = 0,
    this.commanderDamageReceivedFrom = const {},
    this.isHost = false,
    this.isLocalManual = false,
  });

  final String id;
  final String name;
  final String commanderName;
  final int life;
  final int poison;
  final int commanderTax;
  final int energy;
  final int rad;

  /// Opponent Player ID -> Damage dealt by that opponent's commander to this player.
  final Map<String, int> commanderDamageReceivedFrom;
  final bool isHost;

  /// True when this opponent was added manually on this device (not synced via Wi-Fi Pod).
  final bool isLocalManual;

  /// In MTG Commander, a player loses if:
  /// 1. Life <= 0
  /// 2. Poison >= 10
  /// 3. Any single commander deals >= 21 combat damage to them.
  bool get isDefeated =>
      life <= 0 ||
      poison >= 10 ||
      commanderDamageReceivedFrom.values.any((dmg) => dmg >= 21);

  PodPlayer copyWith({
    String? id,
    String? name,
    String? commanderName,
    int? life,
    int? poison,
    int? commanderTax,
    int? energy,
    int? rad,
    Map<String, int>? commanderDamageReceivedFrom,
    bool? isHost,
    bool? isLocalManual,
  }) {
    return PodPlayer(
      id: id ?? this.id,
      name: name ?? this.name,
      commanderName: commanderName ?? this.commanderName,
      life: life ?? this.life,
      poison: poison ?? this.poison,
      commanderTax: commanderTax ?? this.commanderTax,
      energy: energy ?? this.energy,
      rad: rad ?? this.rad,
      commanderDamageReceivedFrom: commanderDamageReceivedFrom ??
          Map<String, int>.from(this.commanderDamageReceivedFrom),
      isHost: isHost ?? this.isHost,
      isLocalManual: isLocalManual ?? this.isLocalManual,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'commanderName': commanderName,
      'life': life,
      'poison': poison,
      'commanderTax': commanderTax,
      'energy': energy,
      'rad': rad,
      'commanderDamageReceivedFrom': commanderDamageReceivedFrom,
      'isHost': isHost,
      'isLocalManual': isLocalManual,
    };
  }

  factory PodPlayer.fromJson(Map<String, dynamic> json) {
    final rawDmg = json['commanderDamageReceivedFrom'] as Map? ?? {};
    final dmgMap = <String, int>{};
    for (final entry in rawDmg.entries) {
      dmgMap[entry.key.toString()] = (entry.value as num?)?.toInt() ?? 0;
    }

    return PodPlayer(
      id: json['id'] as String? ?? 'unknown',
      name: json['name'] as String? ?? 'Player',
      commanderName: json['commanderName'] as String? ?? 'Commander',
      life: (json['life'] as num?)?.toInt() ?? 40,
      poison: (json['poison'] as num?)?.toInt() ?? 0,
      commanderTax: (json['commanderTax'] as num?)?.toInt() ?? 0,
      energy: (json['energy'] as num?)?.toInt() ?? 0,
      rad: (json['rad'] as num?)?.toInt() ?? 0,
      commanderDamageReceivedFrom: dmgMap,
      isHost: json['isHost'] as bool? ?? false,
      isLocalManual: json['isLocalManual'] as bool? ?? false,
    );
  }
}
