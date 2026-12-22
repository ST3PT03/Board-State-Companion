import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// In-app Legal, Privacy Policy, Terms of Use, and Wizards of the Coast
/// Fan Content Policy notice for Board State Companion.
class LegalAndPrivacySheet extends StatelessWidget {
  const LegalAndPrivacySheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const LegalAndPrivacySheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final onSurface = theme.colorScheme.onSurface;
    final primary = theme.colorScheme.primary;

    return Container(
      constraints: const BoxConstraints(maxWidth: 640),
      margin: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 24,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF101522) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: primary.withValues(alpha: 0.45),
          width: 1.5,
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Grab handle
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: onSurface.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.verified_user_outlined,
                      color: primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Legal, Privacy & Fan Content',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: onSurface,
                          ),
                        ),
                        Text(
                          'Board State Companion • v1.0.0 (Indie Personal Release)',
                          style: TextStyle(
                            fontSize: 12,
                            color: onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // 1. Unofficial Fan Content Policy (Wizards of the Coast & Scryfall)
              _PolicySectionCard(
                icon: Icons.auto_awesome_outlined,
                accentColor: AppTheme.accentGold,
                title: '1. Unofficial MTG Fan Content Notice',
                body:
                    'Portions of Board State Companion are unofficial Fan Content permitted under the Wizards of the Coast Fan Content Policy. '
                    'The literal and graphical information presented in this app about Magic: The Gathering, including card images, mana symbols, and oracle text, is copyright Wizards of the Coast, LLC, a subsidiary of Hasbro, Inc. '
                    'Board State Companion is not produced by, endorsed by, supported by, or affiliated with Wizards of the Coast.\n\n'
                    'Card and token artwork crop illustrations are provided courtesy of the Scryfall API (scryfall.com) under fair-use tabletop companion guidelines.',
              ),
              const SizedBox(height: 12),

              // 2. Privacy Policy (Microphone, Local Network & Storage)
              _PolicySectionCard(
                icon: Icons.mic_none_rounded,
                accentColor: AppTheme.lotusCyan,
                title: '2. Privacy Policy & Permissions',
                body:
                    'Board State Companion is designed to be offline-first and privacy-respecting:\n\n'
                    '• Zero Personal Data Collection: We do not require accounts, logins, analytics trackers, or advertising SDKs. No personal data is ever sold or transmitted to external servers.\n'
                    '• Microphone Permission (Voice Commands): When you tap the Voice button, audio is processed strictly in real time using your device\'s native speech recognition service to parse game commands (e.g., "Create 3 Treasure tokens"). Audio is never recorded, stored, or uploaded by Board State Companion.\n'
                    '• Local Wi-Fi / LAN Pod Sync: Multiplayer Pod Table features communicate strictly over your local Wi-Fi network between participating phones at your table.\n'
                    '• Local Storage: Your theme preferences and custom token deck presets are stored strictly on your device.',
              ),
              const SizedBox(height: 12),

              // 3. Terms of Use (Personal Indie Release)
              _PolicySectionCard(
                icon: Icons.gavel_rounded,
                accentColor: AppTheme.buffEmerald,
                title: '3. Terms of Use ("As-Is" Personal Release)',
                body:
                    'Board State Companion is developed and released personally by an independent creator as a free community tabletop companion tool.\n\n'
                    'THE APPLICATION IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE, AND NONINFRINGEMENT. '
                    'In no event shall the developer be liable for any claim, damages, or other liability arising from the use of this application.',
              ),
              const SizedBox(height: 16),

              FilledButton(
                key: const ValueKey('close-legal-sheet-btn'),
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor:
                      primary.computeLuminance() > 0.5 ? Colors.black : Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Got It',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PolicySectionCard extends StatelessWidget {
  const _PolicySectionCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.35),
          width: 1.1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.42,
              color: onSurface.withValues(alpha: 0.80),
            ),
          ),
        ],
      ),
    );
  }
}
