import 'package:flutter/material.dart';

/// Player-level counters and table statuses that can be individually enabled
/// or disabled in Settings and tracked in the Commander Mini-HUD.
enum PlayerCounterType {
  poison(
    id: 'poison',
    label: 'Poison',
    shortLabel: 'Poison',
    subLabel: '10 fatal',
    icon: Icons.warning_amber_rounded,
    color: Color(0xFFFFB300),
    step: 1,
    maxValue: 20,
    isToggleStatus: false,
    defaultEnabled: true,
    ruleTitle: 'Poison Counters (10 Fatal)',
    ruleDescription:
        'Creatures with Infect or Toxic deal damage to players as Poison Counters.\n\n'
        'Accumulating 10 or more poison counters causes a player to lose the game immediately as a state-based action.',
  ),
  commanderTax(
    id: 'commanderTax',
    label: 'Cmdr Tax',
    shortLabel: 'Tax',
    subLabel: '+2 mana',
    icon: Icons.shield_outlined,
    color: Color(0xFFF0B429),
    step: 2,
    maxValue: 50,
    isToggleStatus: false,
    defaultEnabled: true,
    ruleTitle: 'Commander Tax (+2 Mana)',
    ruleDescription:
        'Each additional time you cast your Commander from the Command Zone costs {2} generic mana more for each previous time it was cast from the Command Zone this game.',
  ),
  energy(
    id: 'energy',
    label: 'Energy',
    shortLabel: 'Energy',
    subLabel: '{E} reserve',
    icon: Icons.bolt_rounded,
    color: Color(0xFF00E5FF),
    step: 1,
    maxValue: 99,
    isToggleStatus: false,
    defaultEnabled: true,
    ruleTitle: 'Energy Counters ({E})',
    ruleDescription:
        'Energy counters ({E}) are placed directly on a player (from Kaladesh, Fallout, and Modern Horizons cards).\n\n'
        'Unlike mana, unspent Energy counters do not empty as steps and phases end—they stay with you until spent.',
  ),
  rad(
    id: 'rad',
    label: 'Rad',
    shortLabel: 'Rad',
    subLabel: 'Mill & 1 life',
    icon: Icons.coronavirus_rounded,
    color: Color(0xFF39FF14),
    step: 1,
    maxValue: 99,
    isToggleStatus: false,
    defaultEnabled: true,
    ruleTitle: 'Rad Counters (Radiation)',
    ruleDescription:
        'At the beginning of your precombat main phase, if you have any Rad counters, mill that many cards.\n\n'
        'For each nonland card milled this way, you lose 1 life and remove 1 Rad counter.',
  ),
  experience(
    id: 'experience',
    label: 'Experience',
    shortLabel: 'XP',
    subLabel: 'Player XP',
    icon: Icons.military_tech_rounded,
    color: Color(0xFFC084FC),
    step: 1,
    maxValue: 99,
    isToggleStatus: false,
    defaultEnabled: false,
    ruleTitle: 'Experience Counters (XP)',
    ruleDescription:
        'Experience counters are placed directly on a player (used by commanders like Meren, Ezuri, Mizzix, Daxos, Otharri, and Minthara).\n\n'
        'They remain on the player even if your Commander leaves the battlefield.',
  ),
  tickets(
    id: 'tickets',
    label: 'Tickets',
    shortLabel: 'Tickets',
    subLabel: '{TK} pool',
    icon: Icons.confirmation_number_rounded,
    color: Color(0xFFFF2E93),
    step: 1,
    maxValue: 99,
    isToggleStatus: false,
    defaultEnabled: false,
    ruleTitle: 'Ticket Counters ({TK})',
    ruleDescription:
        'Ticket counters ({TK}) are placed on players from Unfinity / Stickers & Attraction cards and stay with the player until spent.',
  ),
  storm(
    id: 'storm',
    label: 'Storm',
    shortLabel: 'Storm',
    subLabel: 'Spells this turn',
    icon: Icons.cyclone_rounded,
    color: Color(0xFF38BDF8),
    step: 1,
    maxValue: 99,
    isToggleStatus: false,
    defaultEnabled: false,
    ruleTitle: 'Storm Count (Spells Cast This Turn)',
    ruleDescription:
        'Tracks the total number of spells cast during the current turn for Storm, Aetherflux Reservoir, and spellslinger decks.',
  ),
  ringTemptation(
    id: 'ringTemptation',
    label: 'The Ring',
    shortLabel: 'Ring',
    subLabel: 'Tier 0–4',
    icon: Icons.radio_button_checked_rounded,
    color: Color(0xFFFFD700),
    step: 1,
    maxValue: 4,
    isToggleStatus: false,
    defaultEnabled: false,
    ruleTitle: 'The Ring Tempts You (Tier 1–4)',
    ruleDescription:
        'Tracks how many times The Ring has tempted you (up to Tier 4):\n'
        '• Tier 1: Ring-bearer is legendary & can\'t be blocked by creatures with greater power.\n'
        '• Tier 2: Whenever Ring-bearer attacks, draw a card, then discard a card.\n'
        '• Tier 3: Whenever Ring-bearer becomes blocked, blocker\'s controller sacrifices it at end of combat.\n'
        '• Tier 4: Whenever Ring-bearer deals combat damage to a player, each opponent loses 3 life.',
  ),
  monarch(
    id: 'monarch',
    label: 'Monarch',
    shortLabel: 'Monarch',
    subLabel: 'Draw at end step',
    icon: Icons.workspace_premium_rounded,
    color: Color(0xFFFFC83B),
    step: 1,
    maxValue: 1,
    isToggleStatus: true,
    defaultEnabled: false,
    ruleTitle: 'The Monarch',
    ruleDescription:
        '• At the beginning of the Monarch\'s end step, that player draws a card.\n'
        '• Whenever a creature deals combat damage to the Monarch, its controller becomes the Monarch.',
  ),
  initiative(
    id: 'initiative',
    label: 'Initiative',
    shortLabel: 'Initiative',
    subLabel: 'Undercity upkeep',
    icon: Icons.explore_rounded,
    color: Color(0xFF10B981),
    step: 1,
    maxValue: 1,
    isToggleStatus: true,
    defaultEnabled: false,
    ruleTitle: 'The Initiative (Undercity)',
    ruleDescription:
        '• Whenever a player takes the Initiative, and at the beginning of that player\'s upkeep, they venture into the Undercity.\n'
        '• Dealing combat damage to the player with the Initiative steals it.',
  ),
  citysBlessing(
    id: 'citysBlessing',
    label: "City's Blessing",
    shortLabel: 'Ascend',
    subLabel: '10+ permanents',
    icon: Icons.wb_sunny_rounded,
    color: Color(0xFFF59E0B),
    step: 1,
    maxValue: 1,
    isToggleStatus: true,
    defaultEnabled: false,
    ruleTitle: "City's Blessing (Ascend)",
    ruleDescription:
        "Once you control 10 or more permanents with an Ascend card, you get the City's Blessing for the rest of the game.",
  );

  const PlayerCounterType({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.subLabel,
    required this.icon,
    required this.color,
    required this.step,
    required this.maxValue,
    required this.isToggleStatus,
    required this.defaultEnabled,
    required this.ruleTitle,
    required this.ruleDescription,
  });

  final String id;
  final String label;
  final String shortLabel;
  final String subLabel;
  final IconData icon;
  final Color color;
  final int step;
  final int maxValue;
  final bool isToggleStatus;
  final bool defaultEnabled;
  final String ruleTitle;
  final String ruleDescription;

  static Set<PlayerCounterType> get defaultEnabledSet => PlayerCounterType
      .values
      .where((c) => c.defaultEnabled)
      .toSet();

  static PlayerCounterType? fromId(String rawId) {
    for (final c in PlayerCounterType.values) {
      if (c.id == rawId) return c;
    }
    return null;
  }
}
