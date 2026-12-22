import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/app_settings_notifier.dart';
import '../../core/theme/app_theme.dart';
import '../../services/billing/billing_service.dart';
import 'supporter_thank_you_dialog.dart';

/// Voluntary support dialog offering both monthly subscriptions (£1 / £5)
/// and one-time support tips (£4 / £10).
///
/// All features (including unlimited Deck Token Configs) are 100% free with
/// zero paywalls.
class SupporterPassDialog extends ConsumerStatefulWidget {
  const SupporterPassDialog({
    super.key,
    this.sourceReason,
  });

  /// Optional contextual reason why the dialog opened (e.g. `'decks_limit'`).
  final String? sourceReason;

  static Future<void> show(BuildContext context, {String? sourceReason}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => SupporterPassDialog(sourceReason: sourceReason),
    );
  }

  @override
  ConsumerState<SupporterPassDialog> createState() =>
      _SupporterPassDialogState();
}

class _SupporterPassDialogState extends ConsumerState<SupporterPassDialog> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final billing = ref.read(billingProvider);
      if (billing.productsById.isEmpty && !billing.isLoading) {
        ref.read(billingProvider.notifier).refreshProducts();
      }
    });
  }

  Future<void> _handlePurchase(String productId) async {
    await ref.read(billingProvider.notifier).buyProduct(productId);
  }

  Future<void> _handleRestore() async {
    await ref.read(billingProvider.notifier).restorePurchases();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<BillingState>(billingProvider, (previous, next) {
      if (next.purchaseCelebrationTick >
          (previous?.purchaseCelebrationTick ?? 0)) {
        SupporterThankYouDialog.show(
          context,
          productId: next.lastCompletedPurchaseProductId,
        );
      }
    });

    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);
    final billing = ref.watch(billingProvider);
    final isSupporter = settings.isSupporter;

    return Container(
      constraints: const BoxConstraints(maxWidth: 580),
      margin: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 20,
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF181B1E),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: AppTheme.accentGold.withValues(alpha: 0.7),
          width: 1.5,
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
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

              // Header Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFD4AF37), Color(0xFFFFE082)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSupporter
                              ? Icons.verified_rounded
                              : Icons.favorite_rounded,
                          size: 14,
                          color: Colors.black,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isSupporter
                              ? 'SUPPORTER BADGE ACTIVE'
                              : 'OPTIONAL SUPPORT',
                          style: const TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              const Text(
                'Support Board State Companion',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Every feature, every update, every option, is free, and it always will be. '
                'If you enjoy the app and want to support us, choose from the options below... Thanks!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 16),

              // Feature Highlights
              const _FeatureTile(
                icon: Icons.all_inclusive_rounded,
                iconColor: AppTheme.accentGold,
                title: '100% Free Forever',
                subtitle:
                    'Every feature, update, and option stays unlocked for everyone.',
              ),
              const _FeatureTile(
                icon: Icons.shield_outlined,
                iconColor: AppTheme.lotusCyan,
                title: 'Ad-Free & Offline First',
                subtitle:
                    'No ads, no trackers, and built to work offline at your table.',
              ),
              const _FeatureTile(
                icon: Icons.favorite_rounded,
                iconColor: Colors.pinkAccent,
                title: 'Supports Indie Dev',
                subtitle:
                    'Helps keep Board State Companion maintained and improving.',
              ),
              const SizedBox(height: 18),

              // 1. Monthly Support Subscriptions
              const Text(
                'OPTIONAL MONTHLY SUPPORT (CANCEL ANYTIME)',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _SupportTierCard(
                      key: const ValueKey('iap-tier-sub-1'),
                      title: 'Supporter',
                      price: billing.displayPriceFor(
                        BillingProductIds.subMonthly1,
                      ),
                      description: 'Monthly indie support',
                      isPopular: false,
                      isBusy: billing.isPurchasePending,
                      onTap: () => _handlePurchase(
                        BillingProductIds.subMonthly1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SupportTierCard(
                      key: const ValueKey('iap-tier-sub-5'),
                      title: 'Champion',
                      price: billing.displayPriceFor(
                        BillingProductIds.subMonthly5,
                      ),
                      description: 'Extra monthly support',
                      isPopular: false,
                      isBusy: billing.isPurchasePending,
                      onTap: () => _handlePurchase(
                        BillingProductIds.subMonthly5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 2. One-Time Support
              const Text(
                'ONE-TIME SUPPORT',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _SupportTierCard(
                      key: const ValueKey('iap-tier-coffee-4'),
                      title: 'Buy a Coffee',
                      price: billing.displayPriceFor(
                        BillingProductIds.unlockCoffee4,
                      ),
                      description: 'One-time coffee tip',
                      isPopular: true,
                      isBusy: billing.isPurchasePending,
                      onTap: () => _handlePurchase(
                        BillingProductIds.unlockCoffee4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SupportTierCard(
                      key: const ValueKey('iap-tier-support-10'),
                      title: 'Support Me',
                      price: billing.displayPriceFor(
                        BillingProductIds.unlockSupporter10,
                      ),
                      description: 'One-time dev backer',
                      isPopular: false,
                      isBusy: billing.isPurchasePending,
                      onTap: () => _handlePurchase(
                        BillingProductIds.unlockSupporter10,
                      ),
                    ),
                  ),
                ],
              ),

              if (billing.statusMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  key: const ValueKey('billing-status-banner'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.accentGold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.accentGold.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: AppTheme.accentGold,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          billing.statusMessage!,
                          style: const TextStyle(
                            color: AppTheme.accentGold,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Mandatory App Store / Play Store Restore Purchases action
              OutlinedButton.icon(
                key: const ValueKey('restore-purchases-btn'),
                onPressed: billing.isPurchasePending ? null : _handleRestore,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: const BorderSide(color: Colors.white24),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.restore_rounded, size: 17),
                label: const Text(
                  'Restore Purchases',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),

              // Debug-only preview switch (strictly hidden in release builds)
              if (kDebugMode) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF22262B),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Debug: Unlock Pro Preview',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  isSupporter
                                      ? 'Pro unlock is currently ACTIVE'
                                      : 'Toggle on to test unlimited decks (debug only)',
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            key: const ValueKey('supporter-dev-switch'),
                            value: isSupporter,
                            activeThumbColor: AppTheme.accentGold,
                            onChanged: (val) {
                              notifier.setSupporterStatus(val);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextButton.icon(
                        key: const ValueKey('preview-thank-you-button'),
                        onPressed: () => SupporterThankYouDialog.show(
                          context,
                          productId: BillingProductIds.unlockCoffee4,
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.accentGold,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 36),
                        ),
                        icon: const Icon(Icons.celebration_rounded, size: 16),
                        label: const Text(
                          'Preview Thank You',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),

              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(
                  'Maybe Later',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SupportTierCard extends StatelessWidget {
  const _SupportTierCard({
    super.key,
    required this.title,
    required this.price,
    required this.description,
    required this.onTap,
    this.isPopular = false,
    this.isBusy = false,
  });

  final String title;
  final String price;
  final String description;
  final VoidCallback onTap;
  final bool isPopular;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isBusy ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            color: isPopular
                ? const Color(0xFFD4AF37).withValues(alpha: 0.16)
                : const Color(0xFF282D34),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isPopular
                  ? AppTheme.accentGold
                  : Colors.white.withValues(alpha: 0.30),
              width: isPopular ? 1.6 : 1.2,
            ),
          ),
          child: Column(
            children: [
              if (isPopular)
                Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.accentGold,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'POPULAR',
                    style: TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.w900,
                      fontSize: 8.5,
                    ),
                  ),
                ),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  price,
                  style: TextStyle(
                    color: isPopular ? AppTheme.accentGold : Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
