import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/app_settings_notifier.dart';
import '../application/board_notifier.dart';
import '../application/commander_hud_notifier.dart';
import '../application/pod_room_notifier.dart';
import '../application/token_enhancers_notifier.dart';
import '../core/theme/app_theme.dart';
import '../domain/models/player_counter_type.dart';
import '../domain/models/pod_player.dart';
import 'board_screen.dart' show formatCompactBoardCount;
import 'widgets/dice_roller_sheet.dart';
import 'widgets/pod_room_dialog.dart';

/// Tabletop seating orientation presets for the Lotus life total grid.
enum TabletopSeatingMode {
  upright(
    label: 'All Upright',
    subtitle: 'Everyone faces you (holding device)',
  ),
  acrossTable(
    label: 'Across Table',
    subtitle: 'Top row rotated 180°, bottom upright',
  ),
  facingSides(
    label: 'Facing Sides',
    subtitle: 'Left & right columns face outward (Lotus)',
  ),
  aroundTable(
    label: 'Around Table',
    subtitle: '4-way: Top 180°, Left/Right 90°, Bottom 0°',
  );

  const TabletopSeatingMode({
    required this.label,
    required this.subtitle,
  });

  final String label;
  final String subtitle;
}

class _TabletopSeatingNotifier extends Notifier<TabletopSeatingMode> {
  @override
  TabletopSeatingMode build() => TabletopSeatingMode.upright;

  void setMode(TabletopSeatingMode mode) => state = mode;
}

final tabletopSeatingModeProvider =
    NotifierProvider<_TabletopSeatingNotifier, TabletopSeatingMode>(
  _TabletopSeatingNotifier.new,
);

class _OrientedSeat {
  const _OrientedSeat({
    required this.tile,
    this.quarterTurns = 0,
  });

  final Widget tile;
  final int quarterTurns;
}

/// Vibrant Lotus-inspired seat color themes for full-bleed player life tiles.
class _LotusSeatTheme {
  const _LotusSeatTheme({
    required this.bgTop,
    required this.bgBottom,
    required this.accent,
  });

  final Color bgTop;
  final Color bgBottom;
  final Color accent;

  static const _LotusSeatTheme localSeat = _LotusSeatTheme(
    bgTop: Color(0xFF1F1D4A),
    bgBottom: Color(0xFF0E1424),
    accent: AppTheme.accentGold,
  );

  static const List<_LotusSeatTheme> opponentSeats = [
    _LotusSeatTheme(
      bgTop: Color(0xFF4A0E32),
      bgBottom: Color(0xFF1A091F),
      accent: Color(0xFFFF2E93), // Lotus Neon Pink
    ),
    _LotusSeatTheme(
      bgTop: Color(0xFF082F49),
      bgBottom: Color(0xFF0B1528),
      accent: Color(0xFF00E5FF), // Electric Cyan
    ),
    _LotusSeatTheme(
      bgTop: Color(0xFF064E3B),
      bgBottom: Color(0xFF091E19),
      accent: Color(0xFF00F5A0), // Radiant Emerald
    ),
    _LotusSeatTheme(
      bgTop: Color(0xFF4A2504),
      bgBottom: Color(0xFF1E1108),
      accent: Color(0xFFFFC83B), // Solar Gold
    ),
    _LotusSeatTheme(
      bgTop: Color(0xFF3B0764),
      bgBottom: Color(0xFF160924),
      accent: Color(0xFFC084FC), // Aether Violet
    ),
  ];

  static _LotusSeatTheme forOpponentIndex(int index) =>
      opponentSeats[index % opponentSeats.length];
}

/// Dedicated full-screen Lotus-style Commander HUD & Pod Life Tracker page.
///
/// Slides in from the right when swiping left on the Token battlefield (or
/// tapping the compact Commander summary bar), and slides back to the Token
/// battlefield when swiping right anywhere on the page.
class CommanderHudPage extends ConsumerStatefulWidget {
  const CommanderHudPage({super.key});

  /// Pushes [CommanderHudPage] with a horizontal slide transition from the
  /// right edge so it feels like a neighboring page next to the Token board.
  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 280),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, _, _) => const CommanderHudPage(),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1, 0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          );
        },
      ),
    );
  }

  @override
  ConsumerState<CommanderHudPage> createState() => _CommanderHudPageState();
}

class _CommanderHudPageState extends ConsumerState<CommanderHudPage> {
  static const String _localDeltaKey = '__local__';

  Offset? _pointerStart;
  Duration? _pointerStartTime;
  bool _popped = false;

  final Map<String, int> _deltas = {};
  final Map<String, Timer> _deltaTimers = {};

  @override
  void dispose() {
    for (final timer in _deltaTimers.values) {
      timer.cancel();
    }
    _deltaTimers.clear();
    super.dispose();
  }

  void _recordDelta(String key, int delta) {
    setState(() => _deltas[key] = (_deltas[key] ?? 0) + delta);
    _deltaTimers[key]?.cancel();
    _deltaTimers[key] = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      setState(() => _deltas.remove(key));
      _deltaTimers.remove(key);
    });
  }

  void _adjustLocalLife(int delta) {
    ref.read(commanderHudProvider.notifier).adjustLife(delta);
    _recordDelta(_localDeltaKey, delta);
  }

  void _adjustOpponentLife(String opponentId, int delta) {
    ref.read(podRoomProvider.notifier).adjustOpponentLife(opponentId, delta);
    _recordDelta(opponentId, delta);
  }

  void _handlePointerDown(PointerDownEvent event) {
    _pointerStart = event.position;
    _pointerStartTime = event.timeStamp;
  }

  void _handlePointerUp(PointerUpEvent event) {
    final start = _pointerStart;
    final startTime = _pointerStartTime;
    _pointerStart = null;
    _pointerStartTime = null;
    if (_popped || start == null || startTime == null) return;

    final dx = event.position.dx - start.dx;
    final dy = event.position.dy - start.dy;
    final dtSeconds =
        ((event.timeStamp - startTime).inMicroseconds / 1e6).clamp(0.016, 10.0);
    final vx = dx / dtSeconds;

    if (dx.abs() > dy.abs() * 1.2 && (dx > 65 || vx > 360)) {
      _popped = true;
      Navigator.of(context).maybePop();
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    _pointerStart = null;
    _pointerStartTime = null;
  }

  Future<void> _showCustomLifeDialog(BuildContext context, int currentLife) async {
    final controller = TextEditingController(text: '$currentLife');
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set Life Total'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Life (e.g. 40)'),
          onSubmitted: (val) {
            final parsed = int.tryParse(val.trim());
            Navigator.of(ctx).pop(parsed);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(controller.text.trim());
              Navigator.of(ctx).pop(parsed);
            },
            child: const Text('Set'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (result != null && mounted) {
      ref.read(commanderHudProvider.notifier).setLife(result);
    }
  }

  void _showEditOpponentDialog(BuildContext context, PodPlayer opponent) {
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
              ref.read(podRoomProvider.notifier).updateOpponentInfo(
                    opponentId: opponent.id,
                    name: nameCtrl.text,
                    commanderName: cmdrCtrl.text,
                  );
              Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showCountersSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppTheme.surface
          : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const _PlayerCountersSheet(),
    );
  }

  void _showLotusHubMenu(BuildContext context) {
    final podNotifier = ref.read(podRoomProvider.notifier);
    final hudNotifier = ref.read(commanderHudProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 460),
      backgroundColor: isDark ? AppTheme.surface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Theme.of(ctx)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Text(
              'Tabletop Controls',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                _HubActionTile(
                  icon: Icons.person_add_alt_1_rounded,
                  label: 'Add Player',
                  color: AppTheme.accentGold,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    podNotifier.addLocalOpponent();
                  },
                ),
                _HubActionTile(
                  icon: Icons.screen_rotation_alt_rounded,
                  label: 'Seating',
                  color: AppTheme.lotusCyan,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showSeatingLayoutSheet(context);
                  },
                ),
                _HubActionTile(
                  icon: Icons.shield_outlined,
                  label: 'Counters',
                  color: AppTheme.lotusCyan,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showCountersSheet(context);
                  },
                ),
                _HubActionTile(
                  icon: Icons.casino_outlined,
                  label: 'Dice / Coin',
                  color: AppTheme.lotusPink,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    DiceRollerSheet.show(context);
                  },
                ),
                _HubActionTile(
                  icon: Icons.wifi_tethering_rounded,
                  label: 'Wi-Fi Pod',
                  color: AppTheme.buffEmerald,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    PodRoomDialog.show(context);
                  },
                ),
                _HubActionTile(
                  icon: Icons.restart_alt_rounded,
                  label: 'Reset Game',
                  color: AppTheme.dangerCrimson,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    final startLife =
                        ref.read(appSettingsProvider).defaultStartingLife;
                    hudNotifier.resetGame();
                    podNotifier.resetLocalOpponents(startingLife: startLife);
                    setState(() => _deltas.clear());
                  },
                ),
                _HubActionTile(
                  icon: Icons.grid_view_rounded,
                  label: 'Tokens',
                  color: Theme.of(ctx).colorScheme.primary,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).maybePop();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showSeatingLayoutSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 520),
      backgroundColor: isDark ? AppTheme.surface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final currentMode = ref.watch(tabletopSeatingModeProvider);
          final onSurface = Theme.of(context).colorScheme.onSurface;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: onSurface.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const Text(
                  'Tabletop Seating Orientation',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  'Rotate player tiles so everyone around the table can read and tap their own life total.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: onSurface.withValues(alpha: 0.65),
                  ),
                ),
                const SizedBox(height: 14),
                for (final mode in TabletopSeatingMode.values) ...[
                  Material(
                    color: currentMode == mode
                        ? AppTheme.accentGold.withValues(alpha: 0.14)
                        : onSurface.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      key: ValueKey('seating-mode-${mode.name}'),
                      onTap: () {
                        ref
                            .read(tabletopSeatingModeProvider.notifier)
                            .setMode(mode);
                        Navigator.of(ctx).pop();
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: currentMode == mode
                                ? AppTheme.accentGold
                                : onSurface.withValues(alpha: 0.12),
                            width: currentMode == mode ? 1.6 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            _SeatingPreviewDiagram(
                              mode: mode,
                              isSelected: currentMode == mode,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    mode.label,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                      color: currentMode == mode
                                          ? AppTheme.accentGold
                                          : onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    mode.subtitle,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: onSurface.withValues(alpha: 0.68),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (currentMode == mode)
                              const Icon(
                                Icons.check_circle_rounded,
                                color: AppTheme.accentGold,
                                size: 20,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  List<List<_OrientedSeat>> _buildLotusRows(
    List<Widget> tiles, {
    required double maxWidth,
    required TabletopSeatingMode mode,
  }) {
    final count = tiles.length;
    if (count == 0) return const [];
    if (count == 1) {
      return [
        [_OrientedSeat(tile: tiles[0])],
      ];
    }

    if (mode == TabletopSeatingMode.aroundTable) {
      if (count == 4) {
        return [
          [_OrientedSeat(tile: tiles[0], quarterTurns: 2)],
          [
            _OrientedSeat(tile: tiles[1], quarterTurns: 1),
            _OrientedSeat(tile: tiles[2], quarterTurns: 3),
          ],
          [_OrientedSeat(tile: tiles[3], quarterTurns: 0)],
        ];
      }
      if (count == 3) {
        return [
          [
            _OrientedSeat(tile: tiles[0], quarterTurns: 1),
            _OrientedSeat(tile: tiles[1], quarterTurns: 3),
          ],
          [_OrientedSeat(tile: tiles[2], quarterTurns: 0)],
        ];
      }
      if (count == 2) {
        return [
          [_OrientedSeat(tile: tiles[0], quarterTurns: 2)],
          [_OrientedSeat(tile: tiles[1], quarterTurns: 0)],
        ];
      }
    }

    if (mode == TabletopSeatingMode.facingSides) {
      if (count == 2) {
        return [
          [
            _OrientedSeat(tile: tiles[0], quarterTurns: 1),
            _OrientedSeat(tile: tiles[1], quarterTurns: 3),
          ],
        ];
      }
      if (count == 3) {
        return [
          [
            _OrientedSeat(tile: tiles[0], quarterTurns: 1),
            _OrientedSeat(tile: tiles[1], quarterTurns: 3),
          ],
          [_OrientedSeat(tile: tiles[2], quarterTurns: 0)],
        ];
      }
      if (count == 4) {
        return [
          [
            _OrientedSeat(tile: tiles[0], quarterTurns: 1),
            _OrientedSeat(tile: tiles[1], quarterTurns: 3),
          ],
          [
            _OrientedSeat(tile: tiles[2], quarterTurns: 1),
            _OrientedSeat(tile: tiles[3], quarterTurns: 3),
          ],
        ];
      }
    }

    if (mode == TabletopSeatingMode.acrossTable) {
      if (count == 2) {
        return [
          [_OrientedSeat(tile: tiles[0], quarterTurns: 2)],
          [_OrientedSeat(tile: tiles[1], quarterTurns: 0)],
        ];
      }
      if (count == 3) {
        return [
          [
            _OrientedSeat(tile: tiles[0], quarterTurns: 2),
            _OrientedSeat(tile: tiles[1], quarterTurns: 2),
          ],
          [_OrientedSeat(tile: tiles[2], quarterTurns: 0)],
        ];
      }
      if (count == 4) {
        return [
          [
            _OrientedSeat(tile: tiles[0], quarterTurns: 2),
            _OrientedSeat(tile: tiles[1], quarterTurns: 2),
          ],
          [
            _OrientedSeat(tile: tiles[2], quarterTurns: 0),
            _OrientedSeat(tile: tiles[3], quarterTurns: 0),
          ],
        ];
      }
    }

    // Default upright layout (and 5+ player grids)
    if (count == 2) {
      return maxWidth >= 680
          ? [
              [_OrientedSeat(tile: tiles[0]), _OrientedSeat(tile: tiles[1])],
            ]
          : [
              [_OrientedSeat(tile: tiles[0])],
              [_OrientedSeat(tile: tiles[1])],
            ];
    }
    if (count == 3) {
      return [
        [_OrientedSeat(tile: tiles[0]), _OrientedSeat(tile: tiles[1])],
        [_OrientedSeat(tile: tiles[2])],
      ];
    }
    if (count == 4) {
      return [
        [_OrientedSeat(tile: tiles[0]), _OrientedSeat(tile: tiles[1])],
        [_OrientedSeat(tile: tiles[2]), _OrientedSeat(tile: tiles[3])],
      ];
    }

    final cols = maxWidth >= 720 ? 3 : 2;
    final rows = <List<_OrientedSeat>>[];
    for (var i = 0; i < count; i += cols) {
      final slice = tiles.sublist(i, math.min(i + cols, count));
      final isTopHalf = i == 0;
      rows.add([
        for (var c = 0; c < slice.length; c++)
          _OrientedSeat(
            tile: slice[c],
            quarterTurns: switch (mode) {
              TabletopSeatingMode.upright => 0,
              TabletopSeatingMode.acrossTable ||
              TabletopSeatingMode.aroundTable =>
                isTopHalf ? 2 : 0,
              TabletopSeatingMode.facingSides =>
                c == 0 ? 1 : (c == slice.length - 1 ? 3 : (isTopHalf ? 2 : 0)),
            },
          ),
      ]);
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final hud = ref.watch(commanderHudProvider);
    final hudNotifier = ref.read(commanderHudProvider.notifier);
    final pod = ref.watch(podRoomProvider);
    final podNotifier = ref.read(podRoomProvider.notifier);
    final board = ref.watch(boardNotifierProvider);
    final enhancers = ref.watch(tokenEnhancersProvider);
    final enabledCounters =
        ref.watch(appSettingsProvider).enabledPlayerCounters;
    final orderedEnabledCounters = PlayerCounterType.values
        .where(enabledCounters.contains)
        .toList();

    // Keep multiplayer pod roster synced with local life, poison, and tax updates.
    ref.listen<CommanderHudState>(commanderHudProvider, (previous, next) {
      if (previous?.life != next.life ||
          previous?.poison != next.poison ||
          previous?.commanderTax != next.commanderTax) {
        ref.read(podRoomProvider.notifier).syncFromHud(
              life: next.life,
              poison: next.poison,
              commanderTax: next.commanderTax,
            );
      }
    });

    final totalPower = board.tokenGroups.where((g) => g.isCreature).fold<int>(
      0,
      (sum, g) =>
          sum + enhancers.effectivePtFor(g, board.tokenGroups).power * g.count,
    );

    final opponents = pod.remotePlayers;
    final totalPlayers = 1 + opponents.length;
    final isDenseGrid = totalPlayers >= 4;
    final seatingMode = ref.watch(tabletopSeatingModeProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final primary = theme.colorScheme.primary;
    final backdropColor =
        isDark ? const Color(0xFF090B10) : const Color(0xFFE6EAF2);

    final yourTile = _LotusLifeTile(
      seatTheme: _LotusSeatTheme.localSeat,
      name: 'YOU',
      subtitle: 'Commander',
      life: hud.life,
      delta: _deltas[_localDeltaKey] ?? 0,
      isDense: isDenseGrid,
      isLocal: true,
      minusKey: const ValueKey('commander-page-life-minus'),
      plusKey: const ValueKey('commander-page-life-plus'),
      lifeValueKey: const ValueKey('commander-page-life-value'),
      deltaKey: const ValueKey('commander-page-life-delta'),
      onAdjustLife: _adjustLocalLife,
      onTapHeader: () => _showCustomLifeDialog(context, hud.life),
      topTrailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _MicroDeltaChip(
            key: const ValueKey('commander-page-life-minus-5'),
            label: '-5',
            color: AppTheme.dangerCrimson,
            onTap: () {
              HapticFeedback.heavyImpact();
              _adjustLocalLife(-5);
            },
          ),
          const SizedBox(width: 8),
          _MicroDeltaChip(
            key: const ValueKey('commander-page-life-plus-5'),
            label: '+5',
            color: AppTheme.buffEmerald,
            onTap: () {
              HapticFeedback.heavyImpact();
              _adjustLocalLife(5);
            },
          ),
        ],
      ),
      bottomPills: [
        for (final counter in orderedEnabledCounters)
          _CompactCounterChip(
            icon: counter.icon,
            label: counter.isToggleStatus
                ? counter.shortLabel
                : '${counter.shortLabel} ${hud.formattedValueOf(counter)}',
            color: (counter == PlayerCounterType.poison && hud.isPoisonLethal)
                ? AppTheme.dangerCrimson
                : counter.color,
            isActive: hud.valueOf(counter) > 0,
            onTap: () => hudNotifier.adjustCounter(counter, 1),
            onLongPress: () => hudNotifier.adjustCounter(counter, -1),
          ),
        _CompactCounterChip(
          icon: Icons.tune_rounded,
          label: 'Counters',
          color: Colors.white70,
          isActive: false,
          onTap: () => _showCountersSheet(context),
        ),
      ],
    );

    final opponentTiles = <Widget>[
      for (var i = 0; i < opponents.length; i++)
        Builder(
          builder: (ctx) {
            final opp = opponents[i];
            final cmdrDmg =
                pod.localPlayer?.commanderDamageReceivedFrom[opp.id] ?? 0;
            final isLethalCmdr = cmdrDmg >= 21;
            final showManualCounters = !pod.isConnected && opp.isLocalManual;
            return _LotusLifeTile(
              key: ValueKey('lotus-opp-tile-${opp.id}'),
              seatTheme: _LotusSeatTheme.forOpponentIndex(i),
              name: opp.name,
              subtitle: opp.commanderName,
              life: opp.life,
              delta: _deltas[opp.id] ?? 0,
              isDense: isDenseGrid,
              isLocal: false,
              isDefeated: opp.isDefeated || isLethalCmdr,
              onAdjustLife: (d) => _adjustOpponentLife(opp.id, d),
              onTapHeader: () => _showEditOpponentDialog(context, opp),
              topTrailing: InkWell(
                onTap: () => podNotifier.removeOpponent(opp.id),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.28),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 17,
                    color: Colors.white70,
                  ),
                ),
              ),
              bottomPills: [
                _OpponentStepperPill(
                  icon: Icons.gavel_rounded,
                  label: isLethalCmdr ? '21 LETHAL' : 'Cmdr $cmdrDmg/21',
                  color: isLethalCmdr
                      ? AppTheme.dangerCrimson
                      : AppTheme.accentGold,
                  isActive: cmdrDmg > 0,
                  onDecrement: () =>
                      podNotifier.recordCommanderDamageFrom(opp.id, -1),
                  onIncrement: () =>
                      podNotifier.recordCommanderDamageFrom(opp.id, 1),
                ),
                if (showManualCounters) ...[
                  _CompactCounterChip(
                    key: ValueKey('lotus-opp-poison-${opp.id}'),
                    icon: PlayerCounterType.poison.icon,
                    label: 'Poison ${opp.poison}',
                    color: opp.poison >= 10
                        ? AppTheme.dangerCrimson
                        : PlayerCounterType.poison.color,
                    isActive: opp.poison > 0,
                    onTap: () => podNotifier.adjustOpponentPoison(opp.id, 1),
                    onLongPress: () =>
                        podNotifier.adjustOpponentPoison(opp.id, -1),
                  ),
                  _CompactCounterChip(
                    key: ValueKey('lotus-opp-energy-${opp.id}'),
                    icon: PlayerCounterType.energy.icon,
                    label: 'Energy ${opp.energy}',
                    color: PlayerCounterType.energy.color,
                    isActive: opp.energy > 0,
                    onTap: () => podNotifier.adjustOpponentEnergy(opp.id, 1),
                    onLongPress: () =>
                        podNotifier.adjustOpponentEnergy(opp.id, -1),
                  ),
                  _CompactCounterChip(
                    key: ValueKey('lotus-opp-rad-${opp.id}'),
                    icon: PlayerCounterType.rad.icon,
                    label: 'Rad ${opp.rad}',
                    color: PlayerCounterType.rad.color,
                    isActive: opp.rad > 0,
                    onTap: () => podNotifier.adjustOpponentRad(opp.id, 1),
                    onLongPress: () =>
                        podNotifier.adjustOpponentRad(opp.id, -1),
                  ),
                ] else
                  _OpponentStepperPill(
                    icon: Icons.warning_amber_rounded,
                    label: '${opp.poison}',
                    color: Colors.amber,
                    isActive: opp.poison > 0,
                    onDecrement: () =>
                        podNotifier.adjustOpponentPoison(opp.id, -1),
                    onIncrement: () =>
                        podNotifier.adjustOpponentPoison(opp.id, 1),
                  ),
              ],
            );
          },
        ),
    ];

    // Place opponents across top/sides and You in the bottom/primary seat.
    final allTiles = <Widget>[...opponentTiles, yourTile];

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      onPointerUp: _handlePointerUp,
      onPointerCancel: _handlePointerCancel,
      child: Scaffold(
        backgroundColor: backdropColor,
        body: SafeArea(
          child: Column(
            children: [
              // 1. Full-Bleed Lotus Player Grid + Floating Center Hub
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final rows = _buildLotusRows(
                        allTiles,
                        maxWidth: constraints.maxWidth,
                        mode: seatingMode,
                      );
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          Column(
                            children: [
                              for (var r = 0; r < rows.length; r++) ...[
                                if (r > 0) const SizedBox(height: 6),
                                Expanded(
                                  child: Row(
                                    children: [
                                      for (var c = 0;
                                          c < rows[r].length;
                                          c++) ...[
                                        if (c > 0) const SizedBox(width: 6),
                                        Expanded(
                                          child: RotatedBox(
                                            quarterTurns:
                                                rows[r][c].quarterTurns,
                                            child: rows[r][c].tile,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (totalPlayers >= 2)
                            _LotusCenterHubButton(
                              key: const ValueKey('lotus-center-hub-btn'),
                              compact:
                                  seatingMode == TabletopSeatingMode.aroundTable,
                              onTap: () => _showLotusHubMenu(context),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),

              // 2. Slim Bottom Token Return & Quick-Table Dock
              Container(
                key: const ValueKey('commander-hud-return-tokens-bar'),
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF12151C) : Colors.white,
                  border: Border(
                    top: BorderSide(
                      color: onSurface.withValues(alpha: 0.10),
                    ),
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final rightButtons = Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FilledButton.tonalIcon(
                          key: const ValueKey('lotus-add-player-btn'),
                          onPressed: podNotifier.addLocalOpponent,
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: const Size(0, 36),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            backgroundColor:
                                AppTheme.accentGold.withValues(alpha: 0.16),
                            foregroundColor: AppTheme.accentGold,
                          ),
                          icon: const Icon(
                            Icons.person_add_alt_1_rounded,
                            size: 14,
                          ),
                          label: const Text(
                            '+ Player',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          key: const ValueKey('lotus-layout-picker-btn'),
                          tooltip: 'Tabletop Seating Layout',
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.all(6),
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          icon: Icon(
                            Icons.screen_rotation_alt_rounded,
                            size: 18,
                            color: seatingMode != TabletopSeatingMode.upright
                                ? AppTheme.accentGold
                                : onSurface.withValues(alpha: 0.78),
                          ),
                          onPressed: () => _showSeatingLayoutSheet(context),
                        ),
                        IconButton(
                          key: const ValueKey('commander-page-pod-button'),
                          tooltip: 'Wi-Fi Pod Table',
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.all(6),
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          icon: Icon(
                            pod.isConnected
                                ? Icons.wifi_tethering_rounded
                                : Icons.hub_outlined,
                            size: 18,
                            color: pod.isConnected
                                ? AppTheme.buffEmerald
                                : onSurface.withValues(alpha: 0.78),
                          ),
                          onPressed: () => PodRoomDialog.show(context),
                        ),
                        IconButton(
                          key: const ValueKey('commander-hud-page-reset-button'),
                          tooltip: 'Reset Life & Counters',
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.all(6),
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          icon: Icon(
                            Icons.restart_alt_rounded,
                            size: 18,
                            color: onSurface.withValues(alpha: 0.78),
                          ),
                          onPressed: () {
                            final startLife =
                                ref.read(appSettingsProvider).defaultStartingLife;
                            hudNotifier.resetGame();
                            podNotifier.resetLocalOpponents(
                              startingLife: startLife,
                            );
                            setState(() => _deltas.clear());
                          },
                        ),
                      ],
                    );

                    return Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            key: const ValueKey('commander-hud-back-button'),
                            onTap: () => Navigator.of(context).maybePop(),
                            borderRadius: BorderRadius.circular(10),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 6,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.chevron_left_rounded,
                                      size: 20,
                                      color: primary,
                                    ),
                                    Text(
                                      'Tokens',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                        color: primary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${formatCompactBoardCount(board.totalTokenCount)} · ${formatCompactBoardCount(totalPower)} PWR',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: onSurface.withValues(alpha: 0.65),
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (constraints.maxWidth < 360)
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth * 0.56,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: rightButtons,
                            ),
                          )
                        else
                          rightButtons,
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LotusLifeTile extends StatelessWidget {
  const _LotusLifeTile({
    super.key,
    required this.seatTheme,
    required this.name,
    required this.subtitle,
    required this.life,
    required this.delta,
    required this.isDense,
    required this.isLocal,
    required this.onAdjustLife,
    required this.bottomPills,
    this.isDefeated = false,
    this.minusKey,
    this.plusKey,
    this.lifeValueKey,
    this.deltaKey,
    this.onTapHeader,
    this.topTrailing,
  });

  final _LotusSeatTheme seatTheme;
  final String name;
  final String subtitle;
  final int life;
  final int delta;
  final bool isDense;
  final bool isLocal;
  final bool isDefeated;
  final ValueChanged<int> onAdjustLife;
  final List<Widget> bottomPills;
  final Key? minusKey;
  final Key? plusKey;
  final Key? lifeValueKey;
  final Key? deltaKey;
  final VoidCallback? onTapHeader;
  final Widget? topTrailing;

  @override
  Widget build(BuildContext context) {
    Color lifeColor = Colors.white;
    if (life <= 10) {
      lifeColor = const Color(0xFFFF5A6E);
    } else if (life <= 20) {
      lifeColor = const Color(0xFFFFD166);
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [seatTheme.bgTop, seatTheme.bgBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDefeated
              ? AppTheme.dangerCrimson
              : seatTheme.accent.withValues(alpha: 0.55),
          width: isDefeated ? 2.0 : 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: seatTheme.accent.withValues(alpha: 0.14),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, tileConstraints) {
          final isShort = tileConstraints.maxHeight < 195;
          return Stack(
            children: [
          // 1. Full-tile split tap zones: Left = -1 (hold -5), Right = +1 (hold +5)
          Positioned.fill(
            child: Row(
              children: [
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: minusKey,
                      splashColor:
                          AppTheme.dangerCrimson.withValues(alpha: 0.25),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onAdjustLife(-1);
                      },
                      onLongPress: () {
                        HapticFeedback.heavyImpact();
                        onAdjustLife(-5);
                      },
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.only(left: isDense ? 10 : 18),
                          child: Icon(
                            Icons.remove_rounded,
                            size: isDense ? 24 : 34,
                            color: Colors.white.withValues(alpha: 0.26),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: plusKey,
                      splashColor:
                          AppTheme.buffEmerald.withValues(alpha: 0.25),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onAdjustLife(1);
                      },
                      onLongPress: () {
                        HapticFeedback.heavyImpact();
                        onAdjustLife(5);
                      },
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: EdgeInsets.only(right: isDense ? 10 : 18),
                          child: Icon(
                            Icons.add_rounded,
                            size: isDense ? 24 : 34,
                            color: Colors.white.withValues(alpha: 0.26),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 2. Massive Centered Life Total + Floating Delta Badge (non-blocking so full left/right halves always register -1/+1)
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    isShort ? 28 : (isDense ? 34 : 52),
                    isShort ? 28 : (isDense ? 40 : 48),
                    isShort ? 28 : (isDense ? 34 : 52),
                    isShort ? 48 : (isDense ? 86 : 96),
                  ),
                  child: Column(
                    key: lifeValueKey,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (delta != 0)
                        Container(
                          key: deltaKey,
                          margin: const EdgeInsets.only(bottom: 2),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: (delta > 0
                                    ? AppTheme.buffEmerald
                                    : AppTheme.dangerCrimson)
                                .withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: (delta > 0
                                      ? AppTheme.buffEmerald
                                      : AppTheme.dangerCrimson)
                                  .withValues(alpha: 0.7),
                            ),
                          ),
                          child: Text(
                            delta > 0 ? '+$delta' : '$delta',
                            style: TextStyle(
                              fontSize: isDense ? 11 : 13,
                              fontWeight: FontWeight.w900,
                              color: delta > 0
                                  ? AppTheme.buffEmerald
                                  : const Color(0xFFFF6B7A),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$life',
                            style: TextStyle(
                              fontSize: isDense ? 66 : 92,
                              fontWeight: FontWeight.w900,
                              color: lifeColor,
                              height: 0.98,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              shadows: [
                                Shadow(
                                  color: Colors.black.withValues(alpha: 0.55),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 3. Top Header Strip (Player Identity + Quick Actions)
          Positioned(
            top: 10,
            left: 12,
            right: 12,
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: onTapHeader,
                    behavior: HitTestBehavior.opaque,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: seatTheme.accent,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: seatTheme.accent.withValues(alpha: 0.7),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            isLocal ? name : '$name · $subtitle',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: isDense ? 14 : 16,
                              fontWeight: FontWeight.w900,
                              letterSpacing: isLocal ? 1.1 : 0.2,
                              color: Colors.white.withValues(alpha: 0.94),
                              decoration: isDefeated
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (topTrailing != null) ...[
                  const SizedBox(width: 6),
                  topTrailing!,
                ],
              ],
            ),
          ),

          // 4. Bottom Edge Strip (Counters / Commander Damage Pills)
          Positioned(
            bottom: isShort ? 6 : 10,
            left: 10,
            right: 10,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: isShort ? 52 : (isDense ? 86 : 104),
              ),
              child: SingleChildScrollView(
                child: Align(
                  alignment: Alignment.center,
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: bottomPills,
                  ),
                ),
              ),
            ),
          ),
        ],
          );
        },
      ),
    );
  }
}

class _SeatingPreviewDiagram extends StatelessWidget {
  const _SeatingPreviewDiagram({
    required this.mode,
    required this.isSelected,
  });

  final TabletopSeatingMode mode;
  final bool isSelected;

  Widget _cell(String arrow, {bool isPrimary = false}) {
    final border = isSelected
        ? AppTheme.accentGold.withValues(alpha: isPrimary ? 0.95 : 0.6)
        : Colors.white30;
    return Expanded(
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isPrimary
              ? AppTheme.accentGold.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: border, width: 1),
        ),
        child: Text(
          arrow,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w900,
            color: isSelected ? AppTheme.accentGold : Colors.white70,
            height: 1.0,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 54,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1118),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isSelected ? AppTheme.accentGold : Colors.white24,
        ),
      ),
      child: switch (mode) {
        TabletopSeatingMode.upright => Column(
            children: [
              Expanded(
                child: Row(
                  children: [_cell('↑'), const SizedBox(width: 2), _cell('↑')],
                ),
              ),
              const SizedBox(height: 2),
              Expanded(
                child: Row(
                  children: [
                    _cell('↑'),
                    const SizedBox(width: 2),
                    _cell('↑', isPrimary: true),
                  ],
                ),
              ),
            ],
          ),
        TabletopSeatingMode.acrossTable => Column(
            children: [
              Expanded(
                child: Row(
                  children: [_cell('↓'), const SizedBox(width: 2), _cell('↓')],
                ),
              ),
              const SizedBox(height: 2),
              Expanded(
                child: Row(
                  children: [
                    _cell('↑'),
                    const SizedBox(width: 2),
                    _cell('↑', isPrimary: true),
                  ],
                ),
              ),
            ],
          ),
        TabletopSeatingMode.facingSides => Column(
            children: [
              Expanded(
                child: Row(
                  children: [_cell('←'), const SizedBox(width: 2), _cell('→')],
                ),
              ),
              const SizedBox(height: 2),
              Expanded(
                child: Row(
                  children: [
                    _cell('←'),
                    const SizedBox(width: 2),
                    _cell('→', isPrimary: true),
                  ],
                ),
              ),
            ],
          ),
        TabletopSeatingMode.aroundTable => Column(
            children: [
              _cell('↓'),
              const SizedBox(height: 2),
              Expanded(
                child: Row(
                  children: [_cell('←'), const SizedBox(width: 2), _cell('→')],
                ),
              ),
              const SizedBox(height: 2),
              _cell('↑', isPrimary: true),
            ],
          ),
      },
    );
  }
}

class _LotusCenterHubButton extends StatelessWidget {
  const _LotusCenterHubButton({
    super.key,
    required this.onTap,
    this.compact = false,
  });

  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final dim = compact ? 44.0 : 56.0;
    return Material(
      color: const Color(0xFF141822),
      shape: const CircleBorder(),
      elevation: 10,
      shadowColor: AppTheme.accentGold.withValues(alpha: 0.45),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: dim,
          height: dim,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFF252A3A), Color(0xFF11141C)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: AppTheme.accentGold.withValues(alpha: 0.85),
              width: 2,
            ),
          ),
          child: Icon(
            Icons.local_florist_rounded,
            size: compact ? 20 : 26,
            color: AppTheme.accentGold,
          ),
        ),
      ),
    );
  }
}

class _MicroDeltaChip extends StatelessWidget {
  const _MicroDeltaChip({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.34),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: color.withValues(alpha: 0.65),
              width: 1.3,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactCounterChip extends StatelessWidget {
  const _CompactCounterChip({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.isActive,
    required this.onTap,
    this.onLongPress,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive
          ? color.withValues(alpha: 0.24)
          : Colors.black.withValues(alpha: 0.30),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        onLongPress: onLongPress != null
            ? () {
                HapticFeedback.lightImpact();
                onLongPress!();
              }
            : null,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isActive
                  ? color.withValues(alpha: 0.85)
                  : Colors.white.withValues(alpha: 0.22),
              width: 1.3,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: isActive ? color : Colors.white70),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: isActive ? Colors.white : Colors.white.withValues(alpha: 0.85),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OpponentStepperPill extends StatelessWidget {
  const _OpponentStepperPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.isActive,
    required this.onDecrement,
    required this.onIncrement,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool isActive;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isActive
            ? color.withValues(alpha: 0.24)
            : Colors.black.withValues(alpha: 0.36),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isActive
              ? color.withValues(alpha: 0.85)
              : Colors.white.withValues(alpha: 0.22),
          width: 1.3,
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: Colors.white.withValues(alpha: 0.12),
              shape: const CircleBorder(),
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onDecrement();
                },
                customBorder: const CircleBorder(),
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.remove_rounded, size: 18, color: Colors.white),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(icon, size: 16, color: isActive ? color : Colors.white70),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: isActive ? Colors.white : Colors.white.withValues(alpha: 0.88),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 6),
            Material(
              color: Colors.white.withValues(alpha: 0.12),
              shape: const CircleBorder(),
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onIncrement();
                },
                customBorder: const CircleBorder(),
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.add_rounded, size: 18, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HubActionTile extends StatelessWidget {
  const _HubActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Material(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 112,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayerCountersSheet extends ConsumerWidget {
  const _PlayerCountersSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hud = ref.watch(commanderHudProvider);
    final notifier = ref.read(commanderHudProvider.notifier);
    final enabledCounters =
        ref.watch(appSettingsProvider).enabledPlayerCounters;
    final ordered = PlayerCounterType.values
        .where(enabledCounters.contains)
        .toList();
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: onSurface.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const Text(
            'Your Player Counters',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final counter in ordered)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: onSurface.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: hud.valueOf(counter) > 0
                          ? counter.color.withValues(alpha: 0.6)
                          : onSurface.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(counter.icon, color: counter.color, size: 17),
                      const SizedBox(width: 6),
                      Text(
                        counter.label,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (counter.isToggleStatus)
                        FilledButton.tonal(
                          onPressed: () => notifier.adjustCounter(counter, 1),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          child: Text(
                            hud.valueOf(counter) > 0 ? 'ACTIVE' : 'OFF',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        )
                      else ...[
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          icon: const Icon(Icons.remove_rounded, size: 20),
                          onPressed: () => notifier.adjustCounter(counter, -1),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            hud.formattedValueOf(counter),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          icon: const Icon(Icons.add_rounded, size: 20),
                          onPressed: () => notifier.adjustCounter(counter, 1),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
