import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/app_settings_notifier.dart';
import '../application/board_notifier.dart';
import '../application/stack_manager_notifier.dart';
import '../application/token_enhancers_notifier.dart';
import '../core/features/app_features.dart';
import '../core/theme/app_theme.dart';
import '../domain/commands/board_command.dart';
import '../domain/models/token_group.dart';
import '../services/voice/speech_service.dart';
import 'commander_hud_page.dart';
import 'hints_screen.dart';
import 'settings_screen.dart';
import 'widgets/combat_breakdown_sheet.dart';
import 'widgets/commander_mini_hud.dart';
import 'widgets/create_token_sheet.dart';
import 'widgets/dice_roller_sheet.dart';
import 'widgets/directional_sheet.dart';
import 'widgets/playmat_theme_widgets.dart';
import 'widgets/stack_management_view.dart';
import 'widgets/token_enhancer_sheet.dart';
import 'widgets/token_stack_card.dart';
import 'widgets/trigger_doubler_sheet.dart';
import 'widgets/voice_command_bar.dart';

/// Formats large board counters cleanly (e.g. `12.5k`, `1.2M`) while keeping
/// normal token and power totals exact.
String formatCompactBoardCount(int value) {
  final abs = value.abs();
  if (abs < 10000) return '$value';
  final sign = value < 0 ? '-' : '';
  if (abs >= 1000000) {
    final m = abs / 1000000;
    return '$sign${m >= 10 || abs % 1000000 == 0 ? m.toStringAsFixed(0) : m.toStringAsFixed(1)}M';
  }
  final k = abs / 1000;
  return '$sign${k >= 100 || abs % 1000 == 0 ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}k';
}

/// Computes the dynamic split-screen row partitioning for [groups], scaling
/// seamlessly between **Cover Screen / Compact Portrait** and **Foldable
/// Unfolded Inner Display / Landscape** (e.g. Pixel 11 Fold):
///
/// ### Compact Portrait (Cover Screen, `isExpandedCanvas == false`)
/// - `1` stack: `[ [0] ]` (fills 100% of battlefield)
/// - `2` stacks: `[ [0], [1] ]` (split top & bottom)
/// - `3` stacks: `[ [0, 1], [2] ]` (2 up top, 1 full-width at bottom)
/// - `4` stacks: `[ [0, 1], [2, 3] ]` (2×2 quarters)
/// - `5+` stacks: pairs of 2 per row (`[2, 2, 1]`, `[2, 2, 2]`, etc.)
///
/// ### Expanded / Unfolded Inner Display (`isExpandedCanvas == true`)
/// - `1` stack: `[ [0] ]` (full canvas showcase)
/// - `2` stacks: `[ [0, 1] ]` (**Left & Right** across the center fold!)
/// - `3` stacks: `[ [0, 1], [2] ]` (2 side-by-side up top, 1 panoramic bottom)
/// - `4` stacks: `[ [0, 1], [2, 3] ]` (4 tablet quadrants aligned across fold)
/// - `5+` stacks: 3-column grid (`[3, 2]`, `[3, 3]`, etc.) when
///   [isWideThreeColumn] (`width >= 720`), otherwise pairs of 2.
List<List<TokenGroup>> buildBattlefieldRows(
  List<TokenGroup> groups, {
  bool isExpandedCanvas = false,
  bool isWideThreeColumn = false,
}) {
  final count = groups.length;
  if (count == 0) return const [];
  if (count == 1) return [[groups[0]]];

  if (count == 2) {
    return isExpandedCanvas
        ? [[groups[0], groups[1]]]
        : [[groups[0]], [groups[1]]];
  }

  final columnsPerRow = (isExpandedCanvas && isWideThreeColumn && count >= 5)
      ? 3
      : 2;

  final rows = <List<TokenGroup>>[];
  for (var i = 0; i < count; i += columnsPerRow) {
    final end = math.min(i + columnsPerRow, count);
    rows.add(groups.sublist(i, end));
  }
  return rows;
}

/// Main Phase 1 single-player MTG Commander token battlefield and Stack Management screen.
/// Features a persistent 2-tab switch ("Board State" and "Stack Management") that
/// remembers state seamlessly when switching back and forth.
class BoardScreen extends ConsumerStatefulWidget {
  const BoardScreen({super.key});

  @override
  ConsumerState<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends ConsumerState<BoardScreen> {
  int _selectedTabIndex = 0;
  bool _tabletopMode = false;
  bool _reorderMode = false;
  double _hDragDelta = 0;
  double _vDragDelta = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(voiceControllerProvider.notifier).warmUp());
    });
  }

  void _openCreateSheet(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 620),
      backgroundColor: isDark ? AppTheme.surface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => CreateTokenSheet(
        onCreate: (cmd) =>
            ref.read(boardNotifierProvider.notifier).dispatch(cmd),
      ),
    );
  }

  Future<void> _confirmClearBoard(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Battlefield?'),
        content: const Text(
          'Remove all tokens from the board? You can still Undo immediately after.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.dangerCrimson,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Wipe Board'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      ref.read(boardNotifierProvider.notifier).dispatch(ClearBoardCommand());
    }
  }

  void _untapAllCreaturesOnLongPress(BuildContext context, WidgetRef ref) {
    final board = ref.read(boardNotifierProvider);
    final hasTappedOrSickCreatures = board.tokenGroups.any(
      (g) => g.isCreature && (g.isTapped || g.hasSummoningSickness),
    );
    if (!hasTappedOrSickCreatures) return;

    final notifier = ref.read(boardNotifierProvider.notifier);
    notifier.dispatch(
      SetTappedCommand(allCreatures: true, isTapped: false),
    );

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: const Text('Untapped all creatures'),
        duration: const Duration(seconds: 2),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: notifier.undo,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(boardNotifierProvider);
    final notifier = ref.read(boardNotifierProvider.notifier);
    final stackEnabled = AppFeatures.enableStackManagement;
    final activeTabIndex = stackEnabled ? _selectedTabIndex : 0;
    final stackState = stackEnabled ? ref.watch(stackManagerProvider) : null;
    final hasTappedOrSickTokens =
        board.tokenGroups.any((g) => g.isTapped || g.hasSummoningSickness);
    final enhancers = ref.watch(tokenEnhancersProvider);
    final hasCreatures = board.tokenGroups.any((g) => g.isCreature);
    final totalPower = board.tokenGroups.where((g) => g.isCreature).fold<int>(
      0,
      (sum, g) =>
          sum + enhancers.effectivePtFor(g, board.tokenGroups).power * g.count,
    );
    final theme = Theme.of(context);
    final themePalette =
        ref.watch(appSettingsProvider.select((s) => s.themePalette));
    final onSurface = theme.colorScheme.onSurface;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final isCompactPhone = screenWidth < 760;
    final useTwoRowHeader = isCompactPhone && screenHeight >= 520;

    return Scaffold(
      appBar: _tabletopMode
          ? null
          : AppBar(
              toolbarHeight: useTwoRowHeader ? 88 : 54,
              centerTitle: false,
              titleSpacing: 10,
              title: LayoutBuilder(
                builder: (context, constraints) {
                  final maxW = constraints.maxWidth.isFinite
                      ? constraints.maxWidth
                      : screenWidth - 20;
                  final isWide = maxW >= 1020;
                  final statPadH = isWide ? 14.0 : 11.0;
                  final statMinW = isWide ? 82.0 : 0.0;
                  final actionPadH = isWide ? 14.0 : 11.0;
                  final actionMinW = isWide ? 78.0 : 0.0;
                  final pillGap = isWide ? 8.0 : 6.0;
                  final goldColor = themePalette.primaryAccent;
                  final readyColor = themePalette.buffEmerald;

                  final statPills = <Widget>[
                    _SummaryStatPill(
                      label: 'Total',
                      value: formatCompactBoardCount(board.totalTokenCount),
                      highlight: onSurface,
                      minWidth: statMinW,
                      horizontalPadding: statPadH,
                    ),
                    SizedBox(width: pillGap),
                    _SummaryStatPill(
                      label: 'Ready',
                      value: formatCompactBoardCount(board.untappedTokenCount),
                      highlight: readyColor,
                      minWidth: statMinW,
                      horizontalPadding: statPadH,
                    ),
                    if (hasCreatures) ...[
                      SizedBox(width: pillGap),
                      _SummaryStatPill(
                        key: const ValueKey('combat-power-pill'),
                        label: 'Power',
                        value: formatCompactBoardCount(totalPower),
                        highlight: goldColor,
                        minWidth: statMinW,
                        horizontalPadding: statPadH,
                        onTap: () => CombatBreakdownSheet.show(context),
                      ),
                    ],
                    if (AppFeatures.enableTokenEnhancers) ...[
                      SizedBox(width: pillGap),
                      _TokenMultiplierBadge(
                        multiplier: activeTabIndex == 0
                            ? enhancers.effectiveMultiplier
                            : stackState!.effectiveTriggerMultiplier,
                        hasPtModifiers: activeTabIndex == 0 &&
                            enhancers.hasActivePtModifiers,
                        minWidth: isWide ? 66.0 : 0.0,
                        horizontalPadding: statPadH,
                        onTap: () => activeTabIndex == 0
                            ? TokenEnhancerSheet.show(context)
                            : TriggerDoublerSheet.show(context),
                      ),
                    ],
                  ];

                  final actionPills = <Widget>[
                    _TopActionPill(
                      key: const ValueKey('untap-all-button'),
                      icon: Icons.rotate_left_rounded,
                      label: 'Untap',
                      tooltip: 'Untap all tokens & clear summoning sickness',
                      accentColor: goldColor,
                      isHighlighted: hasTappedOrSickTokens,
                      minWidth: actionMinW,
                      horizontalPadding: actionPadH,
                      onTap: hasTappedOrSickTokens
                          ? () => notifier.dispatch(UntapAllCommand())
                          : null,
                    ),
                    SizedBox(width: pillGap),
                    _TopActionPill(
                      key: const ValueKey('undo-button'),
                      icon: Icons.undo_rounded,
                      label: 'Undo',
                      tooltip: 'Undo last action',
                      minWidth: actionMinW,
                      horizontalPadding: actionPadH,
                      onTap: notifier.canUndo ? notifier.undo : null,
                    ),
                    if (board.tokenGroups.length > 1) ...[
                      SizedBox(width: pillGap),
                      _TopActionPill(
                        key: const ValueKey('reorder-stacks-button'),
                        icon: _reorderMode
                            ? Icons.check_rounded
                            : Icons.swap_vert_rounded,
                        label: _reorderMode ? 'Done' : 'Reorder',
                        tooltip: _reorderMode
                            ? 'Done Reordering'
                            : 'Reorder Token Stacks',
                        accentColor: goldColor,
                        isHighlighted: _reorderMode,
                        minWidth: actionMinW,
                        horizontalPadding: actionPadH,
                        onTap: () =>
                            setState(() => _reorderMode = !_reorderMode),
                      ),
                    ],
                    SizedBox(width: pillGap),
                    _TopActionPill(
                      key: const ValueKey('clear-board-button'),
                      icon: Icons.delete_sweep_outlined,
                      label: 'Clear',
                      tooltip: 'Board wipe / clear all tokens',
                      minWidth: actionMinW,
                      horizontalPadding: actionPadH,
                      onTap: board.tokenGroups.isNotEmpty
                          ? () => _confirmClearBoard(context, ref)
                          : null,
                    ),
                    SizedBox(width: pillGap),
                    _TopActionPill(
                      key: const ValueKey('tabletop-mode-button'),
                      icon: Icons.fullscreen_rounded,
                      label: 'Focus',
                      tooltip: 'Distraction-Free Tabletop Mode',
                      minWidth: actionMinW,
                      horizontalPadding: actionPadH,
                      onTap: () => setState(() {
                        _tabletopMode = true;
                        _reorderMode = false;
                      }),
                    ),
                    SizedBox(width: pillGap),
                    _TopActionPill(
                      key: const ValueKey('dice-roller-button'),
                      icon: Icons.casino_outlined,
                      label: 'Dice',
                      tooltip: 'Dice & Coin Roller',
                      minWidth: actionMinW,
                      horizontalPadding: actionPadH,
                      onTap: () => DiceRollerSheet.show(context),
                    ),
                    SizedBox(width: pillGap),
                    _TopActionPill(
                      key: const ValueKey('hints-button'),
                      icon: Icons.help_outline_rounded,
                      label: 'Guide',
                      tooltip: 'App & Voice Guide',
                      minWidth: actionMinW,
                      horizontalPadding: actionPadH,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const HintsScreen(),
                        ),
                      ),
                    ),
                    SizedBox(width: pillGap),
                    _TopActionPill(
                      key: const ValueKey('settings-button'),
                      icon: Icons.settings_outlined,
                      label: 'Settings',
                      tooltip: 'Settings & Deck Configs',
                      minWidth: actionMinW,
                      horizontalPadding: actionPadH,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SettingsScreen(),
                        ),
                      ),
                    ),
                  ];

                  if (useTwoRowHeader) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: statPills,
                          ),
                        ),
                        const SizedBox(height: 6),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: actionPills,
                          ),
                        ),
                      ],
                    );
                  }

                  if (isCompactPhone) {
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ...statPills,
                          const SizedBox(width: 12),
                          ...actionPills,
                        ],
                      ),
                    );
                  }

                  return SizedBox(
                    width: maxW,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minWidth: maxW),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: statPills,
                            ),
                            const SizedBox(width: 12),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: actionPills,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
      body: PlaymatBackground(
        palette: themePalette,
        child: SafeArea(
          top: _tabletopMode,
          bottom: false,
          child: Column(
          children: [
                // 1. Two-Tab Home Switcher: [Board State]  |  [Stack Management]
                if (stackEnabled && !_tabletopMode)
                  _HomeWorkspaceTabs(
                    selectedIndex: activeTabIndex,
                    tokenCount: board.totalTokenCount,
                    stackCount: stackState!.totalStackObjects,
                    onSelectTab: (idx) =>
                        setState(() => _selectedTabIndex = idx),
                  ),

                // 2. Compact Commander Life, Poison & Tax Summary Bar (tap or swipe left for full HUD page)
                if (AppFeatures.enableMiniHud && !_tabletopMode)
                  CommanderMiniHud(
                    onOpenFullHud: () => CommanderHudPage.open(context),
                  ),

                // 3. Body: 2-Tab IndexedStack when Stack Management is enabled, otherwise pure Board State
                Expanded(
                  child: () {
                    final isReorderable =
                        _reorderMode && board.tokenGroups.length > 1;
                    final boardStateBody = Column(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            key: const ValueKey('battlefield-long-press-untap'),
                            behavior: HitTestBehavior.translucent,
                            onLongPress: isReorderable
                                ? null
                                : () => _untapAllCreaturesOnLongPress(
                                    context,
                                    ref,
                                  ),
                            onHorizontalDragStart: isReorderable
                                ? null
                                : (_) => _hDragDelta = 0,
                            onHorizontalDragUpdate: isReorderable
                                ? null
                                : (details) {
                                    _hDragDelta += details.primaryDelta ?? 0;
                                  },
                            onHorizontalDragEnd: isReorderable
                                ? null
                                : (details) {
                                    final vx = details.primaryVelocity ?? 0;
                                    final dx = _hDragDelta;
                                    _hDragDelta = 0;
                                    if (vx > 420 || dx > 75) {
                                      showDirectionalSheet<void>(
                                        context: context,
                                        edge: SheetEdge.left,
                                        builder: (_) =>
                                            const TokenEnhancerSheet(),
                                      );
                                    } else if (vx < -420 || dx < -75) {
                                      CommanderHudPage.open(context);
                                    }
                                  },
                            onVerticalDragStart: isReorderable
                                ? null
                                : (_) => _vDragDelta = 0,
                            onVerticalDragUpdate: isReorderable
                                ? null
                                : (details) {
                                    _vDragDelta += details.primaryDelta ?? 0;
                                  },
                            onVerticalDragEnd: isReorderable
                                ? null
                                : (details) {
                                    final vy = details.primaryVelocity ?? 0;
                                    final dy = _vDragDelta;
                                    _vDragDelta = 0;
                                    if (vy > 420 || dy > 75) {
                                      if (_tabletopMode) {
                                        setState(() => _tabletopMode = false);
                                      } else {
                                        showDirectionalSheet<void>(
                                          context: context,
                                          edge: SheetEdge.top,
                                          builder: (_) =>
                                              const CombatBreakdownSheet(),
                                        );
                                      }
                                    } else if (vy < -420 || dy < -75) {
                                      if (!_tabletopMode) {
                                        setState(() {
                                          _tabletopMode = true;
                                          _reorderMode = false;
                                        });
                                      }
                                    }
                                  },
                            child: board.tokenGroups.isEmpty
                                ? _EmptyBattlefieldView(
                                    onDispatch: notifier.dispatch,
                                  )
                                : isReorderable
                                    ? _ReorderableStackList(
                                        groups: board.tokenGroups,
                                        onReorder: notifier.reorderGroups,
                                      )
                                    : _DynamicSplitBattlefield(
                                        groups: board.tokenGroups,
                                        onDispatch: notifier.dispatch,
                                      ),
                          ),
                        ),
                        if (!_tabletopMode)
                          VoiceCommandBar(
                            onOpenManualCreate: () =>
                                _openCreateSheet(context, ref),
                          ),
                        if (_tabletopMode)
                          SafeArea(
                            top: false,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 4, 12, 8),
                                child: _FloatingTabletopControls(
                                  totalPower: totalPower,
                                  hasCreatures: hasCreatures,
                                  onShowCombat: () =>
                                      CombatBreakdownSheet.show(context),
                                  onExitTabletop: () =>
                                      setState(() => _tabletopMode = false),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );

                    if (!stackEnabled) return boardStateBody;

                    return IndexedStack(
                      index: activeTabIndex,
                      children: [
                        boardStateBody,
                        const StackManagementView(),
                      ],
                    );
                  }(),
                ),
              ],
            ),
          ),
        ),
      );
  }
}

class _HomeWorkspaceTabs extends StatelessWidget {
  const _HomeWorkspaceTabs({
    required this.selectedIndex,
    required this.tokenCount,
    required this.stackCount,
    required this.onSelectTab,
  });

  final int selectedIndex;
  final int tokenCount;
  final int stackCount;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final primary = theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
      decoration: BoxDecoration(
        color: isDark ? theme.colorScheme.surface : Colors.white,
        border: Border(
          bottom: BorderSide(color: onSurface.withValues(alpha: 0.10)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabPillButton(
              key: const ValueKey('home-tab-board-state'),
              icon: Icons.grid_view_rounded,
              label: 'Board State',
              badgeCount: tokenCount,
              isSelected: selectedIndex == 0,
              accentColor: primary,
              onTap: () => onSelectTab(0),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _TabPillButton(
              key: const ValueKey('home-tab-stack-management'),
              icon: Icons.layers_rounded,
              label: 'Stack Management',
              badgeCount: stackCount,
              isSelected: selectedIndex == 1,
              accentColor: AppTheme.lotusPink,
              onTap: () => onSelectTab(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabPillButton extends StatelessWidget {
  const _TabPillButton({
    super.key,
    required this.icon,
    required this.label,
    required this.badgeCount,
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int badgeCount;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
                    colors: [
                      accentColor.withValues(alpha: isDark ? 0.26 : 0.16),
                      accentColor.withValues(alpha: isDark ? 0.12 : 0.08),
                    ],
                  )
                : null,
            color: isSelected ? null : onSurface.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? accentColor
                  : onSurface.withValues(alpha: 0.12),
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: isSelected
                      ? accentColor
                      : onSurface.withValues(alpha: 0.65),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: isSelected
                        ? onSurface
                        : onSurface.withValues(alpha: 0.70),
                  ),
                ),
                if (badgeCount > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$badgeCount',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        color: accentColor.computeLuminance() > 0.45
                            ? Colors.black
                            : Colors.white,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FoldDisplayMetrics {
  const _FoldDisplayMetrics({
    required this.verticalFoldGap,
    required this.isHalfOpenedTabletop,
  });

  final double verticalFoldGap;
  final bool isHalfOpenedTabletop;
}

_FoldDisplayMetrics _readFoldDisplayMetrics(BuildContext context) {
  final screenSize = MediaQuery.sizeOf(context);
  final features = MediaQuery.displayFeaturesOf(context);

  var verticalGap = 0.0;
  var halfOpenedHorizontal = false;

  for (final feature in features) {
    final isFoldOrHinge = feature.type == DisplayFeatureType.fold ||
        feature.type == DisplayFeatureType.hinge;
    if (!isFoldOrHinge) continue;

    final b = feature.bounds;
    final isVertical =
        b.height >= screenSize.height * 0.70 && b.width < screenSize.width * 0.25;
    final isHorizontal =
        b.width >= screenSize.width * 0.70 && b.height < screenSize.height * 0.25;

    if (isVertical) {
      // Give at least 12dp breathing room across the physical center crease
      // so card borders align cleanly on the left and right halves of the fold.
      verticalGap = math.max(verticalGap, math.max(12.0, b.width + 8.0));
    } else if (isHorizontal &&
        feature.state == DisplayFeatureState.postureHalfOpened) {
      halfOpenedHorizontal = true;
    }
  }

  return _FoldDisplayMetrics(
    verticalFoldGap: verticalGap,
    isHalfOpenedTabletop: halfOpenedHorizontal,
  );
}

class _DynamicSplitBattlefield extends StatelessWidget {
  const _DynamicSplitBattlefield({
    required this.groups,
    required this.onDispatch,
  });

  final List<TokenGroup> groups;
  final void Function(BoardCommand command) onDispatch;

  static const double _gap = 8.0;
  static const double _minComfortableRowHeight = 158.0;

  @override
  Widget build(BuildContext context) {
    final foldMetrics = _readFoldDisplayMetrics(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isExpandedCanvas = constraints.maxWidth >= 600 ||
            constraints.maxWidth > constraints.maxHeight * 1.08;
        final isWideThreeColumn = constraints.maxWidth >= 720;

        final rows = buildBattlefieldRows(
          groups,
          isExpandedCanvas: isExpandedCanvas,
          isWideThreeColumn: isWideThreeColumn,
        );

        final outerPad = isExpandedCanvas ? 10.0 : 8.0;
        final bottomExtra = foldMetrics.isHalfOpenedTabletop ? 6.0 : 0.0;
        final usableHeight =
            (constraints.maxHeight - outerPad * 2 - bottomExtra)
                .clamp(0.0, double.infinity);
        final totalRowGaps = (rows.length - 1) * _gap;
        final stretchedRowHeight =
            (usableHeight - totalRowGaps) / rows.length;

        // Fill 100% of available height whenever each row stays comfortable;
        // smoothly enable vertical scrolling only on huge token boards.
        if (stretchedRowHeight >= _minComfortableRowHeight) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              outerPad,
              outerPad,
              outerPad,
              outerPad + bottomExtra,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var r = 0; r < rows.length; r++) ...[
                  if (r > 0) const SizedBox(height: _gap),
                  Expanded(
                    child: _buildRow(
                      rows[r],
                      verticalFoldGap: foldMetrics.verticalFoldGap,
                    ),
                  ),
                ],
              ],
            ),
          );
        }

        return ListView.separated(
          padding: EdgeInsets.fromLTRB(
            outerPad,
            outerPad,
            outerPad,
            outerPad + bottomExtra,
          ),
          itemCount: rows.length,
          separatorBuilder: (_, _) => const SizedBox(height: _gap),
          itemBuilder: (_, r) => SizedBox(
            height: isExpandedCanvas ? 186 : 168,
            child: _buildRow(
              rows[r],
              verticalFoldGap: foldMetrics.verticalFoldGap,
            ),
          ),
        );
      },
    );
  }

  Widget _buildRow(
    List<TokenGroup> rowGroups, {
    required double verticalFoldGap,
  }) {
    final colGap = (rowGroups.length == 2 && verticalFoldGap > _gap)
        ? verticalFoldGap
        : _gap;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var c = 0; c < rowGroups.length; c++) ...[
          if (c > 0) SizedBox(width: colGap),
          Expanded(
            child: TokenStackCard(
              key: ValueKey('stack-card-${rowGroups[c].id}'),
              group: rowGroups[c],
              onDispatch: onDispatch,
            ),
          ),
        ],
      ],
    );
  }
}

class _SummaryStatPill extends StatelessWidget {
  const _SummaryStatPill({
    super.key,
    required this.label,
    required this.value,
    required this.highlight,
    this.onTap,
    this.minWidth = 0,
    this.horizontalPadding = 12,
  });

  final String label;
  final String value;
  final Color highlight;
  final VoidCallback? onTap;
  final double minWidth;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;

    final content = Container(
      constraints: BoxConstraints(minHeight: 36, minWidth: minWidth),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? theme.colorScheme.surface.withValues(alpha: 0.92)
            : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlight.withValues(alpha: isDark ? 0.38 : 0.28),
          width: 1.1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
              color: highlight,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: onSurface.withValues(alpha: 0.72),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: content,
      ),
    );
  }
}

class _TopActionPill extends StatelessWidget {
  const _TopActionPill({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    this.onTap,
    this.accentColor,
    this.isHighlighted = false,
    this.minWidth = 0,
    this.horizontalPadding = 12,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onTap;
  final Color? accentColor;
  final bool isHighlighted;
  final double minWidth;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final enabled = onTap != null;
    final activeAccent = accentColor;

    final Color bgColor;
    final Color borderColor;
    final Color fgColor;

    if (!enabled) {
      bgColor = onSurface.withValues(alpha: 0.05);
      borderColor = onSurface.withValues(alpha: 0.09);
      fgColor = onSurface.withValues(alpha: 0.34);
    } else if (isHighlighted && activeAccent != null) {
      bgColor = activeAccent.withValues(alpha: 0.22);
      borderColor = activeAccent.withValues(alpha: 0.70);
      fgColor = isDark ? activeAccent : const Color(0xFF92400E);
    } else {
      bgColor = isDark
          ? theme.colorScheme.surface.withValues(alpha: 0.92)
          : Colors.white;
      borderColor = onSurface.withValues(alpha: isDark ? 0.18 : 0.15);
      fgColor = onSurface;
    }

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: BoxConstraints(minHeight: 36, minWidth: minWidth),
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: borderColor,
                width: isHighlighted && enabled ? 1.2 : 1.1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 15.5, color: fgColor),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: fgColor,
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

class _ReorderableStackList extends StatelessWidget {
  const _ReorderableStackList({
    required this.groups,
    required this.onReorder,
  });

  final List<TokenGroup> groups;
  final void Function(int oldIndex, int newIndex) onReorder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return ReorderableListView.builder(
      padding: const EdgeInsets.all(14),
      buildDefaultDragHandles: false,
      itemCount: groups.length,
      onReorderItem: (oldIndex, newIndex) {
        final unadjusted = oldIndex < newIndex ? newIndex + 1 : newIndex;
        onReorder(oldIndex, unadjusted);
      },
      itemBuilder: (context, index) {
        final g = groups[index];
        return ReorderableDragStartListener(
          key: ValueKey('reorder-item-${g.id}'),
          index: index,
          child: Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(
                Icons.drag_handle_rounded,
                color: AppTheme.accentGold,
              ),
              title: Text(
                '${g.count}× ${g.name}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                g.isCreature
                    ? '${g.effectivePower}/${g.effectiveToughness} · ${g.isTapped ? 'Tapped' : 'Ready'}'
                    : 'Artifact / Utility Token',
                style: TextStyle(
                  fontSize: 12,
                  color: onSurface.withValues(alpha: 0.7),
                ),
              ),
              trailing: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: onSurface.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: onSurface.withValues(alpha: 0.14),
                  ),
                ),
                child: Text(
                  '#${index + 1}',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    color: onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FloatingTabletopControls extends ConsumerWidget {
  const _FloatingTabletopControls({
    required this.totalPower,
    required this.hasCreatures,
    required this.onShowCombat,
    required this.onExitTabletop,
  });

  final int totalPower;
  final bool hasCreatures;
  final VoidCallback onShowCombat;
  final VoidCallback onExitTabletop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isListening = ref.watch(voiceControllerProvider).isListening;
    return Material(
      color: Colors.black.withValues(alpha: 0.78),
      borderRadius: BorderRadius.circular(999),
      elevation: 8,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: AppTheme.accentGold.withValues(alpha: 0.55),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const ValueKey('tabletop-mic-button'),
              visualDensity: VisualDensity.compact,
              tooltip: 'Voice Command',
              onPressed: () =>
                  ref.read(voiceControllerProvider.notifier).toggleListening(),
              icon: Icon(
                isListening ? Icons.stop_circle_outlined : Icons.mic_rounded,
                color: isListening ? AppTheme.dangerCrimson : AppTheme.accentGold,
                size: 20,
              ),
            ),
            if (hasCreatures)
              TextButton.icon(
                key: const ValueKey('tabletop-power-button'),
                onPressed: onShowCombat,
                icon: const Icon(
                  Icons.flash_on_rounded,
                  size: 16,
                  color: AppTheme.accentGold,
                ),
                label: Text(
                  formatCompactBoardCount(totalPower),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            IconButton(
              key: const ValueKey('exit-tabletop-mode-button'),
              visualDensity: VisualDensity.compact,
              tooltip: 'Exit Tabletop Mode',
              onPressed: onExitTabletop,
              icon: const Icon(
                Icons.fullscreen_exit_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyBattlefieldView extends StatelessWidget {
  const _EmptyBattlefieldView({
    required this.onDispatch,
  });

  final void Function(BoardCommand command) onDispatch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final primary = theme.colorScheme.primary;
    final secondary = theme.colorScheme.secondary;
    final chipBg = isDark ? theme.colorScheme.surface : Colors.white;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      primary.withValues(alpha: 0.24),
                      secondary.withValues(alpha: 0.16),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: primary.withValues(alpha: 0.55),
                    width: 1.6,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: primary.withValues(alpha: 0.22),
                      blurRadius: 20,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Icon(
                  Icons.style_rounded,
                  size: 34,
                  color: primary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'No Tokens on the Battlefield',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tap Voice Command below (or ? at top right for hints):\n'
                '• "Create a 4 4 Angel with hex proof and flying"\n'
                '• "Add 2 +1/+1 counters to Saprolings"\n'
                '• "Tap all Zombies" · "Create 5 Treasure tokens"',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: onSurface.withValues(alpha: 0.68),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'QUICK SPAWN',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: onSurface.withValues(alpha: 0.48),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    label: const Text('4/4 Angel (Flying, Hexproof)'),
                    backgroundColor: chipBg,
                    onPressed: () => onDispatch(
                      CreateTokensCommand(
                        name: 'Angel',
                        basePower: 4,
                        baseToughness: 4,
                        colors: const [MtgColor.white],
                        keywords: const ['Hexproof', 'Flying'],
                      ),
                    ),
                  ),
                  ActionChip(
                    label: const Text('+3 Treasures'),
                    backgroundColor: chipBg,
                    onPressed: () => onDispatch(
                      CreateTokensCommand(
                        name: 'Treasure',
                        count: 3,
                        isCreature: false,
                      ),
                    ),
                  ),
                  ActionChip(
                    label: const Text('+2 Clues'),
                    backgroundColor: chipBg,
                    onPressed: () => onDispatch(
                      CreateTokensCommand(
                        name: 'Clue',
                        count: 2,
                        isCreature: false,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TokenMultiplierBadge extends StatelessWidget {
  const _TokenMultiplierBadge({
    required this.multiplier,
    required this.onTap,
    this.hasPtModifiers = false,
    this.minWidth = 0,
    this.horizontalPadding = 12,
  });

  final int multiplier;
  final VoidCallback onTap;
  final bool hasPtModifiers;
  final double minWidth;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final isActive = multiplier > 1 || hasPtModifiers;
    final badgeText = multiplier > 1 && hasPtModifiers
        ? '${multiplier}x•P/T'
        : (hasPtModifiers ? 'P/T' : '${multiplier}x');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: BoxConstraints(minHeight: 36, minWidth: minWidth),
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: isActive
                ? AppTheme.accentGold.withValues(alpha: 0.22)
                : (isDark
                    ? theme.colorScheme.surface.withValues(alpha: 0.92)
                    : Colors.white),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive
                  ? AppTheme.accentGold
                  : onSurface.withValues(alpha: isDark ? 0.18 : 0.15),
              width: isActive ? 1.4 : 1.1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.bolt_rounded,
                size: 14.5,
                color: isActive
                    ? AppTheme.accentGold
                    : onSurface.withValues(alpha: 0.58),
              ),
              const SizedBox(width: 3),
              Text(
                badgeText,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: isActive ? AppTheme.accentGold : onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
