import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../providers/subscription_provider.dart';
import '../../services/subscription_service.dart';
import '../../core/utils/entitlement_gate.dart';
import '../../services/plan_limits.dart';
import '../../services/supabase_service.dart';
import '../../widgets/ui/ui.dart';

/// The Proteinix Pro paywall — one plan, billed monthly or yearly through
/// Razorpay (UPI, card or netbanking). Shown when a Free user reaches a Pro feature or runs out of
/// the day's free photo scans (see requireEntitlement), or taps Upgrade.
///
/// The prices come from Razorpay itself, via the `billing` function, so
/// nothing is shown that checkout would not charge. The terms sit directly
/// under the button.
class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({super.key, this.feature});

  /// What the user was trying to do when they landed here, so the headline
  /// can say why they are looking at a paywall. Null from the Upgrade button.
  final ProFeature? feature;

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  BillingPlan? _selected;
  bool _purchasing = false;
  bool _restoring = false;
  String? _error;

  static const _perks = [
    'Voice and typed meal logging',
    'Plate photo scans',
    'Unlimited Quick Picks',
    'AI Coach chat',
  ];

  String get _headline => switch (widget.feature) {
        ProFeature.photoScan => 'Photo scans are a Pro feature',
        ProFeature.voiceLog => 'Voice logging is a Pro feature',
        ProFeature.textLog => 'Typed logging is a Pro feature',
        ProFeature.coach => 'The AI Coach is a Pro feature',
        ProFeature.quickPicks => 'Your 3 free Quick Picks are full',
        null => 'Log meals in seconds',
      };

  String get _subhead => 'Free keeps search, barcode scanning and '
      '${PlanLimits.freeQuickPicks} Quick Picks. Everything AI is Pro.';

  String _cta(BillingPlan p) => 'Subscribe — ${p.priceWithPeriod}';

  /// The terms, in full, directly under the button — what is charged, when,
  /// and how to stop it.
  String _terms(BillingPlan p) =>
      '${p.priceWithPeriod}, paid through Razorpay with UPI, card or '
      'netbanking and renewed automatically. Cancel any time from '
      'Profile → Subscription; you keep Pro until the period you paid for '
      'ends.';

  String _detail(BillingPlan p, List<BillingPlan> all) {
    if (p.isYearly) {
      final monthly = all.where((x) => !x.isYearly).firstOrNull;
      if (monthly != null && monthly.amount > 0) {
        final save = (1 - (p.amount / 12) / monthly.amount) * 100;
        if (save > 1) {
          return '${p.price} / year — save ${save.round()}% vs monthly';
        }
      }
    }
    return p.priceWithPeriod;
  }

  void _selectDefault(List<BillingPlan> plans) {
    if (_selected != null) return;
    _selected = plans.where((p) => p.isYearly).firstOrNull ?? plans.first;
  }

  Future<void> _purchase() async {
    final plan = _selected;
    if (plan == null || _purchasing) return;
    setState(() {
      _purchasing = true;
      _error = null;
    });
    try {
      final pro = await SubscriptionService.instance
          .subscribe(plan, email: SupabaseService.currentUser?.email);
      if (!mounted) return;
      ref.invalidate(isPremiumProvider);
      if (pro) {
        context.pop(true);
        return;
      }
      setState(() => _error =
          "Payment went through but Pro hasn't unlocked yet — tap Restore in a minute, or contact support.");
    } on CheckoutCancelled {
      // Closed checkout: nothing to say.
    } on BillingException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Payment failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _purchasing = false);
    }
  }

  Future<void> _restore() async {
    if (_restoring) return;
    setState(() {
      _restoring = true;
      _error = null;
    });
    try {
      final status = await SubscriptionService.instance.restore();
      if (!mounted) return;
      ref.invalidate(isPremiumProvider);
      if (status.isPro) {
        context.pop(true);
        return;
      }
      setState(() => _error = 'No active subscription found for this account.');
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'Could not check your subscription. Check your connection and try again.');
      }
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plansAsync = ref.watch(billingPlansProvider);
    final busy = _purchasing || _restoring;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.deepGreen,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.deepGreen,
        body: SafeArea(
          child: plansAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.amber),
            ),
            error: (_, __) => _unavailable(),
            data: (plans) {
              if (plans.isEmpty) return _unavailable();
              _selectDefault(plans);

              // Yearly first.
              final packages = [...plans]..sort(
                  (a, b) => (a.isYearly ? 0 : 1).compareTo(b.isYearly ? 0 : 1));

              return ListView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page, 12, AppSpacing.page, AppSpacing.lg),
                children: [
                  Row(
                    children: [
                      Semantics(
                        button: true,
                        label: 'Close',
                        child: GestureDetector(
                          onTap: () => context.pop(false),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                                color: AppColors.greenMid,
                                shape: BoxShape.circle),
                            child: const Icon(Icons.close_rounded,
                                color: Colors.white, size: 22),
                          ),
                        ),
                      ),
                      const Spacer(),
                      TextLink(
                        _restoring ? 'Restoring…' : 'Restore',
                        color: AppColors.mintTint,
                        onTap: busy ? null : _restore,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: SpecTag('Proteinix Pro'),
                  ),
                  const SizedBox(height: 10),
                  // Naming the reason they are here. Someone who has just run
                  // out of free scans is a different person from someone
                  // browsing plans.
                  Text(_headline,
                      style: AppText.display(color: Colors.white)
                          .copyWith(fontSize: 36, height: 1.1)),
                  const SizedBox(height: 8),
                  Text(_subhead,
                      style: AppText.body(color: AppColors.mintTint)),
                  const SizedBox(height: AppSpacing.md),
                  for (final p in _perks)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            decoration: const BoxDecoration(
                                color: AppColors.mint, shape: BoxShape.circle),
                            child: const Icon(Icons.check_rounded,
                                size: 17, color: AppColors.ink),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                              child: Text(p,
                                  style: AppText.bodyBold(color: Colors.white)
                                      .copyWith(fontSize: 15))),
                        ],
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  for (final pkg in packages)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _PlanCard(
                        title: pkg.isYearly ? 'Yearly' : 'Monthly',
                        detail: _detail(pkg, plans),
                        selected: _selected?.key == pkg.key,
                        bestValue: pkg.isYearly,
                        onTap:
                            busy ? null : () => setState(() => _selected = pkg),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  if (_error != null) ...[
                    Text(_error!,
                        textAlign: TextAlign.center,
                        style: AppText.bodySm(color: AppColors.roseTint)),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  PillButton(
                    label: _purchasing
                        ? 'Processing…'
                        : _selected == null
                            ? 'Start Pro'
                            : _cta(_selected!),
                    tone: PillTone.lime,
                    loading: _purchasing,
                    onPressed: (busy || _selected == null) ? null : _purchase,
                  ),
                  if (_selected != null) ...[
                    const SizedBox(height: 10),
                    // The price after the trial sits right under the button
                    // that starts it, never behind a link or a second screen.
                    Text(
                      _terms(_selected!),
                      textAlign: TextAlign.center,
                      style: AppText.bodySm(color: AppColors.mintTint)
                          .copyWith(fontSize: 12),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _unavailable() {
    return const TerraEmptyState(
      icon: Icons.cloud_off_rounded,
      title: 'Pro unavailable',
      message: "Couldn't load the plans. Check your connection and try again.",
      accent: AppColors.rose,
    );
  }
}

/// A plan option. Selected gets a 2 px deep-green ring and a filled check.
class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.detail,
    required this.selected,
    required this.bestValue,
    required this.onTap,
  });

  final String title;
  final String detail;
  final bool selected;
  final bool bestValue;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $detail',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: AppRadius.cardR,
            border:
                selected ? Border.all(color: AppColors.amber, width: 3) : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                            child: Text(title, style: AppText.headlineMd())),
                        if (bestValue) ...[
                          const SizedBox(width: 8),
                          const SpecTag('Best value'),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(detail,
                        style: AppText.body(color: AppColors.mutedInk)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? AppColors.deepGreen : Colors.transparent,
                  border: selected
                      ? null
                      : Border.all(color: AppColors.lineStrong, width: 2),
                ),
                child: selected
                    ? const Icon(Icons.check_rounded,
                        size: 18, color: Colors.white)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
