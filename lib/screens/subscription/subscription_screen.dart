import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../providers/subscription_provider.dart';
import '../../services/plan_limits.dart';
import '../../services/subscription_service.dart';
import '../../widgets/ui/ui.dart';

/// Profile → Subscription: the account's current plan and renewal status if
/// on Pro, with a one-tap cancel, or what Free includes plus an upsell into
/// the paywall if not.
///
/// Prices are Razorpay's own, so they always match what checkout charges.
class SubscriptionScreen extends ConsumerStatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  ConsumerState<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends ConsumerState<SubscriptionScreen> {
  ProStatus _status = ProStatus.free;
  List<BillingPlan> _plans = const [];
  bool _loading = true;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final status = await SubscriptionService.instance.status(force: true);
    List<BillingPlan> plans = const [];
    if (!status.isPro) {
      try {
        plans = await SubscriptionService.instance.plans();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _status = status;
      _plans = plans;
      _loading = false;
    });
  }

  Future<void> _upgrade() async {
    await context.push('/paywall');
    ref.invalidate(isPremiumProvider);
    _load();
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Pro?'),
        content: Text(_status.periodEnd == null
            ? 'Renewal will stop. You keep Pro until the period you have '
                'already paid for ends.'
            : 'Renewal will stop. You keep Pro until ${_fmt(_status.periodEnd!)}.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep Pro')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Cancel renewal')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await SubscriptionService.instance.cancel();
      ref.invalidate(isPremiumProvider);
      await _load();
    } on BillingException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  static String _fmt(DateTime d) => '${d.day}/${d.month}/${d.year}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const TerraAppBar(title: 'Subscription'),
      body: SafeArea(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.deepGreen))
            : ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.page,
                    AppSpacing.md, AppSpacing.page, AppSpacing.lg),
                children: [
                  _status.isPro ? _activeCard() : _freeCard(),
                  if (_status.isPro) ...[
                    const SizedBox(height: 12),
                    _perksCard(),
                    if (_status.willRenew) ...[
                      const SizedBox(height: AppSpacing.md),
                      PillButton(
                        label:
                            _cancelling ? 'Cancelling…' : 'Cancel subscription',
                        tone: PillTone.outline,
                        loading: _cancelling,
                        onPressed: _cancelling ? null : _cancel,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'You keep Pro until the end of the period you have '
                        'already paid for.',
                        textAlign: TextAlign.center,
                        style: AppText.bodySm(color: AppColors.mutedInk)
                            .copyWith(fontSize: 12),
                      ),
                    ],
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  Center(child: TextLink('Refresh status', onTap: _load)),
                ],
              ),
      ),
    );
  }

  Widget _activeCard() {
    final end = _status.periodEnd;
    final label = _status.isYearly ? 'Yearly' : 'Monthly';
    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.workspace_premium_rounded,
                  color: AppColors.amberSoft, size: 22),
              const SizedBox(width: 8),
              Text('YOUR PLAN',
                  style: AppText.labelCaps(color: AppColors.mint)),
            ],
          ),
          const SizedBox(height: 10),
          Text('Pro — $label', style: AppText.headlineLg(color: Colors.white)),
          const SizedBox(height: 6),
          Text(
            end == null
                ? 'Active'
                : _status.willRenew
                    ? 'Renews ${_fmt(end)}'
                    : 'Ends ${_fmt(end)} — not renewing',
            style: AppText.body(color: AppColors.mintTint),
          ),
        ],
      ),
    );
  }

  Widget _perksCard() {
    const perks = [
      'Voice and typed meal logging',
      'Plate photo scans',
      'Unlimited Quick Picks',
      'AI Coach chat',
    ];
    return TerraCard(
      padding: const EdgeInsets.all(20),
      radius: AppRadius.hero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('INCLUDED', style: AppText.labelCaps()),
          const SizedBox(height: 12),
          for (final p in perks)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                        color: AppColors.mint, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded,
                        size: 16, color: AppColors.ink),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(p, style: AppText.body())),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _freeCard() {
    return TerraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconTile(Icons.lock_outline_rounded, tone: TileTone.green),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Free plan', style: AppText.headlineMd()),
                    const SizedBox(height: 2),
                    Text(
                      'Search, barcode scanning, your dashboard and '
                      '${PlanLimits.freeQuickPicks} Quick Picks. Everything '
                      'AI is Pro.',
                      style: AppText.bodySm(color: AppColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(color: AppColors.outline),
          const SizedBox(height: AppSpacing.sm),
          Text(
              'Pro adds voice and typed logging, plate photo scans, unlimited '
              'Quick Picks and the AI Coach.',
              style: AppText.bodySm(color: AppColors.onSurfaceVariant)),
          const SizedBox(height: AppSpacing.sm),
          for (final p in _plans) ...[
            _priceRow(p.isYearly ? 'Yearly' : 'Monthly', p.priceWithPeriod),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: AppSpacing.xs),
          PillButton(
            label: 'Go Pro',
            tone: PillTone.lime,
            icon: Icons.auto_awesome_rounded,
            onPressed: _upgrade,
          ),
        ],
      ),
    );
  }

  Widget _priceRow(String label, String price) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppText.body()),
        Text(price, style: AppText.bodyBold(color: AppColors.deepGreen)),
      ],
    );
  }
}
