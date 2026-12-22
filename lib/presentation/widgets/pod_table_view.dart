import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/pod_room_notifier.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/pod_player.dart';
import 'pod_room_dialog.dart';

/// Vibrant Lotus-inspired seat color themes for opponents in the Pod Table.
class _PodSeatPalette {
  const _PodSeatPalette({
    required this.primary,
    required this.secondary,
    required this.badgeLabel,
  });

  final Color primary;
  final Color secondary;
  final String badgeLabel;

  static const List<_PodSeatPalette> seats = [
    _PodSeatPalette(
      primary: Color(0xFFFF2E93), // Lotus Neon Pink
      secondary: Color(0xFF7928CA), // Deep Violet
      badgeLabel: 'SEAT 1',
    ),
    _PodSeatPalette(
      primary: Color(0xFF00E5FF), // Electric Cyan
      secondary: Color(0xFF2563EB), // Cobalt Blue
      badgeLabel: 'SEAT 2',
    ),
    _PodSeatPalette(
      primary: Color(0xFF00F5A0), // Radiant Emerald
      secondary: Color(0xFF059669), // Forest Jade
      badgeLabel: 'SEAT 3',
    ),
    _PodSeatPalette(
      primary: Color(0xFFFFC83B), // Solar Gold
      secondary: Color(0xFFF97316), // Flame Orange
      badgeLabel: 'SEAT 4',
    ),
    _PodSeatPalette(
      primary: Color(0xFFC084FC), // Aether Purple
      secondary: Color(0xFFEC4899), // Magenta
      badgeLabel: 'SEAT 5',
    ),
  ];

  static _PodSeatPalette forIndex(int index) => seats[index % seats.length];
}

/// Commander Table view showing all connected opponents, their centered life total,
/// poison, and per-opponent commander damage counters assigned directly under each player.
class PodTableView extends ConsumerWidget {
  const PodTableView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final podState = ref.watch(podRoomProvider);
    final notifier = ref.read(podRoomProvider.notifier);
    final opponents = podState.remotePlayers;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final primary = theme.colorScheme.primary;
    final secondary = theme.colorScheme.secondary;

    if (opponents.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              primary.withValues(alpha: isDark ? 0.16 : 0.10),
              secondary.withValues(alpha: isDark ? 0.10 : 0.06),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: primary.withValues(alpha: 0.38),
            width: 1.2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.group_outlined,
                  size: 20,
                  color: primary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Track Commander Damage & Opponents',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Tap "+ Add Opponent" to track everyone on this phone, or "Link Wi-Fi Pod" so friends can connect their own phones (with step-by-step instructions).',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                height: 1.32,
                color: onSurface.withValues(alpha: 0.72),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.icon(
                  key: const ValueKey('add-tabletop-opponent-btn'),
                  onPressed: () => notifier.addLocalOpponent(),
                  style: FilledButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: primary.computeLuminance() > 0.45
                        ? Colors.black
                        : Colors.white,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                  label: const Text(
                    '+ Add Opponent',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => PodRoomDialog.show(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: secondary,
                    side: BorderSide(color: secondary.withValues(alpha: 0.65)),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: const Icon(Icons.wifi_tethering_rounded, size: 16),
                  label: const Text(
                    'Link Wi-Fi Pod',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.groups_rounded,
                      size: 15,
                      color: primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'OPPONENTS IN POD (${opponents.length})',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                          color: onSurface.withValues(alpha: 0.78),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Material(
                    color: AppTheme.accentGold.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      onTap: () => notifier.addLocalOpponent(),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3.5,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.add_circle_outline_rounded,
                              size: 14,
                              color: AppTheme.accentGold,
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              '+ Opponent',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.accentGold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (podState.isConnected) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.buffEmerald.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppTheme.buffEmerald.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        'Room: ${podState.roomCode ?? "ACTIVE"}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.buffEmerald,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        for (var i = 0; i < opponents.length; i++) ...[
          _OpponentCard(
            key: ValueKey('opp-card-${opponents[i].id}'),
            opponent: opponents[i],
            seatPalette: _PodSeatPalette.forIndex(i),
            localPlayer: podState.localPlayer,
            onAdjustCommanderDamage: (delta) {
              notifier.recordCommanderDamageFrom(opponents[i].id, delta);
            },
            onAdjustOpponentLife: (delta) {
              notifier.adjustOpponentLife(opponents[i].id, delta);
            },
            onAdjustOpponentPoison: (delta) {
              notifier.adjustOpponentPoison(opponents[i].id, delta);
            },
            onRemove: () => notifier.removeOpponent(opponents[i].id),
            onEditInfo: (name, cmdr) {
              notifier.updateOpponentInfo(
                opponentId: opponents[i].id,
                name: name,
                commanderName: cmdr,
              );
            },
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _OpponentCard extends StatelessWidget {
  const _OpponentCard({
    super.key,
    required this.opponent,
    required this.seatPalette,
    required this.localPlayer,
    required this.onAdjustCommanderDamage,
    required this.onAdjustOpponentLife,
    required this.onAdjustOpponentPoison,
    required this.onRemove,
    required this.onEditInfo,
  });

  final PodPlayer opponent;
  final _PodSeatPalette seatPalette;
  final PodPlayer? localPlayer;
  final void Function(int delta) onAdjustCommanderDamage;
  final void Function(int delta) onAdjustOpponentLife;
  final void Function(int delta) onAdjustOpponentPoison;
  final VoidCallback onRemove;
  final void Function(String name, String commanderName) onEditInfo;

  void _showEditDialog(BuildContext context) {
    final nameCtrl = TextEditingController(text: opponent.name);
    final cmdrCtrl = TextEditingController(text: opponent.commanderName);

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Opponent Info'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Player Name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: cmdrCtrl,
              decoration: const InputDecoration(labelText: 'Commander Name'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              onEditInfo(nameCtrl.text, cmdrCtrl.text);
              Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final isDark = theme.brightness == Brightness.dark;

    final cmdrDmgToMe =
        localPlayer?.commanderDamageReceivedFrom[opponent.id] ?? 0;
    final isLethalCmdrDmg = cmdrDmgToMe >= 21;
    final isOpponentDefeated = opponent.isDefeated;
    final accent = seatPalette.primary;
    final secondaryAccent = seatPalette.secondary;

    Color oppLifeColor = isDark ? Colors.white : const Color(0xFF0F172A);
    if (opponent.life <= 10) {
      oppLifeColor = AppTheme.dangerCrimson;
    } else if (opponent.life <= 20) {
      oppLifeColor = Colors.amber;
    }

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [
                  accent.withValues(alpha: 0.22),
                  secondaryAccent.withValues(alpha: 0.12),
                  const Color(0xFF141926),
                ]
              : [
                  accent.withValues(alpha: 0.14),
                  secondaryAccent.withValues(alpha: 0.08),
                  Colors.white,
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isLethalCmdrDmg
              ? AppTheme.dangerCrimson
              : (isOpponentDefeated
                  ? AppTheme.dangerCrimson.withValues(alpha: 0.5)
                  : accent.withValues(alpha: isDark ? 0.68 : 0.55)),
          width: isLethalCmdrDmg ? 2.0 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: (isLethalCmdrDmg ? AppTheme.dangerCrimson : accent)
                .withValues(alpha: isDark ? 0.22 : 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Top Row: Vibrant Opponent Identity + Poison Pill + Remove Button
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _showEditDialog(context),
                  borderRadius: BorderRadius.circular(10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [accent, secondaryAccent],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.38),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                        child: Icon(
                          opponent.isHost
                              ? Icons.star_rounded
                              : Icons.person_rounded,
                          size: 16,
                          color: accent.computeLuminance() > 0.5
                              ? Colors.black
                              : Colors.white,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    opponent.name,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      color: onSurface,
                                      decoration: isOpponentDefeated
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.edit_outlined,
                                  size: 12.5,
                                  color: accent,
                                ),
                              ],
                            ),
                            Text(
                              opponent.commanderName,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Opponent Poison Pill
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: opponent.poison > 0
                      ? Colors.amber.withValues(alpha: 0.20)
                      : onSurface.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: opponent.poison > 0
                        ? Colors.amber
                        : onSurface.withValues(alpha: 0.18),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 13.5,
                      color: opponent.poison > 0
                          ? Colors.amber
                          : onSurface.withValues(alpha: 0.5),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '${opponent.poison}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: opponent.poison > 0
                            ? Colors.amber
                            : onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(width: 4),
                    _MiniStepper(
                      icon: Icons.remove_rounded,
                      onTap: () => onAdjustOpponentPoison(-1),
                    ),
                    const SizedBox(width: 2),
                    _MiniStepper(
                      icon: Icons.add_rounded,
                      onTap: () => onAdjustOpponentPoison(1),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 17),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                tooltip: 'Remove Opponent',
                onPressed: onRemove,
              ),
            ],
          ),

          const SizedBox(height: 10),

          // 2. Center Showcase: Opponent's Life Total Centered with -1/+1 Controls!
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: isDark ? 0.24 : 0.15),
                  secondaryAccent.withValues(alpha: isDark ? 0.14 : 0.08),
                ],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: accent.withValues(alpha: 0.55),
                width: 1.3,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _OpponentLifeStepperButton(
                    key: ValueKey('opp-life-minus-${opponent.id}'),
                    icon: Icons.remove_rounded,
                    subLabel: 'hold -5',
                    accent: accent,
                    onTap: () => onAdjustOpponentLife(-1),
                    onLongPress: () => onAdjustOpponentLife(-5),
                  ),
                  const SizedBox(width: 16),
                  Container(
                    constraints: const BoxConstraints(minWidth: 96),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.45)
                          : Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.65),
                        width: 1.4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.22),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.favorite_rounded,
                              size: 11,
                              color: accent,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'LIFE',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.3,
                                color: accent,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${opponent.life} HP',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: oppLifeColor,
                            height: 1.08,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  _OpponentLifeStepperButton(
                    key: ValueKey('opp-life-plus-${opponent.id}'),
                    icon: Icons.add_rounded,
                    subLabel: 'hold +5',
                    accent: accent,
                    onTap: () => onAdjustOpponentLife(1),
                    onLongPress: () => onAdjustOpponentLife(5),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 9),

          // 3. Bottom Section: Commander Damage Assigned Directly Under That Player!
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isLethalCmdrDmg
                    ? [
                        AppTheme.dangerCrimson.withValues(alpha: 0.28),
                        AppTheme.dangerCrimson.withValues(alpha: 0.14),
                      ]
                    : [
                        AppTheme.accentGold.withValues(
                          alpha: isDark ? 0.14 : 0.10,
                        ),
                        onSurface.withValues(alpha: 0.05),
                      ],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isLethalCmdrDmg
                    ? AppTheme.dangerCrimson.withValues(alpha: 0.85)
                    : AppTheme.accentGold.withValues(alpha: 0.40),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.gavel_rounded,
                            size: 15,
                            color: isLethalCmdrDmg
                                ? AppTheme.dangerCrimson
                                : AppTheme.accentGold,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Commander Damage to You:',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: isLethalCmdrDmg
                                    ? AppTheme.dangerCrimson
                                    : onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isLethalCmdrDmg
                          ? '21 LETHAL'
                          : '$cmdrDmgToMe / 21 fatal',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: isLethalCmdrDmg
                            ? AppTheme.dangerCrimson
                            : AppTheme.accentGold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _PodLifeButton(
                      label: '-1',
                      subLabel: 'hold -5',
                      accentColor: AppTheme.accentGold,
                      onTap: () => onAdjustCommanderDamage(-1),
                      onLongPress: () => onAdjustCommanderDamage(-5),
                    ),
                    const SizedBox(width: 14),
                    Container(
                      constraints: const BoxConstraints(minWidth: 72),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.black.withValues(alpha: 0.40)
                            : Colors.white.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isLethalCmdrDmg
                              ? AppTheme.dangerCrimson
                              : AppTheme.accentGold.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Text(
                        '$cmdrDmgToMe',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: isLethalCmdrDmg
                              ? AppTheme.dangerCrimson
                              : onSurface,
                          height: 1.05,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    _PodLifeButton(
                      label: '+1',
                      subLabel: 'hold +5',
                      accentColor: AppTheme.accentGold,
                      onTap: () => onAdjustCommanderDamage(1),
                      onLongPress: () => onAdjustCommanderDamage(5),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OpponentLifeStepperButton extends StatelessWidget {
  const _OpponentLifeStepperButton({
    super.key,
    required this.icon,
    required this.subLabel,
    required this.accent,
    required this.onTap,
    required this.onLongPress,
  });

  final IconData icon;
  final String subLabel;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        onLongPress: () {
          HapticFeedback.heavyImpact();
          onLongPress();
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 64,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: accent.withValues(alpha: 0.55),
              width: 1.3,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: onSurface),
              Text(
                subLabel,
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  color: onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PodLifeButton extends StatelessWidget {
  const _PodLifeButton({
    required this.label,
    required this.subLabel,
    required this.onTap,
    required this.onLongPress,
    this.accentColor,
  });

  final String label;
  final String subLabel;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final tint = accentColor ?? onSurface;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        onLongPress: () {
          HapticFeedback.heavyImpact();
          onLongPress();
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 64,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: tint.withValues(alpha: 0.45),
              width: 1.2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w900,
                  color: onSurface,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                subLabel,
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  color: onSurface.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniStepper extends StatelessWidget {
  const _MiniStepper({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: onSurface.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(icon, size: 12, color: onSurface.withValues(alpha: 0.85)),
        ),
      ),
    );
  }
}
