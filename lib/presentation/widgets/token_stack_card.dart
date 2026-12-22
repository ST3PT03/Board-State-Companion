import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/app_settings_notifier.dart';
import '../../application/board_notifier.dart';
import '../../application/board_reducer.dart' show kMaxTokenStackCount;
import '../../application/token_enhancers_notifier.dart';
import '../../core/features/app_features.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/commands/board_command.dart';
import '../../domain/models/card_finish.dart';
import '../../domain/models/token_group.dart';
import '../../services/scryfall/scryfall_art_service.dart';
import 'grant_keyword_sheet.dart';
import 'holo_card_overlay.dart';
import 'living_token_art_layer.dart';
import 'playmat_theme_widgets.dart';
import 'token_cosmetics_sheet.dart';

/// Computes an MTG Arena-style clockwise tap rotation and exact bounding-box
/// inscribed scale factor so a rotated card stays completely inside its [width]
/// × [height] tile without overlapping adjacent cards.
({double turns, double scale}) computeTappedCardTransform(
  double width,
  double height,
) {
  if (width <= 0 || height <= 0) {
    return (turns: 0.0, scale: 1.0);
  }
  final aspect = math.max(width / height, height / width);
  final angleRad = (0.16 / aspect).clamp(0.055, 0.14);
  final sinT = math.sin(angleRad);
  final cosT = math.cos(angleRad);
  final rotW = width * cosT + height * sinT;
  final rotH = width * sinT + height * cosT;
  final fitScale =
      (math.min(width / rotW, height / rotH) * 0.97).clamp(0.5, 0.94);
  return (turns: angleRad / (2 * math.pi), scale: fitScale);
}

/// Full-bleed Scryfall-art-backed tile representing a stack ([TokenGroup]) of tokens.
///
/// Layout structure:
/// - **Top corners:** `×Count` badge (top-left) and color pips + `P/T` shield (top-right)
/// - **Center showcase:** Full-width centered **Token Title** so the entire name is
///   always readable, with **Keyword Bubbles** (for creatures) or an **Oracle Ability
///   Text Box** (for Treasures, Clues, Food, Blood, etc.) centered right below it
/// - **Bottom controls:** Large primary **Activate** button for utility tokens
///   (e.g. `Tap & Sacrifice 1`), or individual `Tap 1` / `Buff 1` / `Remove 1` controls.
class TokenStackCard extends ConsumerStatefulWidget {
  const TokenStackCard({
    super.key,
    required this.group,
    required this.onDispatch,
  });

  final TokenGroup group;
  final void Function(BoardCommand command) onDispatch;

  @override
  ConsumerState<TokenStackCard> createState() => _TokenStackCardState();
}

class _TokenStackCardState extends ConsumerState<TokenStackCard> {
  int _countDelta = 0;
  int _counterDelta = 0;
  Timer? _deltaTimer;

  @override
  void didUpdateWidget(covariant TokenStackCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.group.id != widget.group.id) {
      _deltaTimer?.cancel();
      _countDelta = 0;
      _counterDelta = 0;
      return;
    }

    final dCount = widget.group.count - oldWidget.group.count;
    final dCounters =
        widget.group.plusOneCounters - oldWidget.group.plusOneCounters;
    if (dCount != 0 || dCounters != 0) {
      _countDelta += dCount;
      _counterDelta += dCounters;
      _deltaTimer?.cancel();
      _deltaTimer = Timer(const Duration(milliseconds: 1500), () {
        if (!mounted) return;
        setState(() {
          _countDelta = 0;
          _counterDelta = 0;
        });
      });
    }
  }

  @override
  void dispose() {
    _deltaTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final onDispatch = widget.onDispatch;
    final animatedTokenArt =
        ref.watch(appSettingsProvider).animatedTokenArt;
    final palette =
        ref.watch(appSettingsProvider.select((s) => s.themePalette));
    final showHolo = AppFeatures.enableHoloCosmetics;
    final cardFinish = showHolo
        ? (group.finish ?? ref.watch(appSettingsProvider).cardFinish)
        : CardFinish.matte;
    final accent = AppTheme.accentForColors(group.colors);
    final isTapped = group.isTapped;
    final enhancers = ref.watch(tokenEnhancersProvider);
    final boardGroups = group.isCreature && enhancers.hasActivePtModifiers
        ? ref.watch(boardNotifierProvider).tokenGroups
        : const <TokenGroup>[];
    final effectivePt = group.isCreature && enhancers.hasActivePtModifiers
        ? enhancers.effectivePtFor(group, boardGroups)
        : (power: group.effectivePower, toughness: group.effectiveToughness);
    final hasPtBuff = effectivePt.power > group.basePower ||
        effectivePt.toughness > group.baseToughness;
    final hasPtDebuff = !hasPtBuff &&
        (effectivePt.power < group.basePower ||
            effectivePt.toughness < group.baseToughness);
    final hasBuff = group.plusOneCounters > 0 || hasPtBuff;
    final hasDebuff = group.plusOneCounters < 0 || hasPtDebuff;
    final ptLabel = '${effectivePt.power}/${effectivePt.toughness}';
    final utility = !group.isCreature ? group.utilityAbility : null;
    final oracleText = !group.isCreature ? group.resolvedAbilityText : null;

    void openKeywords() {
      GrantKeywordSheet.show(
        context,
        group: group,
        onDispatch: onDispatch,
      );
    }

    void openCosmetics() {
      if (!AppFeatures.enableHoloCosmetics) return;
      TokenCosmeticsSheet.show(
        context,
        group: group,
        onDispatch: onDispatch,
      );
    }

    void handleDoubleTap() {
      HapticFeedback.mediumImpact();
      onDispatch(
        SetTappedCommand(
          groupId: group.id,
          isTapped: !isTapped,
          count: 1,
        ),
      );
    }

    void handleLongPressToggleStack() {
      HapticFeedback.mediumImpact();
      onDispatch(
        SetTappedCommand(
          groupId: group.id,
          isTapped: !isTapped,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 275;
        final isShort = constraints.maxHeight < 215;
        final isVeryShort = constraints.maxHeight < 210;
        final isHero =
            constraints.maxWidth >= 320 && constraints.maxHeight >= 340;

        final outerPadH = isNarrow ? 8.0 : 12.0;
        final outerPadV = isShort ? 6.0 : 10.0;
        final titleFontSize =
            isHero ? 28.0 : (isShort || isNarrow ? 16.5 : 21.0);

        final tapTransform = isTapped
            ? computeTappedCardTransform(
                constraints.maxWidth,
                constraints.maxHeight,
              )
            : (turns: 0.0, scale: 1.0);

        return RepaintBoundary(
          child: AnimatedRotation(
            turns: tapTransform.turns,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            child: AnimatedScale(
              scale: tapTransform.scale,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: GestureDetector(
              onLongPress: AppFeatures.enableHoloCosmetics
                  ? openCosmetics
                  : handleLongPressToggleStack,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: tokenCardFramePadding(palette),
                decoration: buildTokenCardFrameDecoration(
                  palette: palette,
                  manaAccent: accent,
                  isTapped: isTapped,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12.5),
                  child: Stack(
                  fit: StackFit.expand,
              children: [
                // 1. Background Artwork Layer (Scryfall art_crop or mana gradient)
                LivingTokenArtMotion(
                  enabled: animatedTokenArt && !isTapped,
                  child: _CardArtBackdrop(
                    artImageUrl: group.artImageUrl,
                    accent: accent,
                    isTapped: isTapped,
                  ),
                ),

                // 2. Readability Scrim (lighter mid-card gradient so Scryfall art shines through)
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.32, 0.68, 1.0],
                      colors: [
                        Colors.black.withValues(alpha: isTapped ? 0.72 : 0.44),
                        Colors.black.withValues(alpha: isTapped ? 0.56 : 0.24),
                        Colors.black.withValues(alpha: isTapped ? 0.64 : 0.36),
                        Colors.black.withValues(alpha: isTapped ? 0.90 : 0.82),
                      ],
                    ),
                  ),
                ),

                // 2a. Theme Card-Frame Overlay (rivets, flourishes, HUD brackets, mana rail)
                Positioned.fill(
                  child: TokenCardFrameOverlay(
                    palette: palette,
                    manaAccent: accent,
                    isTapped: isTapped,
                  ),
                ),

                // 2b. Living Elemental / Mana Particle FX (Merfolk bubbles, Goblin embers, etc.)
                if (animatedTokenArt)
                  Positioned.fill(
                    child: TokenParticleOverlay(
                      group: group,
                      isTapped: isTapped,
                    ),
                  ),

                // 3. Holographic / Foil Light-Sweep Layer (Packaged for future update)
                if (showHolo && cardFinish != CardFinish.matte)
                  Positioned.fill(
                    child: HoloCardOverlay(finish: cardFinish),
                  ),

                // 3b. Transient Lotus-style Delta Popup (+5, -2, +2/+2)
                if (_countDelta != 0 || _counterDelta != 0)
                  Positioned(
                    top: 6,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: _DeltaPopupBadge(
                          countDelta: _countDelta,
                          counterDelta: _counterDelta,
                        ),
                      ),
                    ),
                  ),

                // 4. Foreground Content
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: outerPadH,
                    vertical: outerPadV,
                  ),
                  child: LayoutBuilder(
                    builder: (context, innerConstraints) {
                      final minH = innerConstraints.maxHeight.isFinite
                          ? innerConstraints.maxHeight
                          : 0.0;
                      return SingleChildScrollView(
                        physics: isShort
                            ? const ClampingScrollPhysics()
                            : const NeverScrollableScrollPhysics(),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: GestureDetector(
                                key: ValueKey(
                                  'card-double-tap-surface-${group.id}',
                                ),
                                behavior: HitTestBehavior.opaque,
                                onDoubleTap: handleDoubleTap,
                              ),
                            ),
                            ConstrainedBox(
                              constraints: BoxConstraints(minHeight: minH),
                              child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Top Corners: [Swipe / Abilities] on left, transient status chips on right
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 4,
                                runSpacing: 4,
                                children: [
                          _SwipeForKeywordsChip(
                            onTap: openKeywords,
                            compact: isNarrow || isShort,
                          ),
                          if (showHolo &&
                              cardFinish == CardFinish.prismaticFoil)
                            GestureDetector(
                              onTap: openCosmetics,
                              child: const _StatusChip(
                                icon: Icons.auto_awesome,
                                label: 'FOIL',
                                color: Colors.cyanAccent,
                              ),
                            ),
                          if (showHolo && cardFinish == CardFinish.gildedGold)
                            GestureDetector(
                              onTap: openCosmetics,
                              child: const _StatusChip(
                                icon: Icons.workspace_premium,
                                label: 'GOLD',
                                color: AppTheme.accentGold,
                              ),
                            ),
                          if (group.isCreature && group.hasSummoningSickness)
                            Tooltip(
                              message: 'Tap to remove Summoning Sickness',
                              child: GestureDetector(
                                key: ValueKey('clear-sick-${group.id}'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  onDispatch(
                                    UpdateTokenGroupCommand(
                                      groupId: group.id,
                                      hasSummoningSickness: false,
                                    ),
                                  );
                                },
                                child: const _StatusChip(
                                  icon: Icons.hourglass_bottom_rounded,
                                  label: 'SICK ×',
                                  color: Color(0xFFF59E0B),
                                  isInteractive: true,
                                ),
                              ),
                            ),
                          if (isTapped)
                            const _StatusChip(
                              icon: Icons.rotate_right_rounded,
                              label: 'TAPPED',
                              color: AppTheme.accentGold,
                            ),
                          if (hasBuff || hasDebuff)
                            _StatusChip(
                              icon: Icons.auto_awesome,
                              label: group.plusOneCounters > 0
                                  ? '+${group.plusOneCounters}/+${group.plusOneCounters}'
                                  : '${group.plusOneCounters}/${group.plusOneCounters}',
                              color: hasBuff
                                  ? AppTheme.buffEmerald
                                  : AppTheme.dangerCrimson,
                            ),
                          if (group.assignedPuckId != null)
                            const _StatusChip(
                              icon: Icons.bluetooth_connected_rounded,
                              label: 'Puck',
                              color: Color(0xFF38BDF8),
                            ),
                        ],
                      ),

                      // Center Showcase: Title + Central [Color Identity & P/T] + Keywords / Oracle Box
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onDoubleTap: handleDoubleTap,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                  Text(
                                    group.name,
                                    textAlign: TextAlign.center,
                                    maxLines: isShort ? 1 : 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: palette.useSerifTitles
                                          ? 'serif'
                                          : null,
                                      fontSize: titleFontSize,
                                      fontWeight: FontWeight.w900,
                                      height: 1.08,
                                      letterSpacing:
                                          palette.useSerifTitles ? 0.4 : 0.2,
                                      color: Colors.white,
                                      shadows: const [
                                        Shadow(
                                          color: Colors.black,
                                          blurRadius: 12,
                                        ),
                                        Shadow(
                                          color: Colors.black,
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: isShort ? 3 : 6),

                                  // Central Identity Row: Color Identity + Power/Toughness
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: isNarrow ? 5 : 8,
                                    runSpacing: 4,
                                    children: [
                                      _ColorIdentityBadge(
                                        colors: group.colors,
                                        accent: accent,
                                        compact: isNarrow || isShort,
                                        hero: isHero,
                                      ),
                                      if (group.isCreature)
                                        _PowerToughnessShield(
                                          label: ptLabel,
                                          baseLabel:
                                              '${group.basePower}/${group.baseToughness}',
                                          isBuffed: hasBuff,
                                          isDebuffed: hasDebuff,
                                          compact: isNarrow || isShort,
                                          hero: isHero,
                                        ),
                                    ],
                                  ),

                                  // Creature Keyword Bubbles right below central P/T & Color
                                  if (group.keywords.isNotEmpty) ...[
                                    SizedBox(height: isShort ? 3 : 6),
                                    _KeywordList(
                                      keywords: group.keywords,
                                      accent: accent,
                                      compact: isNarrow || isShort,
                                      maxVisible: isShort ? 3 : 5,
                                      onMoreTap: openKeywords,
                                    ),
                                  ],

                                  // Utility / Artifact Rules Text Box (Treasure, Clue, etc.)
                                  if (oracleText != null &&
                                      oracleText.isNotEmpty &&
                                      !isVeryShort) ...[
                                    SizedBox(height: isShort ? 4 : 7),
                                    Container(
                                      constraints:
                                          const BoxConstraints(maxWidth: 340),
                                      padding: EdgeInsets.symmetric(
                                        horizontal: isNarrow ? 7 : 12,
                                        vertical: isShort ? 4 : 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black
                                            .withValues(alpha: 0.56),
                                        borderRadius:
                                            BorderRadius.circular(10),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.24),
                                        ),
                                      ),
                                      child: Text(
                                        oracleText,
                                        textAlign: TextAlign.center,
                                        maxLines: isShort ? 2 : 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: isNarrow ? 10.5 : 12.0,
                                          height: 1.22,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white
                                              .withValues(alpha: 0.94),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                    SizedBox(height: isShort ? 4 : 6),

                    // Bottom Controls: Utility Token Activation vs Creature Controls
                    if (utility != null)
                      _UtilityTokenControls(
                        group: group,
                        utility: utility,
                        accent: accent,
                        isNarrow: isNarrow,
                        isShort: isShort,
                        onDispatch: onDispatch,
                        onOpenKeywords: openKeywords,
                      )
                    else
                      _CreatureTokenControls(
                        group: group,
                        accent: accent,
                        isNarrow: isNarrow,
                        isShort: isShort,
                        onDispatch: onDispatch,
                        onOpenKeywords: openKeywords,
                      ),
                  ],
                ),
              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
      ),
    ),
  ),
  );
}
  );
}
}

class _UtilityTokenControls extends StatelessWidget {
  const _UtilityTokenControls({
    required this.group,
    required this.utility,
    required this.accent,
    required this.isNarrow,
    required this.isShort,
    required this.onDispatch,
    required this.onOpenKeywords,
  });

  final TokenGroup group;
  final UtilityTokenAbility utility;
  final Color accent;
  final bool isNarrow;
  final bool isShort;
  final void Function(BoardCommand command) onDispatch;
  final VoidCallback onOpenKeywords;

  @override
  Widget build(BuildContext context) {
    final canActivate = !utility.requiresTap || !group.isTapped;
    final buttonLabel = !canActivate
        ? (isNarrow ? 'Tapped' : 'Tapped (Untap to Use)')
        : (isNarrow ? utility.shortActivateLabel : utility.activateLabel);

    final compact = isNarrow || isShort;
    final bottomRowHeight = compact ? 36.0 : 44.0;
    final gap = isNarrow ? 5.0 : 8.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: ValueKey('activate-utility-${group.id}'),
          onPressed: canActivate
              ? () {
                  if (utility.sacrificesSelf) {
                    onDispatch(
                      RemoveTokensCommand(
                        groupId: group.id,
                        count: 1,
                        isActivation: true,
                      ),
                    );
                  } else {
                    onDispatch(
                      SetTappedCommand(
                        groupId: group.id,
                        isTapped: true,
                        count: 1,
                      ),
                    );
                  }
                }
              : null,
          icon: Icon(
            utility.sacrificesSelf
                ? Icons.bolt_rounded
                : Icons.rotate_right_rounded,
            size: isShort ? 17 : 20,
          ),
          label: Text(
            buttonLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: isNarrow ? 12.0 : 14.0,
              fontWeight: FontWeight.w900,
            ),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.accentGold,
            foregroundColor: Colors.black,
            disabledBackgroundColor: Colors.white.withValues(alpha: 0.14),
            disabledForegroundColor: Colors.white.withValues(alpha: 0.55),
            padding: EdgeInsets.symmetric(
              horizontal: isNarrow ? 8 : 12,
              vertical: isShort ? 7 : 10,
            ),
            minimumSize: Size(0, isShort ? 36 : 42),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
            ),
          ),
        ),
        SizedBox(height: isShort ? 4 : 6),
        SizedBox(
          height: bottomRowHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isNarrow ? 66 : 136),
                child: _QuantityBadge(
                  count: group.count,
                  accent: accent,
                  compact: compact,
                  onIncrementOne: () => onDispatch(
                    CreateTokensCommand(
                      name: group.name,
                      count: 1,
                      isCreature: group.isCreature,
                      basePower: group.basePower,
                      baseToughness: group.baseToughness,
                      colors: group.colors,
                      keywords: group.keywords,
                      plusOneCounters: group.plusOneCounters,
                      isTapped: group.isTapped,
                    ),
                  ),
                  onLongPressQuickAdd: () => _showQuickQuantityDialog(
                    context,
                    group: group,
                    onDispatch: onDispatch,
                  ),
                ),
              ),
              if (!isShort) ...[
                SizedBox(width: gap),
                Expanded(
                  child: _CompactSecondaryButton(
                    key: ValueKey('tap-one-${group.id}'),
                    label: group.isTapped ? 'Untap 1' : 'Tap 1 Only',
                    compact: compact,
                    onPressed: () => onDispatch(
                      SetTappedCommand(
                        groupId: group.id,
                        isTapped: !group.isTapped,
                        count: 1,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: gap),
                Expanded(
                  child: _CompactSecondaryButton(
                    key: ValueKey('remove-one-${group.id}'),
                    label: isNarrow ? '-1' : 'Remove 1',
                    compact: compact,
                    onPressed: () => onDispatch(
                      RemoveTokensCommand(
                        groupId: group.id,
                        count: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CreatureTokenControls extends StatelessWidget {
  const _CreatureTokenControls({
    required this.group,
    required this.accent,
    required this.isNarrow,
    required this.isShort,
    required this.onDispatch,
    required this.onOpenKeywords,
  });

  final TokenGroup group;
  final Color accent;
  final bool isNarrow;
  final bool isShort;
  final void Function(BoardCommand command) onDispatch;
  final VoidCallback onOpenKeywords;

  @override
  Widget build(BuildContext context) {
    final compact = isNarrow || isShort;
    final bottomRowHeight = compact ? 36.0 : 44.0;
    final gap = isNarrow ? 5.0 : 8.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Conditional stack-wide row sits full-width ABOVE the bottom row so
        // appearing/hiding never shifts ×N +1, Buff 1, or Remove 1.
        if (!isShort && (group.count > 1 || group.plusOneCounters != 0)) ...[
          Row(
            children: [
              if (group.count > 1)
                Expanded(
                  child: _CompactSecondaryButton(
                    key: ValueKey('buff-stack-${group.id}'),
                    label: isNarrow
                        ? 'Buff All'
                        : '+1/+1 All (${group.count})',
                    borderColor: AppTheme.buffEmerald,
                    compact: compact,
                    onPressed: () => onDispatch(
                      ModifyCountersCommand(
                        groupId: group.id,
                        delta: 1,
                      ),
                    ),
                  ),
                ),
              if (group.plusOneCounters != 0) ...[
                if (group.count > 1) SizedBox(width: gap),
                Expanded(
                  child: _ActionButton(
                    key: ValueKey('debuff-stack-${group.id}'),
                    icon: Icons.remove_circle_outline_rounded,
                    label: isNarrow ? 'Remove -1/-1' : 'Remove a -1/-1 Counter',
                    tooltip: 'Remove a +1/+1 counter (-1/-1)',
                    color: const Color(0xFFFB923C),
                    compact: compact,
                    onPressed: () => onDispatch(
                      ModifyCountersCommand(
                        groupId: group.id,
                        delta: -1,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
        ],
        SizedBox(
          height: bottomRowHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isNarrow ? 66 : 136),
                child: _QuantityBadge(
                  count: group.count,
                  accent: accent,
                  compact: compact,
                  onIncrementOne: () => onDispatch(
                    CreateTokensCommand(
                      name: group.name,
                      count: 1,
                      isCreature: group.isCreature,
                      basePower: group.basePower,
                      baseToughness: group.baseToughness,
                      colors: group.colors,
                      keywords: group.keywords,
                      plusOneCounters: group.plusOneCounters,
                      isTapped: group.isTapped,
                    ),
                  ),
                  onLongPressQuickAdd: () => _showQuickQuantityDialog(
                    context,
                    group: group,
                    onDispatch: onDispatch,
                  ),
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                child: _ActionButton(
                  key: ValueKey('buff-one-${group.id}'),
                  icon: Icons.exposure_plus_1_rounded,
                  label: isNarrow ? '+1/+1' : 'Buff 1',
                  tooltip: 'Put a +1/+1 counter on 1 token',
                  color: AppTheme.buffEmerald,
                  compact: compact,
                  onPressed: () => onDispatch(
                    ModifyCountersCommand(
                      groupId: group.id,
                      delta: 1,
                      count: 1,
                    ),
                  ),
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                child: _ActionButton(
                  key: ValueKey('remove-one-${group.id}'),
                  icon: Icons.person_remove_outlined,
                  label: isNarrow ? '-1' : 'Remove 1',
                  tooltip: 'Remove 1 token from stack',
                  color: AppTheme.dangerCrimson,
                  compact: compact,
                  onPressed: () => onDispatch(
                    RemoveTokensCommand(
                      groupId: group.id,
                      count: 1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CardArtBackdrop extends ConsumerWidget {
  const _CardArtBackdrop({
    required this.artImageUrl,
    required this.accent,
    required this.isTapped,
  });

  final String? artImageUrl;
  final Color accent;
  final bool isTapped;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0.0, -0.25),
          radius: 1.15,
          colors: [
            accent.withValues(alpha: 0.38),
            AppTheme.surfaceElevated,
            AppTheme.background,
          ],
        ),
      ),
    );

    final url = artImageUrl;
    if (url == null || url.isEmpty) {
      return fallback;
    }

    final cachedBytes = ref.read(scryfallArtServiceProvider).peekCachedBytes(url);
    final Widget imageWidget;
    if (cachedBytes != null) {
      imageWidget = Image.memory(
        cachedBytes,
        fit: BoxFit.cover,
        alignment: const Alignment(0.0, -0.25),
        cacheWidth: 640,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
      );
    } else {
      imageWidget = Image.network(
        url,
        fit: BoxFit.cover,
        alignment: const Alignment(0.0, -0.25),
        cacheWidth: 640,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded) return child;
          return Stack(
            fit: StackFit.expand,
            children: [
              fallback,
              AnimatedOpacity(
                opacity: frame == null ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOut,
                child: child,
              ),
            ],
          );
        },
        errorBuilder: (_, _, _) => fallback,
      );
    }

    return ColorFiltered(
      colorFilter: isTapped
          ? const ColorFilter.matrix(<double>[
              0.408, 0.283, 0.029, 0, 0,
              0.084, 0.607, 0.029, 0, 0,
              0.084, 0.283, 0.353, 0, 0,
              0, 0, 0, 1, 0,
            ])
          : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
      child: imageWidget,
    );
  }
}

class _KeywordList extends StatelessWidget {
  const _KeywordList({
    required this.keywords,
    required this.accent,
    required this.compact,
    this.maxVisible = 3,
    required this.onMoreTap,
  });

  final List<String> keywords;
  final Color accent;
  final bool compact;
  final int maxVisible;
  final VoidCallback onMoreTap;

  @override
  Widget build(BuildContext context) {
    final showCount =
        (keywords.length > maxVisible) ? maxVisible : keywords.length;
    final visibleKeywords = keywords.take(showCount).toList();
    final remaining = keywords.length - showCount;

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 4,
      runSpacing: 3,
      children: [
        for (final kw in visibleKeywords)
          _KeywordBubble(
            label: kw,
            accent: accent,
            compact: compact,
          ),
        if (remaining > 0)
          GestureDetector(
            onTap: onMoreTap,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 6 : 8,
                vertical: compact ? 2.0 : 3.0,
              ),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: accent.withValues(alpha: 0.60),
                  width: 1.0,
                ),
              ),
              child: Text(
                '+$remaining more',
                style: TextStyle(
                  fontSize: compact ? 9.5 : 11.0,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _KeywordBubble extends StatelessWidget {
  const _KeywordBubble({
    required this.label,
    required this.accent,
    required this.compact,
  });

  final String label;
  final Color accent;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 2.5 : 3.5,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: accent.withValues(alpha: 0.78),
          width: 1.15,
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: compact ? 10.5 : 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _SwipeForKeywordsChip extends StatelessWidget {
  const _SwipeForKeywordsChip({
    required this.onTap,
    required this.compact,
  });

  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: AppFeatures.enableHoloCosmetics
          ? 'Tap for abilities · Hold card for cosmetics'
          : 'Tap for abilities & keywords',
      child: Material(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 7 : 10,
              vertical: compact ? 4 : 5,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white24, width: 1.0),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.auto_awesome,
                    size: 13,
                    color: AppTheme.accentGold,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    compact ? 'Abilities' : 'Abilities (Tap)',
                    style: TextStyle(
                      fontSize: compact ? 10.5 : 11.5,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuantityBadge extends StatelessWidget {
  const _QuantityBadge({
    required this.count,
    required this.accent,
    required this.compact,
    required this.onIncrementOne,
    required this.onLongPressQuickAdd,
  });

  final int count;
  final Color accent;
  final bool compact;
  final VoidCallback onIncrementOne;
  final VoidCallback onLongPressQuickAdd;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Tap +1 · Hold for +5 / +10 / ×2 / Custom',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: onIncrementOne,
          onLongPress: onLongPressQuickAdd,
          borderRadius: BorderRadius.circular(11),
          child: Container(
            alignment: Alignment.center,
            constraints: BoxConstraints(
              minWidth: compact ? 44 : 60,
              minHeight: compact ? 34 : 42,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 6 : 11,
              vertical: compact ? 2 : 4,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withValues(alpha: 0.78),
                  accent.withValues(alpha: 0.28),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: accent.withValues(alpha: 0.90),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.25),
                  blurRadius: 8,
                ),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    count >= 10000
                        ? '×${_formatCompactQuantity(count)}'
                        : '×$count',
                    style: TextStyle(
                      fontSize: compact ? 17.5 : 23.5,
                      fontWeight: FontWeight.w900,
                      height: 1.05,
                      color: Colors.white,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.32),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '+1',
                      style: TextStyle(
                        fontSize: compact ? 9.5 : 11,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ColorIdentityBadge extends StatelessWidget {
  const _ColorIdentityBadge({
    required this.colors,
    required this.accent,
    required this.compact,
    required this.hero,
  });

  final List<MtgColor> colors;
  final Color accent;
  final bool compact;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final effectiveColors =
        colors.isEmpty ? const [MtgColor.colorless] : colors;
    final showTextLabel =
        hero || (!compact && effectiveColors.length <= 2) || effectiveColors.length == 1;
    final labelText = effectiveColors.length <= 2
        ? effectiveColors.map((c) => c.label).join(' · ')
        : '${effectiveColors.length}-Color';

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 11,
        vertical: compact ? 4.5 : 6,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: accent.withValues(alpha: 0.78),
          width: 1.3,
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < effectiveColors.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              _ColorPip(
                effectiveColors[i],
                size: hero ? 22 : (compact ? 17 : 20),
              ),
            ],
            if (showTextLabel) ...[
              const SizedBox(width: 6),
              Text(
                labelText,
                style: TextStyle(
                  fontSize: hero ? 13.5 : (compact ? 11.0 : 12.5),
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                  color: Colors.white.withValues(alpha: 0.95),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ColorPip extends StatelessWidget {
  const _ColorPip(this.color, {this.size = 19.0});

  final MtgColor color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppTheme.pipFillColor(color),
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.45),
          width: 1.0,
        ),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 3)],
      ),
      child: Text(
        color.code,
        style: TextStyle(
          fontSize: size * 0.56,
          fontWeight: FontWeight.w900,
          height: 1.0,
          color: AppTheme.pipForegroundColor(color),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.icon,
    required this.label,
    required this.color,
    this.isInteractive = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool isInteractive;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints:
          isInteractive ? const BoxConstraints(minHeight: 32) : null,
      padding: EdgeInsets.symmetric(
        horizontal: isInteractive ? 11 : 6.5,
        vertical: isInteractive ? 6 : 2,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.70)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: isInteractive ? 14 : 11, color: color),
          SizedBox(width: isInteractive ? 4 : 3),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isInteractive ? 12.5 : 10.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PowerToughnessShield extends StatelessWidget {
  const _PowerToughnessShield({
    required this.label,
    required this.baseLabel,
    required this.isBuffed,
    required this.isDebuffed,
    required this.compact,
    required this.hero,
  });

  final String label;
  final String baseLabel;
  final bool isBuffed;
  final bool isDebuffed;
  final bool compact;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final highlight = isBuffed
        ? AppTheme.buffEmerald
        : isDebuffed
            ? AppTheme.dangerCrimson
            : Colors.white;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: hero ? 16 : (compact ? 10 : 13),
        vertical: hero ? 7 : (compact ? 4.5 : 5.5),
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlight.withValues(
            alpha: isBuffed || isDebuffed ? 0.85 : 0.55,
          ),
          width: 1.6,
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: hero ? 27 : (compact ? 18.5 : 22.5),
                fontWeight: FontWeight.w900,
                height: 1.05,
                color: highlight,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (!compact && (isBuffed || isDebuffed)) ...[
              const SizedBox(width: 6),
              Text(
                '($baseLabel)',
                style: TextStyle(
                  fontSize: hero ? 12 : 10.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.70),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.color,
    required this.compact,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final Color color;
  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 4 : 8,
            vertical: compact ? 7 : 9,
          ),
          minimumSize: Size(0, compact ? 34 : 38),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: Colors.black.withValues(alpha: 0.58),
          side: BorderSide(color: color.withValues(alpha: 0.60)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: compact ? 13 : 16, color: color),
              const SizedBox(width: 3),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: compact ? 11.5 : 13,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactSecondaryButton extends StatelessWidget {
  const _CompactSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.borderColor,
    this.compact = false,
  });

  final String label;
  final VoidCallback onPressed;
  final Color? borderColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final effectiveBorderColor = borderColor ?? Colors.white;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 6 : 10,
          vertical: compact ? 7 : 9,
        ),
        minimumSize: Size(0, compact ? 34 : 38),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: Colors.black.withValues(alpha: 0.56),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(
            color: effectiveBorderColor.withValues(
              alpha: borderColor != null ? 0.55 : 0.22,
            ),
          ),
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontSize: compact ? 11.5 : 12.5,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _DeltaPopupBadge extends StatelessWidget {
  const _DeltaPopupBadge({
    required this.countDelta,
    required this.counterDelta,
  });

  final int countDelta;
  final int counterDelta;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[];
    if (countDelta != 0) {
      parts.add(countDelta > 0 ? '+$countDelta' : '$countDelta');
    }
    if (counterDelta != 0) {
      parts.add(
        counterDelta > 0
            ? '+$counterDelta/+$counterDelta'
            : '$counterDelta/$counterDelta',
      );
    }
    final isNegative =
        (countDelta < 0 && counterDelta <= 0) || (counterDelta < 0 && countDelta <= 0);
    final badgeColor = isNegative ? AppTheme.dangerCrimson : AppTheme.buffEmerald;

    return AnimatedScale(
      scale: 1.0,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutBack,
      child: Container(
        key: const ValueKey('token-delta-popup'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: badgeColor, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: badgeColor.withValues(alpha: 0.45),
              blurRadius: 10,
            ),
          ],
        ),
        child: Text(
          parts.join(' · '),
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w900,
            color: badgeColor,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

String _formatCompactQuantity(int value) {
  if (value >= 1000000) {
    final m = (value / 1000000).toStringAsFixed(1);
    return '${m.endsWith('.0') ? m.substring(0, m.length - 2) : m}M';
  }
  if (value >= 10000) {
    final k = (value / 1000).toStringAsFixed(1);
    return '${k.endsWith('.0') ? k.substring(0, k.length - 2) : k}K';
  }
  return '$value';
}

Future<void> _showQuickQuantityDialog(
  BuildContext context, {
  required TokenGroup group,
  required void Function(BoardCommand command) onDispatch,
}) async {
  HapticFeedback.mediumImpact();
  final customController = TextEditingController();

  void addAmount(int amount) {
    if (amount > 0) {
      final safeAmount = amount.clamp(1, kMaxTokenStackCount);
      onDispatch(
        CreateTokensCommand(
          name: group.name,
          count: safeAmount,
          isCreature: group.isCreature,
          basePower: group.basePower,
          baseToughness: group.baseToughness,
          colors: group.colors,
          keywords: group.keywords,
          plusOneCounters: group.plusOneCounters,
          isTapped: group.isTapped,
        ),
      );
    } else if (amount < 0) {
      onDispatch(
        RemoveTokensCommand(
          groupId: group.id,
          count: amount.abs(),
        ),
      );
    }
  }

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        'Quick Adjust: ${group.name} (×${group.count})',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final delta in const [5, 10, 25])
                FilledButton.tonal(
                  onPressed: () {
                    addAmount(delta);
                    Navigator.of(ctx).pop();
                  },
                  child: Text('+$delta'),
                ),
              FilledButton.tonal(
                onPressed: () {
                  final doubledDelta =
                      group.count.clamp(0, kMaxTokenStackCount - group.count);
                  if (doubledDelta > 0) {
                    addAmount(doubledDelta);
                  }
                  Navigator.of(ctx).pop();
                },
                child: const Text('×2'),
              ),
              OutlinedButton(
                onPressed: () {
                  addAmount(-5);
                  Navigator.of(ctx).pop();
                },
                child: const Text('-5'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: customController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: const InputDecoration(
              labelText: 'Add custom quantity (max 999,999)',
              isDense: true,
            ),
            onSubmitted: (raw) {
              final val = int.tryParse(raw.trim());
              if (val != null && val > 0) {
                addAmount(val);
              }
              Navigator.of(ctx).pop();
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: () {
            final val = int.tryParse(customController.text.trim());
            if (val != null && val > 0) {
              addAmount(val);
            }
            Navigator.of(ctx).pop();
          },
          child: const Text('Apply'),
        ),
      ],
    ),
  );
}
