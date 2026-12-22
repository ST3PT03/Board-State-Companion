import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/app_settings_notifier.dart';
import '../application/board_notifier.dart';
import '../application/commander_hud_notifier.dart';
import '../core/features/app_features.dart';
import '../core/theme/app_theme.dart';
import '../domain/models/card_finish.dart';
import '../domain/models/player_counter_type.dart';
import '../services/audio/sound_effect_service.dart';
import '../services/scryfall/scryfall_art_service.dart';
import 'widgets/legal_and_privacy_sheet.dart';
import 'widgets/playmat_theme_widgets.dart';
import 'widgets/supporter_pass_dialog.dart';

/// App Settings page for Light/Dark mode, Tabletop Sound Effects, Holographic
/// Card Skins, and managing custom Deck Token Configurations.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _promptNewDeckConfig(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final settings = ref.read(appSettingsProvider);
    if (!settings.canCreateMoreDecks) {
      await SupporterPassDialog.show(context, sourceReason: 'decks_limit');
      return;
    }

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
                onPressed: canCreate
                    ? () => Navigator.of(ctx).pop(controller.text)
                    : null,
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

  Future<void> _promptNewVoiceAlias(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final misheardController = TextEditingController();
    final targetController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final canSave = misheardController.text.trim().isNotEmpty &&
              targetController.text.trim().isNotEmpty;
          return AlertDialog(
            title: const Text('Add Voice Alias'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const ValueKey('voice-alias-misheard-input'),
                  controller: misheardController,
                  autofocus: true,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: 'Mic hears (e.g. myrtle, norfolk)',
                    counterText: '',
                  ),
                  onChanged: (_) => setDialogState(() {}),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('voice-alias-target-input'),
                  controller: targetController,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: 'Maps to token (e.g. Merfolk)',
                    counterText: '',
                  ),
                  onChanged: (_) => setDialogState(() {}),
                  onSubmitted: (_) {
                    if (canSave) {
                      Navigator.of(ctx).pop(true);
                    }
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                key: const ValueKey('voice-alias-save-button'),
                onPressed: canSave ? () => Navigator.of(ctx).pop(true) : null,
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true) {
      ref.read(appSettingsProvider.notifier).setCustomVoiceAlias(
            misheardController.text,
            targetController.text,
          );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);
    final audio = ref.read(soundEffectServiceProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final isSupporter = settings.isSupporter;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppFeatures.enableDeckSaving ? 'Settings & Deck Configs' : 'Settings',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // 0. Optional Supporter Tier Banner (Staged until Play Billing is wired)
              if (AppFeatures.enableSupporterTipJar) ...[
                _SupporterStatusBanner(
                  isSupporter: isSupporter,
                  onOpenSupporterPass: () => SupporterPassDialog.show(context),
                ),
                const SizedBox(height: 14),
              ],

              // 1. Appearance & Themes
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Appearance & Themes',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Choose your preferred tabletop theme.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (var i = 0; i < AppThemePalette.values.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        _ThemePaletteCard(
                          key: ValueKey(
                            'theme-palette-${AppThemePalette.values[i].id}',
                          ),
                          palette: AppThemePalette.values[i],
                          isSelected:
                              settings.themePalette == AppThemePalette.values[i],
                          onTap: () => notifier.setThemePalette(
                            AppThemePalette.values[i],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // 2. Card Skins & Holographic Foil (Packaged for upcoming update)
              if (AppFeatures.enableHoloCosmetics) ...[
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Text(
                                'Card Skin & Foil Finish',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    AppTheme.accentGold.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: AppTheme.accentGold,
                                  width: 1,
                                ),
                              ),
                              child: const Text(
                                'FREE FEATURE',
                                style: TextStyle(
                                  color: AppTheme.accentGold,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Choose the visual finish for tokens on your battlefield. '
                          'Holographic effects sweep animated light across card art.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colorScheme.onSurface.withValues(alpha: 0.7),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _FinishOptionTile(
                                title: 'Matte Tabletop',
                                subtitle: 'Standard clean',
                                isSelected:
                                    settings.cardFinish == CardFinish.matte,
                                isLocked: false,
                                onTap: () =>
                                    notifier.setCardFinish(CardFinish.matte),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _FinishOptionTile(
                                title: 'Prismatic Foil',
                                subtitle: 'Rainbow sweep',
                                isSelected: settings.cardFinish ==
                                    CardFinish.prismaticFoil,
                                isLocked: false,
                                lockedIcon: Icons.auto_awesome,
                                accentColor: Colors.cyanAccent,
                                onTap: () => notifier
                                    .setCardFinish(CardFinish.prismaticFoil),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _FinishOptionTile(
                                title: 'Gilded Gold',
                                subtitle: 'BSB metallic shine',
                                isSelected: settings.cardFinish ==
                                    CardFinish.gildedGold,
                                isLocked: false,
                                lockedIcon: Icons.workspace_premium,
                                accentColor: AppTheme.accentGold,
                                onTap: () => notifier
                                    .setCardFinish(CardFinish.gildedGold),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 14),

              // 3. Tabletop Experience (Sound, Haptics & Keep Screen Awake)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        key: const ValueKey('keep-screen-awake-toggle'),
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Keep Screen Awake',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: const Text(
                          'Prevent your device from sleeping while tracking tokens on the playmat.',
                        ),
                        value: settings.keepScreenAwake,
                        onChanged: notifier.setKeepScreenAwake,
                      ),
                      const Divider(height: 18),
                      SwitchListTile(
                        key: const ValueKey('animated-token-art-toggle'),
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Living Token Art & Particles',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: const Text(
                          'Gentle breathing motion and creature-themed particles (bubbles, embers, spores, motes).',
                        ),
                        value: settings.animatedTokenArt,
                        onChanged: notifier.setAnimatedTokenArt,
                      ),
                      const Divider(height: 18),
                      SwitchListTile(
                        key: const ValueKey('haptic-feedback-toggle'),
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Haptic Feedback',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: const Text(
                          'Subtle vibration when tapping tokens, creating stacks, or adjusting counters.',
                        ),
                        value: settings.hapticFeedbackEnabled,
                        onChanged: (enabled) {
                          notifier.setHapticFeedbackEnabled(enabled);
                          if (enabled) {
                            HapticFeedback.lightImpact();
                          }
                        },
                      ),
                      const Divider(height: 18),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Tabletop Sound Effects',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: const Text(
                          'Coin chimes on Treasure creation, crack shimmer on sacrifice, and buff cues.',
                        ),
                        value: settings.soundEffectsEnabled,
                        onChanged: notifier.setSoundEffectsEnabled,
                      ),
                      if (settings.soundEffectsEnabled) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            ActionChip(
                              avatar: const Icon(
                                Icons.volume_up_rounded,
                                size: 16,
                              ),
                              label: const Text('Test Treasure Chime'),
                              onPressed: () =>
                                  audio.play(BoardSound.treasureCreated),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.bolt_rounded, size: 16),
                              label: const Text('Test Sacrifice'),
                              onPressed: () =>
                                  audio.play(BoardSound.artifactSacrificed),
                            ),
                            ActionChip(
                              avatar: const Icon(
                                Icons.exposure_plus_1_rounded,
                                size: 16,
                              ),
                              label: const Text('Test +1/+1 Buff'),
                              onPressed: () =>
                                  audio.play(BoardSound.counterAdded),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Battlefield HUD, Player Counters & Shield Counter Shortcut
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Default Starting Life',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Used when starting or resetting a game in the Life HUD.',
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<int>(
                          key: const ValueKey('starting-life-selector'),
                          segments: const [
                            ButtonSegment(
                              value: 40,
                              label: Text('40 (EDH)'),
                            ),
                            ButtonSegment(
                              value: 30,
                              label: Text('30 (2HG)'),
                            ),
                            ButtonSegment(
                              value: 20,
                              label: Text('20 (60-Card)'),
                            ),
                          ],
                          selected: {settings.defaultStartingLife},
                          onSelectionChanged: (sel) {
                            final nextLife = sel.first;
                            notifier.setDefaultStartingLife(nextLife);
                            final hud = ref.read(commanderHudProvider);
                            if (hud.turn == 1 &&
                                const {20, 30, 40}.contains(hud.life)) {
                              ref
                                  .read(commanderHudProvider.notifier)
                                  .setLife(nextLife);
                            }
                          },
                        ),
                      ),
                      const Divider(height: 18),
                      SwitchListTile(
                        key: const ValueKey('track-summoning-sickness-toggle'),
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Track Summoning Sickness ("SICK" Tag)',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: const Text(
                          'Mark newly created creature tokens as summoning sick unless they have Haste. Turn off so new creatures enter ready.',
                        ),
                        value: settings.trackSummoningSickness,
                        onChanged: notifier.setTrackSummoningSickness,
                      ),
                      const Divider(height: 22),
                      const Text(
                        'Enabled Player Counters & Statuses',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Toggle which player-specific counters appear inside your expanded Commander HUD (Poison, Cmdr Tax, Energy, Rad, Experience, Storm, The Ring, Monarch, Initiative, City\'s Blessing).',
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final counter in PlayerCounterType.values)
                            FilterChip(
                              key: ValueKey('toggle-player-counter-${counter.id}'),
                              avatar: Icon(
                                counter.icon,
                                size: 15,
                                color: settings.enabledPlayerCounters
                                        .contains(counter)
                                    ? Colors.black
                                    : counter.color,
                              ),
                              label: Text(
                                counter.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: settings.enabledPlayerCounters
                                          .contains(counter)
                                      ? Colors.black
                                      : colorScheme.onSurface,
                                ),
                              ),
                              selected: settings.enabledPlayerCounters
                                  .contains(counter),
                              selectedColor: counter.color,
                              checkmarkColor: Colors.black,
                              visualDensity: VisualDensity.compact,
                              onSelected: (enabled) =>
                                  notifier.togglePlayerCounter(counter, enabled),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // 4. Preloaded Deck Token Configurations (Packaged for upcoming update)
              if (AppFeatures.enableDeckSaving) ...[
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Preloaded Deck Token Configs',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${settings.deckConfigs.length} Custom Decks (Free Unlimited)',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: colorScheme.onSurface
                                          .withValues(alpha: 0.6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton.tonalIcon(
                              key: const ValueKey('new-deck-config-button'),
                              onPressed: () =>
                                  _promptNewDeckConfig(context, ref),
                              icon: const Icon(
                                Icons.add_rounded,
                                size: 18,
                              ),
                              label: const Text('New Deck'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Choose which token preset buttons appear at the top of "+ Token". '
                          'You can save custom tokens into any deck right from the "+ Token" sheet.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colorScheme.onSurface.withValues(alpha: 0.7),
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (final deck in settings.deckConfigs) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: deck.id == settings.activeDeckConfigId
                                    ? colorScheme.primary
                                    : colorScheme.onSurface
                                        .withValues(alpha: 0.14),
                                width: deck.id == settings.activeDeckConfigId
                                    ? 1.8
                                    : 1.0,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    RadioGroup<String>(
                                      groupValue: settings.activeDeckConfigId,
                                      onChanged: (val) {
                                        if (val != null) {
                                          notifier.selectDeckConfig(val);
                                        }
                                      },
                                      child: Radio<String>(value: deck.id),
                                    ),
                                    Expanded(
                                      child: InkWell(
                                        onTap: () =>
                                            notifier.selectDeckConfig(deck.id),
                                        child: Text(
                                          deck.isBuiltIn
                                              ? '${deck.name} (Built-in)'
                                              : deck.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (!deck.isBuiltIn)
                                      IconButton(
                                        tooltip: 'Delete deck config',
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () =>
                                            notifier.deleteDeckConfig(deck.id),
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 19,
                                        ),
                                      ),
                                  ],
                                ),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (var i = 0;
                                        i < deck.presets.length;
                                        i++)
                                      InputChip(
                                        label: Text(
                                          deck.presets[i].chipLabel,
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        visualDensity: VisualDensity.compact,
                                        onDeleted: deck.isBuiltIn
                                            ? null
                                            : () => notifier.removePresetAt(
                                                  deck.id,
                                                  i,
                                                ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 14),

              // 4b. Custom Voice Command Aliases
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.record_voice_over_rounded,
                            size: 19,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Custom Voice Aliases',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            key: const ValueKey('add-voice-alias-button'),
                            onPressed: () => _promptNewVoiceAlias(context, ref),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Add'),
                          ),
                        ],
                      ),
                      Text(
                        'Map words your microphone mishears (e.g. "myrtle" → "Merfolk").',
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                      if (settings.customVoiceAliases.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final entry
                                in settings.customVoiceAliases.entries)
                              InputChip(
                                label: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 260),
                                  child: Text(
                                    '${entry.key} → ${entry.value}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                onDeleted: () => notifier
                                    .removeCustomVoiceAlias(entry.key),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 4c. Token Art & Set Variants (Offline Cache)
              _TokenArtCacheCard(),
              const SizedBox(height: 14),

              // 5. About, Legal, Privacy Policy & WotC Fan Content Notice
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 19,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Legal, Privacy & Fan Content Policy',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Board State Companion is an unofficial Fan Content app permitted under the Wizards of the Coast Fan Content Policy. '
                        '100% offline-first: no accounts, trackers, or personal data collection.',
                        style: TextStyle(
                          fontSize: 12.0,
                          height: 1.38,
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const ValueKey('open-legal-privacy-button'),
                          onPressed: () => LegalAndPrivacySheet.show(context),
                          icon: const Icon(Icons.policy_outlined, size: 18),
                          label: const Text(
                            'View Privacy Policy, Terms & WotC Notice',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      const Divider(height: 22),
                      Row(
                        children: [
                          Icon(
                            Icons.mail_outline_rounded,
                            size: 18,
                            color: colorScheme.onSurface.withValues(alpha: 0.7),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Support & Feedback',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'boardstatebuilders@gmail.com',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Copy support email',
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              Clipboard.setData(
                                const ClipboardData(
                                  text: 'boardstatebuilders@gmail.com',
                                ),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Support email copied'),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                            icon: const Icon(Icons.copy_rounded, size: 18),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const ValueKey('reset-settings-button'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.dangerCrimson,
                            side: BorderSide(
                              color: AppTheme.dangerCrimson
                                  .withValues(alpha: 0.45),
                            ),
                          ),
                          onPressed: () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Reset Settings?'),
                                content: const Text(
                                  'Restore theme, starting life, sound, haptics, and HUD preferences to their defaults?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.dangerCrimson,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: const Text('Reset'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed == true) {
                              notifier.resetToDefaults();
                              ref
                                  .read(commanderHudProvider.notifier)
                                  .resetGame(startingLifeOverride: 40);
                            }
                          },
                          icon: const Icon(Icons.restart_alt_rounded, size: 18),
                          label: const Text(
                            'Reset Settings to Defaults',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          'Board State Companion • v1.0.5',
                          key: const ValueKey('settings-app-version'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                    ],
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

class _ThemePaletteCard extends StatelessWidget {
  const _ThemePaletteCard({
    super.key,
    required this.palette,
    required this.isSelected,
    required this.onTap,
  });

  final AppThemePalette palette;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: palette.background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? palette.primaryAccent
                  : onSurface.withValues(alpha: 0.18),
              width: isSelected ? 2.0 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: palette.primaryAccent.withValues(alpha: 0.22),
                      blurRadius: 8,
                    ),
                  ]
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: PlaymatBackground(
            palette: palette,
            showPerimeter: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: palette.bannerGradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(color: Colors.white38, width: 1.0),
                    ),
                    child: isSelected
                        ? const Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: Colors.white,
                          )
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          palette.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: palette.useSerifTitles ? 'serif' : null,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: palette.onSurfaceColor,
                          ),
                        ),
                        Text(
                          palette.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color:
                                palette.onSurfaceColor.withValues(alpha: 0.72),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: palette.onSurfaceColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          palette.isDark
                              ? Icons.dark_mode_outlined
                              : Icons.light_mode_outlined,
                          size: 12,
                          color: palette.onSurfaceColor.withValues(alpha: 0.75),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          palette.isDark ? 'DARK' : 'LIGHT',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color:
                                palette.onSurfaceColor.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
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

class _SupporterStatusBanner extends StatelessWidget {
  const _SupporterStatusBanner({
    required this.isSupporter,
    required this.onOpenSupporterPass,
  });

  final bool isSupporter;
  final VoidCallback onOpenSupporterPass;

  @override
  Widget build(BuildContext context) {
    if (isSupporter) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFFD4AF37).withValues(alpha: 0.25),
              const Color(0xFF1E2228),
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.accentGold, width: 1.4),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: AppTheme.accentGold,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.favorite_rounded,
                  color: Colors.black, size: 20),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Supporter Badge Active ❤️',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    'Thank you for backing Board State Companion development!',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.settings_suggest_rounded,
                  color: AppTheme.accentGold),
              onPressed: onOpenSupporterPass,
              tooltip: 'Manage Supporter Status',
            ),
          ],
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpenSupporterPass,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF262C34), Color(0xFF1B1F24)],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppTheme.accentGold.withValues(alpha: 0.6),
              width: 1.2,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.accentGold.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.favorite_rounded,
                  color: AppTheme.accentGold,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Support Board State Companion',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      '100% Free Forever • Ad-Free & Offline First • Support Indie Dev',
                      style: TextStyle(color: Colors.white60, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.accentGold,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FinishOptionTile extends StatelessWidget {
  const _FinishOptionTile({
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.isLocked,
    required this.onTap,
    this.lockedIcon = Icons.lock_outline_rounded,
    this.accentColor = Colors.white,
  });

  final String title;
  final String subtitle;
  final bool isSelected;
  final bool isLocked;
  final IconData lockedIcon;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? accentColor.withValues(alpha: 0.15)
                : const Color(0xFF22262B),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? accentColor
                  : (isLocked ? Colors.white12 : Colors.white24),
              width: isSelected ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isLocked)
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(Icons.lock_rounded,
                          size: 11, color: Colors.amber),
                    ),
                  Flexible(
                    child: Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.white70,
                        fontWeight: FontWeight.bold,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white38, fontSize: 9.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TokenArtCacheCard extends ConsumerStatefulWidget {
  @override
  ConsumerState<_TokenArtCacheCard> createState() => _TokenArtCacheCardState();
}

class _TokenArtCacheCardState extends ConsumerState<_TokenArtCacheCard> {
  static const List<String> _commonTokens = [
    'Merfolk',
    'Goblin',
    'Soldier',
    'Zombie',
    'Angel',
    'Treasure',
    'Clue',
    'Food',
    'Saproling',
    'Spirit',
    'Elf',
    'Dragon',
    'Eldrazi',
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(scryfallArtServiceProvider).ensureCacheLoaded();
      if (mounted) setState(() {});
    });
  }

  Future<void> _openVariantPicker(String tokenName) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 620),
      backgroundColor: Colors.transparent,
      builder: (_) => _TokenVariantPickerSheet(tokenName: tokenName),
    );
    if (mounted) setState(() {});
  }

  Future<void> _promptCustomToken() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final canBrowse = controller.text.trim().isNotEmpty;
          return AlertDialog(
            title: const Text('Pick Token Set Art'),
            content: TextField(
              controller: controller,
              autofocus: true,
              maxLength: 40,
              decoration: const InputDecoration(
                labelText: 'Token name (e.g. Squirrel, Vampire, Myr)',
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
                onPressed: canBrowse
                    ? () => Navigator.of(ctx).pop(controller.text)
                    : null,
                child: const Text('Browse Variants'),
              ),
            ],
          );
        },
      ),
    );
    if (name != null && name.trim().isNotEmpty && mounted) {
      await _openVariantPicker(name.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final artService = ref.watch(scryfallArtServiceProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final cachedCount = artService.cachedImageCount;
    final cachedKb = (artService.cachedTotalBytes / 1024).ceil();
    final preferredMap = artService.preferredArtUrls;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.collections_outlined,
                  size: 19,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Token Art & Set Variants',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('custom-art-variant-button'),
                  onPressed: _promptCustomToken,
                  icon: const Icon(Icons.search_rounded, size: 17),
                  label: const Text('Custom'),
                ),
              ],
            ),
            Text(
              'Download and lock your favorite Scryfall set printing for instant offline rendering.',
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final token in _commonTokens)
                  ActionChip(
                    avatar: preferredMap.containsKey(token.toLowerCase())
                        ? const Icon(
                            Icons.offline_pin_rounded,
                            size: 16,
                            color: AppTheme.buffEmerald,
                          )
                        : null,
                    label: Text(token),
                    onPressed: () => _openVariantPicker(token),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$cachedCount cached · $cachedKb KB offline',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface.withValues(alpha: 0.72),
                    ),
                  ),
                ),
                if (cachedCount > 0 || preferredMap.isNotEmpty)
                  TextButton(
                    key: const ValueKey('clear-art-cache-button'),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await artService.clearArtCache();
                      if (mounted) {
                        setState(() {});
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Cleared offline token art cache'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      }
                    },
                    child: const Text('Clear Cache'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TokenVariantPickerSheet extends ConsumerStatefulWidget {
  const _TokenVariantPickerSheet({required this.tokenName});

  final String tokenName;

  @override
  ConsumerState<_TokenVariantPickerSheet> createState() =>
      _TokenVariantPickerSheetState();
}

class _TokenVariantPickerSheetState
    extends ConsumerState<_TokenVariantPickerSheet> {
  late Future<List<ScryfallArtVariant>> _variantsFuture;
  String? _downloadingUrl;

  @override
  void initState() {
    super.initState();
    _variantsFuture =
        ref.read(scryfallArtServiceProvider).fetchArtVariants(widget.tokenName);
  }

  Future<void> _selectVariant(ScryfallArtVariant variant) async {
    setState(() => _downloadingUrl = variant.imageUrl);
    final artService = ref.read(scryfallArtServiceProvider);
    final ok = await artService.downloadAndCacheVariant(
      tokenName: widget.tokenName,
      imageUrl: variant.imageUrl,
    );
    if (!mounted) return;
    setState(() => _downloadingUrl = null);
    if (ok) {
      ref.read(boardNotifierProvider.notifier).setTokenArtByName(
            tokenName: widget.tokenName,
            artImageUrl: variant.imageUrl,
          );
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cached ${widget.tokenName} (${variant.setCode}) for offline use',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not download artwork — check connection'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final preferredUrl = ref
        .read(scryfallArtServiceProvider)
        .preferredArtUrls[widget.tokenName.trim().toLowerCase()];

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16191D) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: onSurface.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${widget.tokenName} Set Variants',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<ScryfallArtVariant>>(
                future: _variantsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final variants = snapshot.data ?? const [];
                  if (variants.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No Scryfall variants found for "${widget.tokenName}". Check your internet connection or try a singular token name.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: onSurface.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    );
                  }
                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.05,
                    ),
                    itemCount: variants.length,
                    itemBuilder: (context, idx) {
                      final v = variants[idx];
                      final isSelected = preferredUrl == v.imageUrl;
                      final isDownloading = _downloadingUrl == v.imageUrl;
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: _downloadingUrl == null
                              ? () => _selectVariant(v)
                              : null,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? AppTheme.accentGold
                                    : onSurface.withValues(alpha: 0.14),
                                width: isSelected ? 2.0 : 1.0,
                              ),
                              color: onSurface.withValues(alpha: 0.04),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.network(
                                        v.imageUrl,
                                        fit: BoxFit.cover,
                                        cacheWidth: 480,
                                        errorBuilder: (_, _, _) => Container(
                                          color: Colors.black26,
                                          child: const Icon(
                                            Icons.broken_image_outlined,
                                          ),
                                        ),
                                      ),
                                      if (isDownloading)
                                        Container(
                                          color: Colors.black54,
                                          alignment: Alignment.center,
                                          child: const CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 6,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${v.setCode} · ${v.setName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: isSelected
                                              ? AppTheme.accentGold
                                              : onSurface,
                                        ),
                                      ),
                                      Text(
                                        v.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10,
                                          color:
                                              onSurface.withValues(alpha: 0.6),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
