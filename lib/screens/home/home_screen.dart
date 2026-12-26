import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/crash_log.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/require_account.dart';
import '../../models/daily_log.dart';
import '../../models/meal.dart';
import '../../models/meal_slot.dart';
import '../../models/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/daily_log_provider.dart';
import '../../providers/meal_schedule_provider.dart';
import '../../services/health_connect_service.dart';
import '../../services/meal_schedule_service.dart';
import '../../services/pedometer_service.dart';
import '../../services/sleep_tracking_service.dart';
import '../../services/supabase_service.dart';
import '../../services/sync_service.dart';
import '../../services/weight_checkin_service.dart';
import 'home_hero_card.dart';
import 'home_prompts.dart';
import '../../widgets/ui/ui.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  final _hc = HealthConnectService();
  final _pedo = PedometerService();

  /// Guards against re-prompting on every resume — once shown (or skipped)
  /// this session, it waits for the next session rather than the next time
  /// the app comes back from the background.
  bool _checkinPrompted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncSelectedDate();
      _startTracking();
      _maybeShowWeightCheckin();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncSelectedDate();
      _startTracking();
      _maybeShowWeightCheckin();
    }
  }

  /// Snaps the shared date selector back to today, on Home's behalf only.
  ///
  /// [selectedDateProvider] is shared with Nutrition, which deliberately lets
  /// someone browse a past day and expects that choice to survive a brief
  /// background/resume — so the provider itself can't just always reset to
  /// today. But Home has no date picker of its own; every value it can ever
  /// show *should* be today. Without this, leaving the app open (or merely
  /// backgrounded) across midnight left it reading gone-stale "today" data —
  /// yesterday's steps still in the ring — because nothing else ever moved
  /// this provider forward once app start had set it once.
  void _syncSelectedDate() {
    final today = AppDateUtils.toDateOnly(DateTime.now());
    if (ref.read(selectedDateProvider) != today) {
      ref.read(selectedDateProvider.notifier).state = today;
    }
  }

  /// Prompts for a weigh-in once a week, and — if the trend doesn't match
  /// the user's goal — either recalibrates targets or asks for more
  /// consistency, depending on whether the past week was actually followed.
  /// See [WeightCheckinService] for the full decision.
  Future<void> _maybeShowWeightCheckin() async {
    if (_checkinPrompted) return;
    final uid = SupabaseService.currentUserId;
    final profile = ref.read(profileProvider).value;
    if (uid == null || profile == null || !profile.onboardingComplete) return;
    if (!await WeightCheckinService.isDue(uid)) return;
    _checkinPrompted = true;
    // Recorded before the sheet opens, not after it is answered: dismissing
    // by tapping outside returns nothing and runs no callback, and without
    // this that path left the interval un-restarted and the prompt due again
    // on the next rebuild.
    await WeightCheckinService.markAsked();
    if (!mounted) return;
    await _showWeightCheckinSheet(uid, profile);
  }

  Future<void> _showWeightCheckinSheet(String uid, UserProfile profile) async {
    final controller = TextEditingController(
        text: (profile.weightKg ?? 70).toStringAsFixed(1));
    final newWeight = await showModalBottomSheet<double>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.page,
          right: AppSpacing.page,
          bottom: MediaQuery.of(ctx).padding.bottom + AppSpacing.md,
        ),
        child: TerraCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.monitor_weight_rounded,
                      color: AppColors.secondary),
                  const SizedBox(width: 8),
                  Text('Weekly check-in', style: AppText.headlineMd()),
                ],
              ),
              const SizedBox(height: 6),
              Text("It's been a week — what's your weight today?",
                  style: AppText.body(color: AppColors.onSurfaceVariant)),
              const SizedBox(height: AppSpacing.md),
              TerraField(
                controller: controller,
                label: 'Weight',
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                      RegExp(r'^\d{0,4}\.?\d{0,2}')),
                ],
                trailingText: 'kg',
              ),
              const SizedBox(height: AppSpacing.md),
              PillButton(
                label: 'Save',
                onPressed: () {
                  final v = double.tryParse(controller.text);
                  if (v != null && v > 0) Navigator.pop(ctx, v);
                },
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(ctx, null),
                child: const Text('Skip for now'),
              ),
            ],
          ),
        ),
      ),
    );
    if (newWeight == null || !mounted) return;

    final result = await WeightCheckinService.submit(
      userId: uid,
      profile: profile,
      newWeightKg: newWeight,
    );
    // The weigh-in itself always updates the stored weight, independent of
    // whether targets end up changing — every BMR/TDEE calculation downstream
    // should read the number the user just gave, not the onboarding one.
    await ref.read(profileProvider.notifier).update(
          profile.copyWith(weightKg: newWeight),
        );
    if (!mounted) return;
    await _showCheckinResultSheet(
        result, profile.copyWith(weightKg: newWeight));
  }

  Future<void> _showCheckinResultSheet(
      CheckinResult result, UserProfile profile) async {
    switch (result.outcome) {
      case CheckinOutcome.onTrack:
        await _infoSheet(
          icon: Icons.trending_up_rounded,
          color: AppColors.secondary,
          title: "You're on track",
          message:
              "Nice work — your weight is trending the right way. Keep doing exactly what you're doing.",
        );
        break;
      case CheckinOutcome.stayConsistent:
        final areas = result.weakAreas.isEmpty
            ? 'your daily goals'
            : result.weakAreas.join(', ');
        await _infoSheet(
          icon: Icons.flag_rounded,
          color: AppColors.tertiary,
          title: 'Your targets are staying the same',
          message:
              "Your weight hasn't moved as expected, but this week's numbers show $areas fell short on several days. Stay consistent with your existing goals and check back in a week.",
        );
        break;
      case CheckinOutcome.recalibrated:
        final t = result.newTargets!;
        final apply = await showModalBottomSheet<bool>(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (ctx) => Padding(
            padding: EdgeInsets.only(
              left: AppSpacing.page,
              right: AppSpacing.page,
              bottom: MediaQuery.of(ctx).padding.bottom + AppSpacing.md,
            ),
            child: TerraCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome_rounded,
                          color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text('Your targets need an update',
                              style: AppText.headlineMd())),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "You've been following your plan, but your weight isn't moving as expected — the targets themselves need adjusting.",
                    style: AppText.body(color: AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _beforeAfter('Calories', profile.calorieGoal,
                          (t['calories'] ?? 0).toInt()),
                      _beforeAfter('Protein', profile.proteinGoalG.round(),
                          (t['protein_g'] ?? 0).round()),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PillButton(
                    label: 'Update my targets',
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Keep current targets'),
                  ),
                ],
              ),
            ),
          ),
        );
        if (apply == true && mounted) {
          await ref.read(profileProvider.notifier).update(profile.copyWith(
                calorieGoal: (t['calories'] ?? profile.calorieGoal).toInt(),
                proteinGoalG:
                    (t['protein_g'] ?? profile.proteinGoalG).toDouble(),
                carbsGoalG: (t['carbs_g'] ?? profile.carbsGoalG).toDouble(),
                fatGoalG: (t['fat_g'] ?? profile.fatGoalG).toDouble(),
                fiberGoalG: (t['fiber_g'] ?? profile.fiberGoalG).toDouble(),
              ));
        }
    }
  }

  Future<void> _infoSheet({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.page,
          right: AppSpacing.page,
          bottom: MediaQuery.of(ctx).padding.bottom + AppSpacing.md,
        ),
        child: TerraCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color),
                  const SizedBox(width: 8),
                  Expanded(child: Text(title, style: AppText.headlineMd())),
                ],
              ),
              const SizedBox(height: 8),
              Text(message,
                  style: AppText.body(color: AppColors.onSurfaceVariant)),
              const SizedBox(height: AppSpacing.md),
              PillButton(label: 'Got it', onPressed: () => Navigator.pop(ctx)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _beforeAfter(String label, int before, int after) => Column(
        children: [
          Text(label.toUpperCase(), style: AppText.labelCaps(size: 10)),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$before',
                style: AppText.body(color: AppColors.onSurfaceVariant)
                    .copyWith(decoration: TextDecoration.lineThrough),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.arrow_forward_rounded,
                  size: 14, color: AppColors.onSurfaceVariant),
              const SizedBox(width: 6),
              Text('$after', style: AppText.bodyBold(color: AppColors.primary)),
            ],
          ),
        ],
      );

  /// Guards against overlapping refreshes. Anything that pauses the app —
  /// a permission dialog, the app switcher — fires `resumed` on return, and
  /// without this the next refresh starts before the previous one finished.
  bool _tracking = false;
  DateTime? _lastTrackedAt;

  Future<void> _startTracking({bool force = false}) async {
    if (_tracking) return;
    // A resume immediately after a refresh has nothing new to read; throttling
    // also stops a resume storm from turning into a request storm. An explicit
    // pull-to-refresh bypasses it.
    final last = _lastTrackedAt;
    if (!force &&
        last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 10)) {
      return;
    }
    _tracking = true;
    try {
      // First, and before the sign-in check: the app being in the foreground is
      // a fact about the night regardless of who is logged in, and it has to be
      // recorded before `_recordSleep` reads the night below. The native side
      // ignores it outside the sleep window and debounces repeat resumes.
      await SleepTrackingService.noteAppOpen();

      // Opening the app re-books the bedtime and wake alarms and closes a night
      // whose wake alarm never landed. The dashboard's sleep card used to do
      // this by asking for the tracking state on every open; with the card
      // gone nothing did, and an update or an OEM cleaner dropping the alarms
      // meant a whole night was simply never recorded.
      await SleepTrackingService.status();

      final uid = SupabaseService.currentUserId;
      if (uid == null) return;
      final today = AppDateUtils.toDateOnly(DateTime.now());

      // Sleep first, and in its own guard.
      //
      // This used to be the last statement of one long try that swallowed every
      // exception, so anything upstream failing took the night down with it and
      // said nothing: `_pedo.start()` on a phone that refused ACTIVITY_
      // RECOGNITION, a Health Connect call, a `setSteps` write. The night was
      // measured correctly by the native sampler and then simply never written,
      // which is indistinguishable from the tracker not working.
      //
      // These two are independent readings of unrelated sensors. Neither should
      // ever be able to cancel the other, and a failure in either has to leave
      // a trace in Diagnostics rather than vanishing.
      try {
        await _recordSleep(uid);
      } catch (e, s) {
        await CrashLog.record('Sleep record failed: $e', s);
      }

      try {
        final profile = ref.read(profileProvider).value;
        await _pedo.start(
          weightKg: profile?.weightKg ?? 70.0,
          heightCm: profile?.heightCm ?? 170.0,
          gender: profile?.gender ?? 'male',
        );

        int hcSteps = 0;
        double hcCalories = 0;
        try {
          if (await _hc.available()) {
            final results =
                await Future.wait([_hc.stepsToday(), _hc.caloriesToday()]);
            hcSteps = results[0] as int;
            hcCalories = results[1] as double;
          }
        } catch (_) {}

        final pedoSteps = _pedo.todaySteps;
        final bestSteps = hcSteps > pedoSteps ? hcSteps : pedoSteps;
        final bestCalories =
            hcCalories > 0 ? hcCalories.round() : _pedo.caloriesBurned;

        // Unconditional — [PedometerService.todaySteps] is now always an
        // honest read of *today's* count (see its doc comment), so a
        // genuine 0 here means nothing measured yet today, not a sensor
        // that lost its count. Writing it through unconditionally is what
        // lets this self-correct a stale figure left over from a previous
        // day instead of silently declining to touch it. The old branch's
        // `forceSync()` fallback read the same field without that fix, which
        // was the other way a stale count reached the server.
        await MealService.setSteps(ref, uid, today, bestSteps,
            caloriesBurned: bestCalories);
      } catch (e, s) {
        await CrashLog.record('Step tracking failed: $e', s);
      }

      if (mounted) ref.invalidate(dailyLogProvider(today));
    } catch (e, s) {
      await CrashLog.record('Dashboard refresh failed: $e', s);
    } finally {
      _tracking = false;
      _lastTrackedAt = DateTime.now();
    }
  }

  /// Persists the night the tracker observed.
  ///
  /// Health Connect wins when it has something, because a watch measures sleep
  /// where this only infers it from screen state — but it stays silent for
  /// anyone without a wearable, which is why it can't be the only source. The
  /// screen-state estimate is what makes the Sleep ring work on a bare phone.
  Future<void> _recordSleep(String uid) async {
    // Nights the sampler banked while the app was closed. Without this pass a
    // night was only ever written if the dashboard happened to be opened
    // between waking and the next bedtime — miss that and it was gone.
    for (final past in await SleepTrackingService.history()) {
      if (!past.usable) continue;
      await MealService.setSleep(
        ref,
        uid,
        AppDateUtils.toDateOnly(past.date!),
        past.hours,
        interruptions: past.wakeUps,
        phonePickups: past.phonePickups,
        sleepStart: past.sleepStart,
        sleepEnd: past.sleepEnd,
      );
    }

    final night = await SleepTrackingService.lastNight();
    if (!night.usable) return;

    final day = AppDateUtils.toDateOnly(night.date!);
    final today = AppDateUtils.toDateOnly(DateTime.now());
    var hours = night.hours;
    // Only when the night is today's. `sleepHoursToday` reads from 18:00
    // yesterday, so it always describes the night that ended this morning —
    // during the evening the guard is already accruing *tomorrow's* night, and
    // applying this to that row would file last night's sleep under tomorrow.
    if (day == today) {
      try {
        if (await _hc.available()) {
          final measured = await _hc.sleepHoursToday();
          if (measured > 0) hours = measured;
        }
      } catch (_) {}
    }

    await MealService.setSleep(
      ref,
      uid,
      day,
      hours,
      interruptions: night.wakeUps,
      phonePickups: night.phonePickups,
      sleepStart: night.sleepStart,
      sleepEnd: night.sleepEnd,
    );
  }

  Future<void> _refresh(DateTime date) async {
    await _startTracking(force: true);
    // Pull-to-refresh is the user asking for server data, so try the network —
    // but the local reads below repaint either way, so this works offline too.
    final uid = SupabaseService.currentUserId;
    if (uid != null) await SyncService.onAppStart(uid);
    ref.read(dataRevisionProvider.notifier).state++;
    ref.invalidate(dailyLogProvider(date));
    ref.invalidate(mealsForDateProvider(date));
  }

  Future<void> _addWater(int ml, int currentMl) async {
    if (!await requireAccount(context, action: 'track your water')) return;
    final uid = SupabaseService.currentUserId;
    if (uid == null) return;
    final today = AppDateUtils.toDateOnly(DateTime.now());
    try {
      await MealService.addWater(ref, uid, today, ml, currentMl: currentMl);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't save that water — try again.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider).value;
    final date = ref.watch(selectedDateProvider);
    final log = ref.watch(dailyLogProvider(date));
    final meals = ref.watch(mealsForDateProvider(date));

    final waterMl = log?.waterMl ?? 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        // No offline banner. Working offline is a supported mode here, not a
        // fault — everything is written to Hive and synced when the connection
        // returns — so a red strip across the dashboard reported a problem the
        // user does not have. The one place offline genuinely blocks something
        // is the AI features, and OfflineAIWidget says so on those screens.
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _refresh(date),
                color: AppColors.primary,
                backgroundColor: AppColors.surfaceContainer,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.page,
                      AppSpacing.xs, AppSpacing.page, AppSpacing.navClearance),
                  children: [
                    _Header(
                        profile: profile,
                        streak: ref.watch(proteinStreakProvider)),
                    const SizedBox(height: AppSpacing.md),
                    // Both render nothing unless they have something to say.
                    WelcomeBackCard(name: profile?.name),
                    EnergyHeroCard(profile: profile, log: log),
                    const SizedBox(height: AppSpacing.gutter),
                    const UsualMealCard(),
                    const SizedBox(height: AppSpacing.md),
                    _WaterStepsRow(
                      profile: profile,
                      log: log,
                      pedo: _pedo,
                      waterMl: waterMl,
                      onAddWater: (ml) => _addWater(ml, waterMl),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    SectionHeading(
                      AppStrings.todaysMeals,
                      actionLabel: AppStrings.logFood,
                      onAction: () async {
                        if (!await requireAccount(context,
                            action: 'log a meal')) {
                          return;
                        }
                        if (context.mounted) context.push('/log-food');
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    // No loading/error branch: the list comes straight out of Hive,
                    // so it is either present or genuinely empty — never pending.
                    _MealsList(meals: meals),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Header ────────────────────────────────────────────────────────────────
class _Header extends StatelessWidget {
  const _Header({required this.profile, required this.streak});

  final UserProfile? profile;
  final int streak;

  static String _greeting(DateTime now) {
    final h = now.hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final first = profile?.name?.trim().split(RegExp(r'\s+')).first ?? '';

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                DateFormat('EEEE, d MMMM').format(now),
                style: AppText.bodySm(color: AppColors.onSurfaceVariant)
                    .copyWith(fontWeight: FontWeight.w500, fontSize: 13),
              ),
              const SizedBox(height: 2),
              Text(
                first.isEmpty ? _greeting(now) : '${_greeting(now)}, $first',
                style: AppText.headlineLg(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SyncStatusWidget(),
        const SizedBox(width: 8),
        _StreakBadge(streak: streak),
        const SizedBox(width: 10),
        ProfileBadge(
          name: profile?.name,
          avatarUrl: profile?.avatarUrl,
          size: 44,
          ringColor: AppColors.primary,
          onTap: () => context.push('/profile'),
        ),
      ],
    );
  }
}

/// Flame + day count, as an amber pill beside the greeting.
///
/// A soft glow breathes behind the flame whenever there's a streak to
/// protect, and the flame bumps once when [streak] ticks up — the only
/// moment the badge has something to celebrate, so that's the only moment it
/// moves beyond the idle glow.
class _StreakBadge extends StatefulWidget {
  const _StreakBadge({required this.streak});

  final int streak;

  @override
  State<_StreakBadge> createState() => _StreakBadgeState();
}

class _StreakBadgeState extends State<_StreakBadge>
    with TickerProviderStateMixin {
  late final AnimationController _breathe = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat();
  late final AnimationController _bump = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 380));

  @override
  void didUpdateWidget(covariant _StreakBadge old) {
    super.didUpdateWidget(old);
    if (widget.streak > old.streak) _bump.forward(from: 0);
  }

  @override
  void dispose() {
    _breathe.dispose();
    _bump.dispose();
    super.dispose();
  }

  /// Triangular pulse peaking at 35% through the bump, back to baseline by
  /// the end — a scale for the flame, an inverted one (dip then recover) for
  /// the text.
  double _peak(double t) => t <= 0.35 ? t / 0.35 : 1 - (t - 0.35) / 0.65;

  void _showDetail() {
    // The element can be torn down between a tap starting and this callback
    // running — a rebuild racing the gesture, or (as seen in Diagnostics) the
    // app itself getting force-stopped mid-tap. Looking up the ScaffoldMessenger
    // on a deactivated element throws, so this is not optional.
    if (!mounted) return;
    final n = widget.streak;
    final message = n > 0
        ? "$n day${n == 1 ? '' : 's'} streak — you've hit your protein goal "
            '$n day${n == 1 ? '' : 's'} running.'
        : 'No streak yet — hit your protein goal today to start one.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasStreak = widget.streak > 0;

    const fg = AppColors.onSecondaryFixedVariant;

    return Semantics(
      button: true,
      label: hasStreak ? '${widget.streak} day streak' : 'No streak yet',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: _showDetail,
        behavior: HitTestBehavior.opaque,
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
          decoration: BoxDecoration(
            color: AppColors.secondaryFixed,
            borderRadius: AppRadius.pill,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (hasStreak)
                      AnimatedBuilder(
                        animation: _breathe,
                        builder: (context, _) {
                          final t = _breathe.value;
                          return Container(
                            width: 15 + 9 * t,
                            height: 15 + 9 * t,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.secondaryContainer
                                  .withValues(alpha: (1 - t) * 0.5),
                            ),
                          );
                        },
                      ),
                    AnimatedBuilder(
                      animation: _bump,
                      builder: (context, child) => Transform.scale(
                        scale: 1 + 0.5 * _peak(_bump.value),
                        child: child,
                      ),
                      child: const Icon(Icons.local_fire_department_rounded,
                          color: fg, size: 16),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 2),
              AnimatedBuilder(
                animation: _bump,
                builder: (context, child) => Opacity(
                  opacity: 1 - 0.5 * _peak(_bump.value),
                  child: child,
                ),
                child: Text(
                  hasStreak
                      ? '${widget.streak} day${widget.streak == 1 ? '' : 's'}'
                      : 'Start',
                  style: AppText.bodyBold(color: fg).copyWith(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Carousel card 1: energy & macros ──────────────────────────────────────

// ── Water and steps ───────────────────────────────────────────────────────
/// The two compact cards under the hero: water (tap to reveal quick-add) and
/// steps.
class _WaterStepsRow extends StatelessWidget {
  const _WaterStepsRow({
    required this.profile,
    required this.log,
    required this.pedo,
    required this.waterMl,
    required this.onAddWater,
  });

  final UserProfile? profile;
  final DailyLog? log;
  final PedometerService pedo;
  final int waterMl;
  final ValueChanged<int> onAddWater;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _WaterTile(
            ml: waterMl,
            goalMl: profile?.waterGoalMl ?? 2500,
            onAdd: onAddWater,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: _StepsTile(profile: profile, log: log, pedo: pedo)),
      ],
    );
  }
}

String _litres(num ml) {
  final l = ml / 1000;
  return l == l.roundToDouble() ? '${l.round()}' : l.toStringAsFixed(1);
}

class _WaterTile extends StatefulWidget {
  const _WaterTile(
      {required this.ml, required this.goalMl, required this.onAdd});

  final int ml;
  final int goalMl;
  final ValueChanged<int> onAdd;

  @override
  State<_WaterTile> createState() => _WaterTileState();
}

class _WaterTileState extends State<_WaterTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final frac = widget.goalMl <= 0 ? 0.0 : widget.ml / widget.goalMl;
    return Semantics(
      button: true,
      label:
          'Water, ${_litres(widget.ml)} of ${_litres(widget.goalMl)} litres. '
          'Tap to add water.',
      child: GestureDetector(
        onTap: () => setState(() => _open = !_open),
        behavior: HitTestBehavior.opaque,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: AppRadius.cardR,
              boxShadow: AppColors.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.water_drop_outlined,
                        size: 16, color: AppColors.waterBlue),
                    const SizedBox(width: 8),
                    Text('Water',
                        style: AppText.bodyBold(color: AppColors.waterBlue)
                            .copyWith(fontSize: 13)),
                  ],
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: _litres(widget.ml)),
                      TextSpan(
                        text: ' / ${_litres(widget.goalMl)} L',
                        style: AppText.body(color: AppColors.mutedInk),
                      ),
                    ]),
                    style: AppText.number(size: 24),
                  ),
                ),
                const SizedBox(height: 8),
                SpecBar(
                    value: frac,
                    fill: AppColors.waterFill,
                    track: AppColors.waterTint),
                if (_open) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final ml in const [250, 500])
                        AppChip(
                          label: '+$ml',
                          outlined: true,
                          onTap: () => widget.onAdd(ml),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StepsTile extends StatelessWidget {
  const _StepsTile(
      {required this.profile, required this.log, required this.pedo});

  final UserProfile? profile;
  final DailyLog? log;
  final PedometerService pedo;

  static String _thousands(int v) {
    final s = v.toString();
    if (s.length <= 3) return s;
    return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
  }

  @override
  Widget build(BuildContext context) {
    final dbSteps = log?.steps ?? 0;
    final goal = profile?.stepsGoal ?? 10000;

    return StreamBuilder<int>(
      stream: PedometerService.stepsController.stream,
      initialData: pedo.todaySteps > 0 ? pedo.todaySteps : dbSteps,
      builder: (context, snap) {
        // Monotonic, same rule as MealService.setSteps: a lower reading is a
        // source that lost its count, not a correction.
        final steps = math.max(snap.data ?? 0, dbSteps);
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: AppRadius.cardR,
            boxShadow: AppColors.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.show_chart_rounded,
                      size: 16, color: AppColors.deepGreen),
                  const SizedBox(width: 8),
                  Text('Steps',
                      style: AppText.bodyBold(color: AppColors.deepGreen)
                          .copyWith(fontSize: 13)),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: _thousands(steps)),
                    TextSpan(
                      text: ' / ${(goal / 1000).round()}k',
                      style: AppText.body(color: AppColors.mutedInk),
                    ),
                  ]),
                  style: AppText.number(size: 24),
                ),
              ),
              const SizedBox(height: 8),
              SpecBar(value: goal <= 0 ? 0 : steps / goal),
            ],
          ),
        );
      },
    );
  }
}

// ── Meals ─────────────────────────────────────────────────────────────────
/// One row per logged meal: icon tile, name, slot and time, kcal and protein.
class _MealsList extends ConsumerWidget {
  const _MealsList({required this.meals});

  final List<Meal> meals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (meals.isEmpty) {
      return const DashedEmptyCard(
          message: 'Nothing logged yet. Tap the camera to start.');
    }
    final slots = ref.watch(mealScheduleProvider);
    final sorted = [...meals]..sort((a, b) =>
        (a.loggedAt ?? DateTime(0)).compareTo(b.loggedAt ?? DateTime(0)));

    return Column(
      children: [
        for (final m in sorted)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: AppRadius.cardR,
                boxShadow: AppColors.cardShadow,
              ),
              child: Row(
                children: [
                  IconTile(MealSlotStyle.icon(m.mealType,
                      label: MealScheduleService.labelFor(slots, m.mealType))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.foodName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.bodyBold().copyWith(fontSize: 15)),
                        Text(
                          [
                            MealScheduleService.labelFor(slots, m.mealType),
                            if (m.loggedAt != null)
                              TimeOfDay.fromDateTime(m.loggedAt!.toLocal())
                                  .format(context),
                          ].join(' · '),
                          style: AppText.bodySm(color: AppColors.mutedInk),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('${m.calories} kcal',
                          style: AppText.bodyBold().copyWith(fontSize: 15)),
                      Text('${m.proteinG.round()} g protein',
                          style: AppText.bodySm(color: AppColors.amberInk)
                              .copyWith(fontWeight: FontWeight.w600)),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
