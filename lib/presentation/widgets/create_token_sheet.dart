import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/app_settings_notifier.dart';
import '../../application/token_enhancers_notifier.dart';
import '../../core/features/app_features.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/commands/board_command.dart';
import '../../domain/models/token_group.dart';

const List<String> _commonKeywords = [
  'Flying',
  'Hexproof',
  'Vigilance',
  'Haste',
  'Trample',
  'Lifelink',
  'Deathtouch',
  'First Strike',
  'Menace',
  'Indestructible',
];

/// Modal bottom sheet for creating custom or preloaded deck token stacks manually.
class CreateTokenSheet extends ConsumerStatefulWidget {
  const CreateTokenSheet({
    super.key,
    required this.onCreate,
  });

  final void Function(CreateTokensCommand command) onCreate;

  @override
  ConsumerState<CreateTokenSheet> createState() => _CreateTokenSheetState();
}

class _CreateTokenSheetState extends ConsumerState<CreateTokenSheet> {
  final TextEditingController _nameController =
      TextEditingController(text: 'Soldier');
  final TextEditingController _customKeywordController =
      TextEditingController();

  bool _isCreature = true;
  int _count = 1;
  int _basePower = 1;
  int _baseToughness = 1;
  int _plusOneCounters = 0;
  bool _startsTapped = false;
  bool _noSummoningSickness = false;
  final Set<MtgColor> _selectedColors = {MtgColor.white};
  final List<String> _selectedKeywords = [];

  @override
  void dispose() {
    _nameController.dispose();
    _customKeywordController.dispose();
    super.dispose();
  }

  void _applyPreset(TokenPresetItem preset) {
    setState(() {
      _nameController.text = preset.name;
      _isCreature = preset.isCreature;
      _basePower = preset.power;
      _baseToughness = preset.toughness;
      _plusOneCounters = preset.plusOneCounters;
      _selectedColors
        ..clear()
        ..addAll(preset.colors);
      _selectedKeywords
        ..clear()
        ..addAll(preset.keywords);
    });
  }

  Future<void> _promptNewDeckConfig() async {
    final controller = TextEditingController();
    final createdName = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final canCreate = controller.text.trim().isNotEmpty;
          return AlertDialog(
            title: const Text('New Deck Token Config'),
            content: TextField(
              controller: controller,
              autofocus: true,
              maxLength: 40,
              decoration: const InputDecoration(
                labelText: 'Deck Name (e.g. Chatterfang, Korvold)',
                counterText: '',
              ),
              onChanged: (_) => setDialogState(() {}),
              onSubmitted: (v) {
                if (v.trim().isNotEmpty) {
                  Navigator.of(ctx).pop(v);
                }
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed:
                    canCreate ? () => Navigator.of(ctx).pop(controller.text) : null,
                child: const Text('Create'),
              ),
            ],
          );
        },
      ),
    );

    if (createdName != null && createdName.trim().isNotEmpty) {
      ref.read(appSettingsProvider.notifier).createDeckConfig(createdName);
    }
  }

  void _saveCurrentToActiveDeck() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final settings = ref.read(appSettingsProvider);
    final preset = TokenPresetItem(
      name: name,
      isCreature: _isCreature,
      power: _basePower,
      toughness: _baseToughness,
      colors: _selectedColors.toList(),
      keywords: List<String>.of(_selectedKeywords),
      plusOneCounters: _plusOneCounters,
    );

    ref
        .read(appSettingsProvider.notifier)
        .addPresetToConfig(settings.activeDeckConfigId, preset);

    final updatedDeckName =
        ref.read(appSettingsProvider).activeDeckConfig.name;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Saved "${preset.chipLabel}" to $updatedDeckName'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _toggleKeyword(String keyword) {
    setState(() {
      final existingIdx = _selectedKeywords.indexWhere(
        (k) => k.toLowerCase() == keyword.toLowerCase(),
      );
      if (existingIdx >= 0) {
        _selectedKeywords.removeAt(existingIdx);
      } else {
        _selectedKeywords.add(keyword);
      }
    });
  }

  void _addCustomKeyword() {
    final text = _customKeywordController.text.trim();
    if (text.isEmpty) return;
    _customKeywordController.clear();
    final exists = _selectedKeywords.any(
      (k) => k.toLowerCase() == text.toLowerCase(),
    );
    if (!exists) {
      setState(() => _selectedKeywords.add(text));
    }
  }

  void _toggleColor(MtgColor color) {
    setState(() {
      if (color == MtgColor.colorless) {
        _selectedColors
          ..clear()
          ..add(MtgColor.colorless);
        return;
      }
      _selectedColors.remove(MtgColor.colorless);
      if (_selectedColors.contains(color)) {
        _selectedColors.remove(color);
        if (_selectedColors.isEmpty) {
          _selectedColors.add(MtgColor.colorless);
        }
      } else {
        _selectedColors.add(color);
      }
    });
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    widget.onCreate(
      CreateTokensCommand(
        name: name,
        count: _count,
        isCreature: _isCreature,
        basePower: _basePower,
        baseToughness: _baseToughness,
        colors: _selectedColors.toList(),
        keywords: List<String>.of(_selectedKeywords),
        plusOneCounters: _plusOneCounters,
        isTapped: _startsTapped,
        hasSummoningSickness: _noSummoningSickness ? false : null,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final enhancers = ref.watch(tokenEnhancersProvider);
    final multiplier =
        AppFeatures.enableTokenEnhancers ? enhancers.effectiveMultiplier : 1;
    final activeDeck = settings.activeDeckConfig;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final elevatedBg =
        isDark ? AppTheme.surfaceElevated : const Color(0xFFE7ECF4);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        14,
        18,
        12 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: onSurface.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Create Tokens',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: onSurface,
                    ),
                  ),
                ),
                if (AppFeatures.enableDeckSaving)
                  TextButton.icon(
                    key: const ValueKey('save-preset-to-deck'),
                    onPressed: _saveCurrentToActiveDeck,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    icon: const Icon(Icons.bookmark_add_outlined, size: 16),
                    label: const Text(
                      'Save to Deck',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),

            if (AppFeatures.enableDeckSaving) ...[
              // Deck Config Switcher ("Default", "Artifacts & Clues", custom decks...)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  children: [
                    for (final config in settings.deckConfigs)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          key: ValueKey('deck-config-chip-${config.id}'),
                          label: Text(
                            config.name,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          selected: config.id == activeDeck.id,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => ref
                              .read(appSettingsProvider.notifier)
                              .selectDeckConfig(config.id),
                        ),
                      ),
                    ActionChip(
                      key: const ValueKey('new-deck-config-chip'),
                      avatar: const Icon(Icons.add_rounded, size: 15),
                      label: const Text(
                        'New Deck',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: _promptNewDeckConfig,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],

            if (AppFeatures.enableTokenEnhancers && multiplier > 1) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.accentGold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.accentGold.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.bolt_rounded,
                        size: 16, color: AppTheme.accentGold),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${multiplier}x Multiplier Active (${enhancers.summaryLabel}): spawning creates $multiplier!',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.accentGold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Preloaded Deck Token Buttons (Tap name to load form, tap +1 to quick-spawn!)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: activeDeck.presets.map((preset) {
                return _PreloadedTokenPill(
                  preset: preset,
                  spawnCount: multiplier,
                  backgroundColor: elevatedBg,
                  textColor: onSurface,
                  onSelectForForm: () => _applyPreset(preset),
                  onQuickSpawnOne: () => widget.onCreate(
                    preset.toCreateCommand(
                      count: 1,
                      isTapped: _startsTapped,
                      hasSummoningSickness:
                          _noSummoningSickness ? false : null,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('manual-token-name'),
              controller: _nameController,
              maxLength: 50,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Token Name',
                counterText: '',
                filled: true,
                fillColor: elevatedBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _NumberStepper(
                    label: 'Quantity',
                    value: _count,
                    minValue: 1,
                    backgroundColor: elevatedBg,
                    textColor: onSurface,
                    onChanged: (v) => setState(() => _count = v),
                    quickAddFive: () => setState(() => _count += 5),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _NumberStepper(
                    label: '+1/+1 Counters',
                    value: _plusOneCounters,
                    minValue: 0,
                    backgroundColor: elevatedBg,
                    textColor: onSurface,
                    onChanged: (v) => setState(() => _plusOneCounters = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilterChip(
                  label: const Text('Creature (P/T)'),
                  selected: _isCreature,
                  visualDensity: VisualDensity.compact,
                  onSelected: (v) => setState(() => _isCreature = v),
                ),
                FilterChip(
                  label: const Text('Enters Tapped'),
                  selected: _startsTapped,
                  visualDensity: VisualDensity.compact,
                  onSelected: (v) => setState(() => _startsTapped = v),
                ),
                if (_isCreature)
                  FilterChip(
                    key: const ValueKey('no-summoning-sickness-chip'),
                    label: const Text('No Summoning Sickness'),
                    selected: _noSummoningSickness,
                    visualDensity: VisualDensity.compact,
                    onSelected: (v) =>
                        setState(() => _noSummoningSickness = v),
                  ),
              ],
            ),
            if (_isCreature) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _NumberStepper(
                      label: 'Base Power',
                      value: _basePower,
                      minValue: 0,
                      backgroundColor: elevatedBg,
                      textColor: onSurface,
                      onChanged: (v) => setState(() => _basePower = v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _NumberStepper(
                      label: 'Base Toughness',
                      value: _baseToughness,
                      minValue: 1,
                      backgroundColor: elevatedBg,
                      textColor: onSurface,
                      onChanged: (v) => setState(() => _baseToughness = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Keyword Abilities',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: onSurface.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: {
                  ..._commonKeywords,
                  ..._selectedKeywords,
                }.map((kw) {
                  final selected = _selectedKeywords.any(
                    (s) => s.toLowerCase() == kw.toLowerCase(),
                  );
                  return FilterChip(
                    label: Text(kw, style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    onSelected: (_) => _toggleKeyword(kw),
                    visualDensity: VisualDensity.compact,
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customKeywordController,
                      maxLength: 50,
                      onSubmitted: (_) => _addCustomKeyword(),
                      decoration: InputDecoration(
                        hintText: 'Add custom ability (e.g. Ward 2)',
                        counterText: '',
                        isDense: true,
                        filled: true,
                        fillColor: elevatedBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _addCustomKeyword,
                    child: const Text('Add'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: MtgColor.values.map((color) {
                final selected = _selectedColors.contains(color);
                return FilterChip(
                  label: Text('${color.code} · ${color.label}'),
                  selected: selected,
                  onSelected: (_) => _toggleColor(color),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          SafeArea(
            top: false,
            child: FilledButton.icon(
              key: const ValueKey('confirm-create-token'),
              onPressed: _submit,
              icon: const Icon(Icons.add_circle_outline_rounded),
              label: Text(
                'Create $_count× ${_nameController.text.trim().isEmpty ? 'Token' : _nameController.text.trim()}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.accentGold,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreloadedTokenPill extends StatelessWidget {
  const _PreloadedTokenPill({
    required this.preset,
    required this.backgroundColor,
    required this.textColor,
    required this.onSelectForForm,
    required this.onQuickSpawnOne,
    this.spawnCount = 1,
  });

  final TokenPresetItem preset;
  final Color backgroundColor;
  final Color textColor;
  final VoidCallback onSelectForForm;
  final VoidCallback onQuickSpawnOne;
  final int spawnCount;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onSelectForForm,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
              child: Text(
                preset.chipLabel,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ),
          ),
          Container(
            width: 1,
            height: 18,
            color: textColor.withValues(alpha: 0.14),
          ),
          Tooltip(
            message: 'Quick-spawn $spawnCount ${preset.name}',
            child: InkWell(
              onTap: onQuickSpawnOne,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                child: Text(
                  '+$spawnCount',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppTheme.accentGold
                        : const Color(0xFFB45309),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NumberStepper extends StatelessWidget {
  const _NumberStepper({
    required this.label,
    required this.value,
    required this.minValue,
    required this.backgroundColor,
    required this.textColor,
    required this.onChanged,
    this.quickAddFive,
  });

  final String label;
  final int value;
  final int minValue;
  final Color backgroundColor;
  final Color textColor;
  final ValueChanged<int> onChanged;
  final VoidCallback? quickAddFive;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: textColor.withValues(alpha: 0.7),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (quickAddFive != null)
                InkWell(
                  onTap: quickAddFive,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      '+5',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.accentGold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                iconSize: 22,
                onPressed: value > minValue ? () => onChanged(value - 1) : null,
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$value',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: textColor,
                    ),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                iconSize: 22,
                onPressed: () => onChanged(value + 1),
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
