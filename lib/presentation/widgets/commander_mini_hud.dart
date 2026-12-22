import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/app_settings_notifier.dart';
import '../../application/commander_hud_notifier.dart';
import '../../application/pod_room_notifier.dart';
import '../../core/features/app_features.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/player_counter_type.dart';
import '../../domain/models/pod_player.dart';
import 'pod_room_dialog.dart';

/// Compact single-row health summary bar shown above the token battlefield.
///
/// Displays local player life, active player counters, and connected/local
/// opponent life pills. Tapping anywhere on the bar calls [onOpenFullHud] to
/// open the full-screen Commander HUD page.
class CommanderMiniHud extends ConsumerWidget {
  const CommanderMiniHud({
    super.key,
    this.onOpenFullHud,
  });

  /// Callback invoked when the user taps the summary bar to open the
  /// dedicated full-screen Commander HUD page.
  final VoidCallback? onOpenFullHud;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!AppFeatures.enableMiniHud) return const SizedBox.shrink();

    final hud = ref.watch(commanderHudProvider);
    final pod = ref.watch(podRoomProvider);
    final enabledCounters =
        ref.watch(appSettingsProvider).enabledPlayerCounters;
    final orderedEnabledCounters = PlayerCounterType.values
        .where(enabledCounters.contains)
        .toList();

    // Keep multiplayer pod roster synced with local life, poison, and tax updates:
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

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1B1E22) : const Color(0xFFF1F4F9),
        border: Border(
          bottom: BorderSide(
            color: onSurface.withValues(alpha: 0.12),
            width: 1.0,
          ),
        ),
      ),
      child: _HudBar(
        key: const ValueKey('hud-bar'),
        hud: hud,
        enabledCounters: orderedEnabledCounters,
        opponents: pod.remotePlayers,
        onTapBar: onOpenFullHud,
        onOpenPod: () => PodRoomDialog.show(context),
      ),
    );
  }
}

class _HudBar extends StatelessWidget {
  const _HudBar({
    super.key,
    required this.hud,
    required this.enabledCounters,
    required this.opponents,
    required this.onTapBar,
    required this.onOpenPod,
  });

  static const List<Color> _opponentSeatColors = [
    Color(0xFFFF2E93),
    Color(0xFF00E5FF),
    Color(0xFF00F5A0),
    Color(0xFFFFC83B),
    Color(0xFFC084FC),
  ];

  final CommanderHudState hud;
  final List<PlayerCounterType> enabledCounters;
  final List<PodPlayer> opponents;
  final VoidCallback? onTapBar;
  final VoidCallback onOpenPod;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;

    Color lifeColor = onSurface;
    if (hud.life <= 10) {
      lifeColor = AppTheme.dangerCrimson;
    } else if (hud.life <= 20) {
      lifeColor = Colors.amber;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey('hud-toggle-bar'),
        onTap: onTapBar,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              // Local Player Life Pill
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.favorite_rounded,
                    color: AppTheme.dangerCrimson,
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${hud.life}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: lifeColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),

              // Horizontally scrollable enabled counters & opponent life pills
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final counter in enabledCounters)
                          if (counter == PlayerCounterType.poison ||
                              hud.valueOf(counter) > 0)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    counter.icon,
                                    color: hud.valueOf(counter) > 0
                                        ? (counter ==
                                                    PlayerCounterType.poison &&
                                                hud.isPoisonLethal
                                            ? Colors.redAccent
                                            : counter.color)
                                        : onSurface.withValues(alpha: 0.35),
                                    size: 14,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    counter.isToggleStatus
                                        ? counter.shortLabel
                                        : hud.formattedValueOf(counter),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      color: hud.valueOf(counter) > 0
                                          ? (counter ==
                                                      PlayerCounterType
                                                          .poison &&
                                                  hud.isPoisonLethal
                                              ? Colors.redAccent
                                              : counter.color)
                                          : onSurface.withValues(alpha: 0.55),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        if (opponents.isNotEmpty) ...[
                          Container(
                            width: 1,
                            height: 18,
                            color: onSurface.withValues(alpha: 0.16),
                          ),
                          const SizedBox(width: 8),
                          for (var i = 0; i < opponents.length; i++) ...[
                            if (i > 0) const SizedBox(width: 6),
                            _MinimisedOpponentLifePill(
                              key: ValueKey(
                                'hud-opponent-life-${opponents[i].id}',
                              ),
                              opponent: opponents[i],
                              seatColor: _opponentSeatColors[
                                  i % _opponentSeatColors.length],
                              isDark: isDark,
                              onSurface: onSurface,
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 4),

              // Compact Connected Pod badge (only when connected) + Chevron
              Consumer(
                builder: (context, ref, _) {
                  final pod = ref.watch(podRoomProvider);
                  if (!pod.isConnected) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: FilledButton.tonalIcon(
                      key: const ValueKey('pod-room-toggle-button'),
                      onPressed: onOpenPod,
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        backgroundColor:
                            AppTheme.buffEmerald.withValues(alpha: 0.22),
                        foregroundColor: AppTheme.buffEmerald,
                      ),
                      icon: const Icon(
                        Icons.wifi_tethering_rounded,
                        size: 13,
                      ),
                      label: Text(
                        'Pod: ${pod.roomCode} (${pod.players.length})',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                },
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: onSurface.withValues(alpha: 0.65),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MinimisedOpponentLifePill extends StatelessWidget {
  const _MinimisedOpponentLifePill({
    super.key,
    required this.opponent,
    required this.seatColor,
    required this.isDark,
    required this.onSurface,
  });

  final PodPlayer opponent;
  final Color seatColor;
  final bool isDark;
  final Color onSurface;

  @override
  Widget build(BuildContext context) {
    final defeated = opponent.isDefeated;
    final Color lifeColor;
    if (defeated || opponent.life <= 10) {
      lifeColor = AppTheme.dangerCrimson;
    } else if (opponent.life <= 20) {
      lifeColor = Colors.amber;
    } else {
      lifeColor = onSurface;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: seatColor.withValues(alpha: isDark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: defeated
              ? AppTheme.dangerCrimson.withValues(alpha: 0.55)
              : seatColor.withValues(alpha: 0.48),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (defeated)
            const Icon(
              Icons.dangerous_rounded,
              size: 12,
              color: AppTheme.dangerCrimson,
            )
          else
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: seatColor,
              ),
            ),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 88),
            child: Text(
              opponent.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: onSurface.withValues(alpha: defeated ? 0.55 : 0.86),
                decoration: defeated ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Icon(
            Icons.favorite_rounded,
            size: 12,
            color: (defeated || opponent.life <= 10)
                ? AppTheme.dangerCrimson
                : seatColor,
          ),
          const SizedBox(width: 3),
          Text(
            '${opponent.life}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: lifeColor,
              decoration: defeated ? TextDecoration.lineThrough : null,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (opponent.poison > 0) ...[
            const SizedBox(width: 4),
            Icon(
              Icons.coronavirus_outlined,
              size: 11,
              color: opponent.poison >= 10
                  ? AppTheme.dangerCrimson
                  : AppTheme.buffEmerald,
            ),
            const SizedBox(width: 2),
            Text(
              '${opponent.poison}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: opponent.poison >= 10
                    ? AppTheme.dangerCrimson
                    : AppTheme.buffEmerald,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
