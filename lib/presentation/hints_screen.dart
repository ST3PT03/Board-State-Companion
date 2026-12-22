import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/voice/speech_service.dart';

class _HintSection {
  const _HintSection({
    required this.title,
    required this.icon,
    required this.examples,
  });

  final String title;
  final IconData icon;
  final List<(String phrase, String explanation)> examples;
}

class _GestureGuideItem {
  const _GestureGuideItem({
    required this.gesture,
    required this.action,
    required this.icon,
  });

  final String gesture;
  final String action;
  final IconData icon;
}

const List<_GestureGuideItem> _gestureGuideItems = [
  _GestureGuideItem(
    icon: Icons.touch_app_rounded,
    gesture: 'Double-tap a token card',
    action: 'Taps or untaps 1 token from the stack.',
  ),
  _GestureGuideItem(
    icon: Icons.pan_tool_alt_rounded,
    gesture: 'Hold a token card',
    action: 'Taps or untaps that entire token stack.',
  ),
  _GestureGuideItem(
    icon: Icons.exposure_plus_2_rounded,
    gesture: 'Hold the ×Count badge',
    action: 'Opens Quick Adjust (+5, +10, +25, ×2, -5, or custom amount).',
  ),
  _GestureGuideItem(
    icon: Icons.rotate_left_rounded,
    gesture: 'Hold empty battlefield background',
    action: 'Untaps all creatures and clears summoning sickness (keeps artifacts tapped).',
  ),
  _GestureGuideItem(
    icon: Icons.swipe_right_rounded,
    gesture: 'Swipe Right on battlefield',
    action: 'Opens Token Doublers & P/T Multipliers (swipe left to close).',
  ),
  _GestureGuideItem(
    icon: Icons.swipe_left_rounded,
    gesture: 'Swipe Left on battlefield (or tap Life bar)',
    action: 'Opens the full-screen Commander HUD & Pod Life Tracker (swipe right to return to Tokens).',
  ),
  _GestureGuideItem(
    icon: Icons.swipe_down_rounded,
    gesture: 'Swipe Down (or tap Power pill)',
    action: 'Opens Combat Damage Breakdown (swipe up to close). Also exits Focus Mode when active.',
  ),
  _GestureGuideItem(
    icon: Icons.swipe_up_rounded,
    gesture: 'Swipe Up (or tap Focus pill)',
    action: 'Enables Distraction-Free Focus Mode (swipe down to exit Focus Mode).',
  ),
  _GestureGuideItem(
    icon: Icons.swap_vert_rounded,
    gesture: 'Tap Reorder button in top bar',
    action: 'Drag stacks into your preferred left-to-right tabletop order without gesture conflicts.',
  ),
];

const List<_HintSection> _hintSections = [
  _HintSection(
    title: 'Creating Creatures & Artifacts',
    icon: Icons.add_circle_outline_rounded,
    examples: [
      (
        'Create 8 1/1 red Goblin tokens with 2 +1/+1 counters',
        'Spawns 8× Red Goblins entering at 3/3 effective P/T.',
      ),
      (
        'Create 5 Merfolk',
        'Spawns 5× 1/1 Blue Merfolk (also handles phonetic variants).',
      ),
      (
        'Create 5 Treasure tokens',
        'Spawns 5× Treasures with their tap & sacrifice rules box.',
      ),
      (
        'Create 3 Clue tokens',
        'Spawns 3× Clues with their pay {2} & sacrifice ability.',
      ),
    ],
  ),
  _HintSection(
    title: 'Keyword Abilities',
    icon: Icons.auto_awesome_outlined,
    examples: [
      (
        'Create a 4 4 Angel with hex proof and flying',
        'Creates a 4/4 Angel with (Hexproof) and (Flying) bubbles.',
      ),
      (
        'Create 3 2/2 white Knights with vigilance and first strike',
        'Creates 3× 2/2 Knights with multiple keyword bubbles.',
      ),
    ],
  ),
  _HintSection(
    title: 'Adding Counters to Existing Tokens',
    icon: Icons.exposure_plus_1_rounded,
    examples: [
      (
        'Add 3 +1/+1 counters to Saprolings',
        'Buffs your existing Saprolings on the board instead of creating new ones.',
      ),
      (
        'Put a +1/+1 counter on all creatures',
        'Puts +1/+1 on every creature stack while ignoring Treasures/Clues.',
      ),
      (
        'Remove a +1/+1 counter from Goblin',
        'Removes 1 counter from your Goblin stack.',
      ),
    ],
  ),
  _HintSection(
    title: 'Tapping, Sacrificing & Wipes',
    icon: Icons.rotate_right_rounded,
    examples: [
      (
        'Tap all Zombies',
        'Taps every Zombie token stack on the battlefield.',
      ),
      (
        'Tap all creatures',
        'Swings out with all creature tokens while keeping artifacts untapped.',
      ),
      (
        'Untap all',
        'Untaps every token and automatically re-merges split stacks.',
      ),
      (
        'Sacrifice 2 Treasures',
        'Removes 2 Treasures and plays the artifact sacrifice sound.',
      ),
      (
        'Board wipe',
        'Clears the entire battlefield (reversible with Undo).',
      ),
    ],
  ),
  _HintSection(
    title: 'Token Doublers & P/T Multipliers',
    icon: Icons.bolt_rounded,
    examples: [
      (
        'Turn on Banner of Kinship',
        'Enables Banner of Kinship and auto-counts your largest creature type.',
      ),
      (
        'Enable Shared Animosity',
        'Applies +(N-1)/+0 to creatures sharing a type.',
      ),
      (
        'Enable Parallel Lives',
        'Doubles all future token creation (2x).',
      ),
      (
        'Reset multipliers',
        'Resets all active token doublers and P/T multipliers.',
      ),
    ],
  ),
];

/// Reference guide for touch/swipe gestures, tabletop features, and
/// natural-language MTG voice commands with 1-tap "Try" buttons.
class HintsScreen extends ConsumerWidget {
  const HintsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Voice Command Guide',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // 1. Touch & Swipe Gestures Guide
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.gesture_rounded,
                            color: colorScheme.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Touch & Swipe Gestures',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      for (var i = 0; i < _gestureGuideItems.length; i++) ...[
                        if (i > 0) const Divider(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              _gestureGuideItems[i].icon,
                              size: 18,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _gestureGuideItems[i].gesture,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _gestureGuideItems[i].action,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colorScheme.onSurface
                                          .withValues(alpha: 0.72),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 2. Tabletop Features & Offline Art Quick Guide
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.tips_and_updates_outlined,
                            color: colorScheme.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Tabletop Features & Offline Art',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '• Combat Breakdown: Tap the Power pill (or swipe down) to view Attacking Power and Flying / Trample / Lifelink / Double Strike totals.\n'
                        '• Offline Set Art Variants: Open Settings → Token Art & Set Variants to download your favorite Scryfall printings directly onto your device.\n'
                        '• Custom Voice Aliases: Open Settings → Custom Voice Aliases to map any word your mic mishears straight to the right token.',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: colorScheme.onSurface.withValues(alpha: 0.78),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 3. Voice Command Examples Header + Interactive Sections
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Voice Commands (1-Tap Try)',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              for (final section in _hintSections) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              section.icon,
                              color: colorScheme.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                section.title,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        for (var i = 0; i < section.examples.length; i++) ...[
                          if (i > 0) const Divider(height: 16),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '"${section.examples[i].$1}"',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      section.examples[i].$2,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colorScheme.onSurface
                                            .withValues(alpha: 0.72),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () {
                                  ref
                                      .read(voiceControllerProvider.notifier)
                                      .submitPhrase(section.examples[i].$1);
                                  Navigator.of(context).pop();
                                },
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                                child: const Text('Try'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
