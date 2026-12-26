import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_utils.dart';
import '../../models/daily_log.dart';
import '../../models/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/daily_log_provider.dart';
import '../../services/daily_mission_gate.dart';
import '../../widgets/ui/ui.dart';

/// First screen of the day: today's targets plus a one-line nudge derived
/// from yesterday's actual numbers. Shown once per calendar day — see
/// [DailyMissionGate] — right after splash/login/onboarding routing, before
/// the normal dashboard.
class DailyMissionScreen extends ConsumerStatefulWidget {
  const DailyMissionScreen({super.key});

  @override
  ConsumerState<DailyMissionScreen> createState() => _DailyMissionScreenState();
}

class _DailyMissionScreenState extends ConsumerState<DailyMissionScreen>
    with SingleTickerProviderStateMixin {
  /// Plays once on "Start My Day": the mission card settles back and the
  /// button hands off to a rocket-liftoff before the route actually changes,
  /// so the screen switch reads as a launch rather than an abrupt cut.
  late final AnimationController _launch = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 650));
  bool _launching = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _launch.dispose();
    super.dispose();
  }

  /// Picks the goal with the biggest relative miss yesterday and phrases a
  /// concrete, actionable nudge for it — not an LLM call, just arithmetic
  /// against yesterday's logged totals, so it's instant and free.
  String _insight(UserProfile p, DailyLog? y) {
    if (y == null) {
      return "Nothing logged yesterday, so today is a clean slate.";
    }

    final candidates = <(double pct, String text)>[];

    if (p.proteinGoalG > 0) {
      final gap = p.proteinGoalG - y.proteinG;
      if (gap > 0.5) {
        candidates.add((
          gap / p.proteinGoalG,
          'You were ${gap.round()} g short on protein. '
              'Try adding eggs or paneer at breakfast.',
        ));
      }
    }
    if (p.calorieGoal > 0 && y.caloriesConsumed > p.calorieGoal) {
      final over = y.caloriesConsumed - p.calorieGoal;
      candidates.add((
        over / p.calorieGoal,
        'Yesterday ran $over kcal over. A lighter dinner tonight '
            'evens it out.',
      ));
    }
    if (p.waterGoalMl > 0) {
      final gap = p.waterGoalMl - y.waterMl;
      if (gap > 100) {
        candidates.add((
          gap / p.waterGoalMl,
          'You were ${(gap / 1000).toStringAsFixed(1)} L short on water. '
              'Keep a bottle nearby today.',
        ));
      }
    }
    if (p.stepsGoal > 0) {
      final gap = p.stepsGoal - y.steps;
      if (gap > 200) {
        candidates.add((
          gap / p.stepsGoal,
          'You were $gap steps short. A short walk after meals '
              'closes that gap.',
        ));
      }
    }

    if (candidates.isEmpty) {
      return 'Every goal was on track yesterday. Keep it going today.';
    }
    candidates.sort((a, b) => b.$1.compareTo(a.$1));
    return candidates.first.$2;
  }

  Future<void> _startDay() async {
    if (_launching) return;
    setState(() => _launching = true);
    await _launch.forward();
    await DailyMissionGate.markShownToday();
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final yesterday = AppDateUtils.toDateOnly(
        DateTime.now().subtract(const Duration(days: 1)));
    final yesterdayLog = ref.watch(dailyLogProvider(yesterday));

    return AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarColor: AppColors.ink,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: Scaffold(
          backgroundColor: AppColors.ink,
          body: SafeArea(
            child: profileAsync.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.amber)),
              // A failed profile fetch used to be a dead end — bare text, no way
              // forward, on the first screen after launch. The rest of the app
              // reads from the local database and works regardless, so always
              // offer a way through.
              error: (_, __) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Could not load your profile',
                        style: AppText.bodyBold(color: Colors.white)),
                    const SizedBox(height: 6),
                    Text('Your logged data is safe on this device.',
                        style: AppText.bodySm(color: AppColors.lineStrong)),
                    const SizedBox(height: AppSpacing.lg),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.page),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          PillButton(
                            label: 'Retry',
                            tone: PillTone.outline,
                            icon: Icons.refresh_rounded,
                            height: 46,
                            expand: false,
                            onPressed: () =>
                                ref.read(profileProvider.notifier).load(),
                          ),
                          const SizedBox(width: 12),
                          PillButton(
                            label: 'Continue',
                            icon: Icons.arrow_forward_rounded,
                            height: 46,
                            expand: false,
                            onPressed: _startDay,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              data: (p) {
                if (p == null) return const SizedBox.shrink();
                final insight = _insight(p, yesterdayLog);
                final streak = ref.watch(proteinStreakProvider);

                Widget mission(IconData icon, String title, String sub) =>
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1D3229),
                        borderRadius: AppRadius.cardR,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.deepGreen,
                              borderRadius: AppRadius.tileR,
                            ),
                            child: Icon(icon, color: AppColors.mint, size: 22),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title,
                                    style: AppText.bodyBold(color: Colors.white)
                                        .copyWith(fontSize: 15)),
                                Text(sub,
                                    style: AppText.bodySm(
                                        color: AppColors.lineStrong)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );

                final waterL = (p.waterGoalMl / 1000)
                    .toStringAsFixed(p.waterGoalMl % 1000 == 0 ? 0 : 1);

                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.page, 16, AppSpacing.page, AppSpacing.lg),
                  children: [
                    Row(
                      children: [
                        Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.amberTint,
                            borderRadius: AppRadius.pill,
                          ),
                          child: Text(
                            streak > 0 ? '$streak day streak' : 'Day 1',
                            style: AppText.bodySm(color: AppColors.amberInk)
                                .copyWith(
                                    fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const Spacer(),
                        TextLink('Skip',
                            color: AppColors.mintTint, onTap: _startDay),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text("TODAY'S MISSION",
                        style: AppText.labelCaps(color: AppColors.amberSoft)),
                    const SizedBox(height: 8),
                    Text('Three small wins',
                        style: AppText.display(color: Colors.white)
                            .copyWith(fontSize: 38, height: 1.05)),
                    const SizedBox(height: 8),
                    Text(
                      streak > 0
                          ? 'Do these today and your streak keeps growing.'
                          : 'Do these today and your streak starts.',
                      style: AppText.body(color: const Color(0xFFD6E2DB))
                          .copyWith(fontSize: 15, height: 1.5),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AnimatedBuilder(
                      animation: _launch,
                      builder: (context, child) => Opacity(
                        opacity: 1 - _launch.value * 0.6,
                        child: child,
                      ),
                      child: Column(
                        children: [
                          mission(
                              Icons.photo_camera_outlined,
                              'Log your first meal',
                              'Snap it or pick a quick log'),
                          const SizedBox(height: 10),
                          mission(
                              Icons.egg_alt_outlined,
                              'Reach ${p.proteinGoalG.round()} g protein',
                              'Your protein target for today'),
                          const SizedBox(height: 10),
                          mission(
                              Icons.water_drop_outlined,
                              'Drink $waterL litres of water',
                              'One glass is 250 ml'),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(insight,
                        style: AppText.bodySm(color: AppColors.lineStrong)
                            .copyWith(height: 1.45)),
                    const SizedBox(height: AppSpacing.md),
                    PillButton(
                      label: 'Start my day',
                      tone: PillTone.lime,
                      onPressed: _launching ? null : _startDay,
                    ),
                  ],
                );
              },
            ),
          ),
        ));
  }
}
