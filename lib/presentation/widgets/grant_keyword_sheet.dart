import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/features/app_features.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/commands/board_command.dart';
import '../../domain/models/card_finish.dart';
import '../../domain/models/token_group.dart';

const List<String> kCommonMtgKeywords = [
  'Shield Counter',
  'Flying',
  'Hexproof',
  'Deathtouch',
  'Lifelink',
  'Trample',
  'Vigilance',
  'Haste',
  'First Strike',
  'Double Strike',
  'Indestructible',
  'Menace',
  'Ward {2}',
  'Reach',
  'Stun Counter',
  'Finality Counter',
];

/// Animated bottom sheet triggered by swiping on a token card, allowing the
/// user to assign keywords and set a per-token holographic finish.
class GrantKeywordSheet extends ConsumerStatefulWidget {
  const GrantKeywordSheet({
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
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => GrantKeywordSheet(
        group: group,
        onDispatch: onDispatch,
      ),
    );
  }

  @override
  ConsumerState<GrantKeywordSheet> createState() => _GrantKeywordSheetState();
}

class _GrantKeywordSheetState extends ConsumerState<GrantKeywordSheet> {
  late int _targetCount;
  late final Set<String> _selectedKeywords;
  late CardFinish? _selectedFinish;
  final TextEditingController _customKeywordController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    _targetCount = widget.group.count;
    _selectedKeywords = Set<String>.from(widget.group.keywords);
    _selectedFinish = widget.group.finish ?? CardFinish.matte;
  }

  @override
  void dispose() {
    _customKeywordController.dispose();
    super.dispose();
  }

  void _addCustomKeyword() {
    final text = _customKeywordController.text.trim();
    if (text.isNotEmpty) {
      setState(() {
        _selectedKeywords.add(text);
        _customKeywordController.clear();
      });
    }
  }

  void _applyChanges() {
    final finishToApply = _selectedFinish;

    widget.onDispatch(
      UpdateTokenGroupCommand(
        groupId: widget.group.id,
        count: _targetCount,
        setKeywords: _selectedKeywords.toList(),
        finish: finishToApply,
        clearFinish: finishToApply == null,
      ),
    );

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final total = group.count;
    final accent = AppTheme.accentForColors(group.colors);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final onSurface = colorScheme.onSurface;
    final onSurfaceMuted = onSurface.withValues(alpha: 0.65);
    final surface = isDark ? const Color(0xFF181B1E) : Colors.white;

    return Container(
      constraints: const BoxConstraints(maxWidth: 620),
      margin: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 24,
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: isDark ? accent.withValues(alpha: 0.7) : accent.withValues(alpha: 0.5),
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
                    color: isDark ? Colors.white24 : Colors.black12,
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
                      color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.auto_awesome, color: accent, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${group.name} Token Stack',
                          style: TextStyle(
                            color: onSurface,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          group.isCreature
                              ? '${group.powerToughnessLabel} Creature • ${group.count} on battlefield'
                              : 'Utility Token • ${group.count} on battlefield',
                          style: TextStyle(
                            color: onSurfaceMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 1. Target Token Quantity Selector
              if (total > 1) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'APPLY TO HOW MANY TOKENS?',
                      style: TextStyle(
                        color: onSurfaceMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Text(
                      '$_targetCount of $total',
                      style: TextStyle(
                        color: onSurface,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    ChoiceChip(
                      label: Text('All $total Tokens'),
                      selected: _targetCount == total,
                      selectedColor: accent,
                      labelStyle: TextStyle(
                        color: _targetCount == total ? Colors.black : onSurface,
                        fontWeight: _targetCount == total
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                      onSelected: (val) {
                        if (val) setState(() => _targetCount = total);
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('1 Token Only'),
                      selected: _targetCount == 1,
                      selectedColor: accent,
                      labelStyle: TextStyle(
                        color: _targetCount == 1 ? Colors.black : onSurface,
                        fontWeight: _targetCount == 1
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                      onSelected: (val) {
                        if (val) setState(() => _targetCount = 1);
                      },
                    ),
                    const Spacer(),
                    IconButton.filledTonal(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.remove, size: 18),
                      onPressed: _targetCount > 1
                          ? () => setState(() => _targetCount--)
                          : null,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        '$_targetCount',
                        style: TextStyle(
                          color: onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.add, size: 18),
                      onPressed: _targetCount < total
                          ? () => setState(() => _targetCount++)
                          : null,
                    ),
                  ],
                ),
                if (_targetCount < total)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Applying changes to $_targetCount of $total tokens will split this stack into a new card.',
                      style: TextStyle(
                        color: isDark ? Colors.amberAccent : const Color(0xFFB45309),
                        fontSize: 11,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
              ],

              // 2. Per-Token Card Cosmetic / Skin (Staged for future update)
              if (AppFeatures.enableHoloCosmetics) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'CARD FINISH & FOIL SKIN (THIS STACK)',
                      style: TextStyle(
                        color: onSurfaceMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    if (_selectedFinish != null)
                      TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => setState(() => _selectedFinish = null),
                        child: const Text('Use Global Setting',
                            style: TextStyle(fontSize: 11)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _FinishSelectTile(
                        label: 'Matte',
                        isSelected: _selectedFinish == CardFinish.matte,
                        isLocked: false,
                        onTap: () =>
                            setState(() => _selectedFinish = CardFinish.matte),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _FinishSelectTile(
                        label: '🌈 Prismatic',
                        isSelected: _selectedFinish == CardFinish.prismaticFoil,
                        isLocked: false,
                        accentColor: Colors.cyanAccent,
                        onTap: () => setState(
                            () => _selectedFinish = CardFinish.prismaticFoil),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _FinishSelectTile(
                        label: '✨ Gold Foil',
                        isSelected: _selectedFinish == CardFinish.gildedGold,
                        isLocked: false,
                        accentColor: AppTheme.accentGold,
                        onTap: () => setState(
                            () => _selectedFinish = CardFinish.gildedGold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
              ],

              // 3. Grant Keywords & Abilities
              Text(
                'GRANT MTG KEYWORDS & ABILITIES',
                style: TextStyle(
                  color: onSurfaceMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 10),

              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: kCommonMtgKeywords.map((kw) {
                  final isSelected = _selectedKeywords.contains(kw);
                  return FilterChip(
                    label: Text(kw),
                    selected: isSelected,
                    checkmarkColor: isSelected ? Colors.black : null,
                    selectedColor: accent,
                    backgroundColor: isDark
                        ? const Color(0xFF262A30)
                        : const Color(0xFFE2E8F0),
                    side: BorderSide(
                      color: isSelected
                          ? accent
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.14)
                              : Colors.black.withValues(alpha: 0.10)),
                    ),
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.black : onSurface,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w600,
                      fontSize: 12.5,
                    ),
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          _selectedKeywords.add(kw);
                        } else {
                          _selectedKeywords.remove(kw);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),

              // Custom Keyword Input
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customKeywordController,
                      style: TextStyle(color: onSurface),
                      decoration: InputDecoration(
                        hintText: 'Custom ability (e.g. Cascade, Ward {1})',
                        hintStyle: TextStyle(color: onSurfaceMuted),
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF22262B)
                            : const Color(0xFFF1F5F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: isDark ? Colors.white12 : Colors.black12,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: isDark ? Colors.white12 : Colors.black12,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: accent, width: 1.5),
                        ),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      onSubmitted: (_) => _addCustomKeyword(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.black,
                    ),
                    tooltip: 'Add ability',
                    icon: const Icon(Icons.add, size: 20),
                    onPressed: _addCustomKeyword,
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: _applyChanges,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(
                        _targetCount == total
                            ? 'Apply to All ($total)'
                            : 'Apply & Split ($_targetCount)',
                        style: const TextStyle(fontWeight: FontWeight.bold),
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

class _FinishSelectTile extends StatelessWidget {
  const _FinishSelectTile({
    required this.label,
    required this.isSelected,
    required this.isLocked,
    required this.onTap,
    this.accentColor = Colors.white,
  });

  final String label;
  final bool isSelected;
  final bool isLocked;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final onSurface = colorScheme.onSurface;
    final surfaceElevated = isDark ? const Color(0xFF22262B) : const Color(0xFFE2E8F0);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? accentColor.withValues(alpha: 0.15)
                : surfaceElevated,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? accentColor
                  : (isDark ? Colors.white24 : Colors.black12),
              width: isSelected ? 1.8 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isLocked)
                const Padding(
                  padding: EdgeInsets.only(right: 3),
                  child: Icon(Icons.lock_rounded, size: 10, color: Colors.amber),
                ),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected
                        ? (isDark ? Colors.white : onSurface)
                        : onSurface.withValues(alpha: 0.75),
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
