import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/commands/board_command.dart';
import '../../domain/models/card_finish.dart';
import '../../domain/models/token_group.dart';
import 'holo_card_overlay.dart';

/// Modal bottom sheet triggered by holding (long pressing) a token card,
/// allowing the user to choose card cosmetics (Matte, Prismatic Foil, Gilded Gold).
class TokenCosmeticsSheet extends ConsumerStatefulWidget {
  const TokenCosmeticsSheet({
    super.key,
    required this.group,
    required this.onDispatch,
  });

  final TokenGroup group;
  final void Function(BoardCommand command) onDispatch;

  static Future<void> show(
    BuildContext context, {
    required TokenGroup group,
    required void Function(BoardCommand command) onDispatch,
  }) {
    HapticFeedback.heavyImpact();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => TokenCosmeticsSheet(
        group: group,
        onDispatch: onDispatch,
      ),
    );
  }

  @override
  ConsumerState<TokenCosmeticsSheet> createState() =>
      _TokenCosmeticsSheetState();
}

class _TokenCosmeticsSheetState extends ConsumerState<TokenCosmeticsSheet> {
  late int _targetCount;
  late CardFinish _selectedFinish;

  @override
  void initState() {
    super.initState();
    _targetCount = widget.group.count;
    _selectedFinish = widget.group.finish ?? CardFinish.matte;
  }

  void _applyFinish(CardFinish finish) {
    HapticFeedback.mediumImpact();
    widget.onDispatch(
      UpdateTokenGroupCommand(
        groupId: widget.group.id,
        count: _targetCount,
        finish: finish,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final total = group.count;
    final accent = AppTheme.accentForColors(group.colors);

    return Container(
      constraints: const BoxConstraints(maxWidth: 580),
      margin: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 24,
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF181B1E),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: accent.withValues(alpha: 0.7),
          width: 1.5,
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Grab handle
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Title Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.accentGold.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.auto_awesome,
                      color: AppTheme.accentGold,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${group.name} Cosmetics',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Hold menu: Select card finish and holographic effect',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.70),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Quantity Selector (if stack has multiple tokens)
              if (total > 1) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'APPLY TO TOKENS',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Text(
                      _targetCount == total
                          ? 'All $total tokens'
                          : '$_targetCount of $total tokens (will split stack)',
                      style: TextStyle(
                        color: _targetCount == total
                            ? AppTheme.accentGold
                            : Colors.cyanAccent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Slider(
                  value: _targetCount.toDouble(),
                  min: 1,
                  max: total.toDouble(),
                  divisions: total - 1,
                  activeColor: accent,
                  label: '$_targetCount',
                  onChanged: (val) {
                    setState(() => _targetCount = val.round());
                  },
                ),
                const SizedBox(height: 10),
              ],

              const Text(
                'CHOOSE FINISH',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 10),

              // 1. Matte Standard
              _CosmeticCardOption(
                title: 'Matte Cardboard',
                subtitle: 'Traditional non-foil MTG printed cardboard',
                icon: Icons.layers_clear_rounded,
                accentColor: Colors.white70,
                isSelected: _selectedFinish == CardFinish.matte,
                finish: CardFinish.matte,
                onTap: () {
                  setState(() => _selectedFinish = CardFinish.matte);
                  _applyFinish(CardFinish.matte);
                },
              ),
              const SizedBox(height: 10),

              // 2. Prismatic Foil
              _CosmeticCardOption(
                title: '🌈 Prismatic Holographic Foil',
                subtitle:
                    'Vibrant rainbow iridescent sheen with dynamic tilting light sweep',
                icon: Icons.auto_awesome,
                accentColor: Colors.cyanAccent,
                isSelected: _selectedFinish == CardFinish.prismaticFoil,
                finish: CardFinish.prismaticFoil,
                onTap: () {
                  setState(() => _selectedFinish = CardFinish.prismaticFoil);
                  _applyFinish(CardFinish.prismaticFoil);
                },
              ),
              const SizedBox(height: 10),

              // 3. Gilded Gold
              _CosmeticCardOption(
                title: '✨ BSB Gilded Gold',
                subtitle:
                    'Rich warm metallic gold foil with razor-sharp specular glints',
                icon: Icons.workspace_premium,
                accentColor: AppTheme.accentGold,
                isSelected: _selectedFinish == CardFinish.gildedGold,
                finish: CardFinish.gildedGold,
                onTap: () {
                  setState(() => _selectedFinish = CardFinish.gildedGold);
                  _applyFinish(CardFinish.gildedGold);
                },
              ),
              const SizedBox(height: 16),

              // Cancel button
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CosmeticCardOption extends StatelessWidget {
  const _CosmeticCardOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.isSelected,
    required this.finish,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final bool isSelected;
  final CardFinish finish;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? accentColor.withValues(alpha: 0.16)
                : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? accentColor : Colors.white12,
              width: isSelected ? 2.0 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: accentColor.withValues(alpha: 0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              if (finish != CardFinish.matte)
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.55,
                    child: HoloCardOverlay(finish: finish, borderRadius: 14),
                  ),
                ),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: accentColor.withValues(alpha: 0.5),
                        width: 1.2,
                      ),
                    ),
                    child: Icon(icon, color: accentColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: isSelected
                                ? FontWeight.w900
                                : FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.65),
                            fontSize: 11.5,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isSelected)
                    Icon(
                      Icons.check_circle_rounded,
                      color: accentColor,
                      size: 22,
                    )
                  else
                    Icon(
                      Icons.radio_button_unchecked_rounded,
                      color: Colors.white30,
                      size: 20,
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
