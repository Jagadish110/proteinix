import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/require_account.dart';
import '../../core/utils/technical_issue.dart';
import '../../models/daily_log.dart';
import '../../models/sleep_result.dart';
import '../../providers/auth_provider.dart';
import '../../providers/daily_log_provider.dart';
import '../../services/local_db_service.dart';
import '../../services/sleep_tracking_service.dart';
import '../../services/supabase_service.dart';
import '../../widgets/sleep_cycle_switch.dart';
import '../../widgets/ui/ui.dart';
import '../auth/auth_shell.dart';

/// The full sleep record: last night in detail, the week behind it, and the
/// schedule.
///
/// The dashboard card stays the control — set two times, switch it on — and
/// this is where the reading happens. Splitting them that way keeps the
/// dashboard from growing a chart nobody looks at daily, and gives the numbers
/// somewhere to live that isn't a 312px carousel slot.
class SleepScreen extends ConsumerStatefulWidget {
  const SleepScreen({super.key});

  @override
  ConsumerState<SleepScreen> createState() => _SleepScreenState();
}

class _SleepScreenState extends ConsumerState<SleepScreen>
    with WidgetsBindingObserver {
  SleepTrackingStatus _status = SleepTrackingStatus.defaults;
  SleepNight _night = SleepNight.none;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final status = await SleepTrackingService.status();
    final night = await SleepTrackingService.lastNight();
    if (!mounted) return;
    setState(() {
      _status = status;
      _night = night;
    });
    await _saveNights(night);
  }

  /// Writes every night the tracker holds into the daily log.
  ///
  /// The night used to be saved only when the dashboard happened to be open
  /// after waking; opening this screen is just as good a moment, and the write
  /// is monotonic, so repeating it costs nothing. Without it a night could be
  /// tracked, shown here live, and still missing from the week and Progress.
  Future<void> _saveNights(SleepNight current) async {
    final uid = SupabaseService.currentUserId;
    if (uid == null) return;
    try {
      for (final n in [...await SleepTrackingService.history(), current]) {
        if (!n.usable || n.date == null || !mounted) continue;
        await MealService.setSleep(
          ref,
          uid,
          AppDateUtils.toDateOnly(n.date!),
          n.hours,
          interruptions: n.wakeUps,
          phonePickups: n.phonePickups,
          sleepStart: n.sleepStart,
          sleepEnd: n.sleepEnd,
        );
      }
    } catch (_) {
      // Not saving must never stop the screen from showing the night.
    }
  }

  Future<void> _pickTime({required bool bedtime}) async {
    final current = bedtime ? _status.bedtime : _status.wake;
    final parts = current.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? (bedtime ? 22 : 6),
        minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 30,
      ),
      // Without this, the picker inherits the phone's system clock format —
      // a device set to 24-hour time got a 24-hour dial with no AM/PM toggle
      // at all. Every time in this screen renders 12-hour with AM/PM
      // (formatTime below, the "10:30 PM" defaults), so the picker that sets
      // them needs to match regardless of the device's own clock setting.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
        child: child!,
      ),
    );
    if (picked == null) return;

    final hhmm = '${picked.hour.toString().padLeft(2, '0')}:'
        '${picked.minute.toString().padLeft(2, '0')}';
    final nextBed = bedtime ? hhmm : _status.bedtime;
    final nextWake = bedtime ? _status.wake : hhmm;

    if (nextBed == nextWake) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sleep and wake times must differ.')),
      );
      return;
    }

    final uid = SupabaseService.currentUserId;
    try {
      // Re-arm rather than just save when tracking is on: the alarms already
      // scheduled point at the old times, so saving alone would show the new
      // window here while the sampler still ran on the previous one.
      if (_status.armed) {
        await SleepTrackingService.start(
            bedtime: nextBed, wake: nextWake, userId: uid);
      } else {
        await SleepTrackingService.saveSchedule(
            bedtime: nextBed, wake: nextWake, userId: uid);
      }
    } catch (_) {
      // Non-Android host; the times are still saved locally.
    }
    await _load();
  }

  Future<void> _toggle(bool on) async {
    if (_busy) return;
    if (!await requireAccount(context, action: 'track your sleep')) return;
    setState(() => _busy = true);
    final uid = SupabaseService.currentUserId;
    try {
      if (on) {
        await SleepTrackingService.start(
            bedtime: _status.bedtime, wake: _status.wake, userId: uid);
      } else {
        await SleepTrackingService.stop(userId: uid);
      }
    } catch (e, s) {
      if (mounted) {
        showTechnicalIssueSnack(
          context,
          action: on ? 'start sleep tracking' : 'stop sleep tracking',
          reportContext: 'sleep_toggle',
          error: e,
          stack: s,
        );
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await _load();
  }

  /// Last night as a scored result, preferring the log over the live reading.
  ///
  /// The log is what was actually saved and may hold a Health Connect figure
  /// that beats the sampler's estimate; the live reading covers the window
  /// still in progress, before anything has been written.
  SleepResult? _lastNight(DailyLog? log) {
    if (log != null && log.sleepHrs > 0) {
      return SleepResult(
        sleepHours: log.sleepHrs,
        interruptions: log.sleepInterruptions,
        phonePickups: log.phonePickups,
        date: log.date,
        sleepStart: log.sleepStart,
        sleepEnd: log.sleepEnd,
      );
    }
    if (_night.isEmpty) return null;
    return SleepResult(
      sleepHours: _night.hours,
      interruptions: _night.interruptions,
      phonePickups: _night.phonePickups,
      date: _night.date!,
      sleepStart: _night.sleepStart,
      sleepEnd: _night.sleepEnd,
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = AppDateUtils.toDateOnly(DateTime.now());
    final log = ref.watch(dailyLogProvider(today));
    final profile = ref.watch(profileProvider).value;
    final result = _lastNight(log);
    final goal = profile?.sleepGoalHrs ?? 8;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          color: AppColors.deepGreen,
          backgroundColor: AppColors.card,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.page, 12, AppSpacing.page, AppSpacing.lg),
            children: [
              Row(
                children: [
                  // A morning-report tap lands here with `go`, leaving nothing
                  // to pop; fall back to Home rather than a dead button.
                  RoundBackButton(
                      onTap: () => context.canPop()
                          ? context.pop()
                          : context.go('/home')),
                  const SizedBox(width: 12),
                  Text('Sleep', style: AppText.headlineLg()),
                ],
              ),
              const SizedBox(height: 14),
              _HeroCard(
                result: result,
                status: _status,
                night: _night,
              ),
              if (result != null) ...[
                const SizedBox(height: 14),
                _NightCard(result: result),
              ],
              const SizedBox(height: 14),
              _WeekCard(goalHrs: goal),
              const SizedBox(height: 14),
              _TipCard(result: result, status: _status),
              const SizedBox(height: 14),
              _ScheduleCard(
                status: _status,
                busy: _busy,
                onPickBedtime: () => _pickTime(bedtime: true),
                onPickWake: () => _pickTime(bedtime: false),
                onToggle: _toggle,
              ),
              const SizedBox(height: AppSpacing.sm),
              const _Disclaimer(),
            ],
          ),
        ),
      ),
    );
  }
}

/// "7h 12m" from fractional hours.
String _hm(double hours) {
  final mins = (hours * 60).round();
  return '${mins ~/ 60}h ${(mins % 60).toString().padLeft(2, '0')}m'
      .replaceAll(' 0', ' ');
}

String _dur(Duration d) {
  final m = d.inMinutes;
  return m >= 60 ? '${m ~/ 60}h ${m % 60}m' : '${m}m';
}

/// "11:20 pm"
String? _clock(DateTime? at) {
  if (at == null) return null;
  final h = at.hour % 12 == 0 ? 12 : at.hour % 12;
  return '$h:${at.minute.toString().padLeft(2, '0')} '
      '${at.hour < 12 ? 'am' : 'pm'}';
}

// ── Last night ────────────────────────────────────────────────────────────
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.result,
    required this.status,
    required this.night,
  });

  final SleepResult? result;
  final SleepTrackingStatus status;
  final SleepNight night;

  @override
  Widget build(BuildContext context) {
    final r = result;
    if (r == null) {
      return HeroCard(
        color: AppColors.sleepHero,
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('LAST NIGHT',
                style: AppText.labelCaps(color: const Color(0xFFD4C9FF))),
            const SizedBox(height: AppSpacing.sm),
            Text(
              // A night that was watched and came back under the floor is not
              // a night that went unwatched; name the figure and the bar.
              night.belowMinimum
                  ? 'Watched ${night.observedLabel} of sleep so far — a night '
                      'has to reach ${night.minimumLabel} before it counts, so '
                      'there is nothing to score yet.'
                  : status.armed
                      ? 'Nothing recorded yet. Your first night will appear here '
                          'after ${SleepTrackingService.formatTime(status.wake, 'your wake time')}.'
                      : 'Sleep tracking is off. Switch it on below and your first '
                          'night will appear here tomorrow morning.',
              style: AppText.body(color: Colors.white),
            ),
          ],
        ),
      );
    }

    final bed = _clock(r.sleepStart) ??
        SleepTrackingService.formatTime(status.bedtime, '—').toLowerCase();
    final woke = _clock(r.sleepEnd) ??
        SleepTrackingService.formatTime(status.wake, '—').toLowerCase();

    Widget pill(String text) => Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.sleepTint,
            borderRadius: AppRadius.pill,
          ),
          child: Text(text,
              style: AppText.bodySm(color: AppColors.sleepHero)
                  .copyWith(fontWeight: FontWeight.w700)),
        );

    return HeroCard(
      color: AppColors.sleepHero,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('LAST NIGHT',
              style: AppText.labelCaps(color: const Color(0xFFD4C9FF))),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(r.durationLabel,
                style: AppText.number(color: Colors.white, size: 52)),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              Text('Bed $bed',
                  style: AppText.bodySm(color: const Color(0xFFD4C9FF))),
              Text('Woke $woke',
                  style: AppText.bodySm(color: const Color(0xFFD4C9FF))),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              pill('Score ${r.sleepScore}'),
              pill(r.scoreLabel),
            ],
          ),
          if (night.status == SleepNightStatus.partial && !night.isEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'Checks stopped early last night, so this is a minimum. '
              'Exempting Proteinix from battery optimisation helps.',
              style: AppText.bodySm(color: AppColors.amberSoft),
            ),
          ],
        ],
      ),
    );
  }
}

/// What the phone can actually see of the night: time asleep against time
/// awake in bed, plus the counts behind the score. (Sleep *stages* need a
/// wearable; the phone measures screen activity, so that is what is shown.)
class _NightCard extends StatelessWidget {
  const _NightCard({required this.result});

  final SleepResult result;

  @override
  Widget build(BuildContext context) {
    final awake = result.timeAwake;
    final asleepMin = (result.sleepHours * 60).round();
    final awakeMin = awake?.inMinutes ?? 0;

    Widget stat(String label, String value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppText.bodySm(color: AppColors.mutedInk)),
              const SizedBox(height: 2),
              Text(value, style: AppText.headlineMd()),
            ],
          ),
        );

    return TerraCard(
      padding: const EdgeInsets.all(20),
      radius: AppRadius.hero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('THE NIGHT', style: AppText.labelCaps()),
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: asleepMin <= 0 ? 1 : asleepMin,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.sleepHero,
                      borderRadius: BorderRadius.horizontal(
                        left: const Radius.circular(10),
                        right: Radius.circular(awakeMin > 0 ? 4 : 10),
                      ),
                    ),
                  ),
                ),
                if (awakeMin > 0) ...[
                  const SizedBox(width: 4),
                  Expanded(
                    flex: awakeMin,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: AppColors.amber,
                        borderRadius: BorderRadius.horizontal(
                            left: Radius.circular(4),
                            right: Radius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Asleep ${_hm(result.sleepHours)}',
                  style: AppText.bodySm(color: AppColors.mutedInk)),
              if (awake != null)
                Text('Awake ${_dur(awake)}',
                    style: AppText.bodySm(color: AppColors.mutedInk)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              stat('Wake-ups', '${result.interruptions}'),
              stat('Phone pickups', '${result.phonePickups}'),
              stat('Score', '${result.sleepScore}'),
            ],
          ),
        ],
      ),
    );
  }
}

// ── The week ──────────────────────────────────────────────────────────────
/// Seven nights of sleep. Drawn from Hive directly: seven point reads of local
/// data, and a chart that only changes once a night.
class _WeekCard extends ConsumerWidget {
  const _WeekCard({required this.goalHrs});

  final double goalHrs;

  static const _labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _lavender = Color(0xFFB7A3F5);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Re-read whenever anything writes, so a night recorded while this screen
    // is open lands on the chart.
    ref.watch(dataRevisionProvider);

    final uid = SupabaseService.currentUserId;
    final today = AppDateUtils.toDateOnly(DateTime.now());
    final days = List.generate(7, (i) => today.subtract(Duration(days: 6 - i)));
    final hours = [
      for (final d in days)
        uid == null
            ? 0.0
            : (LocalDBService.getDailyLog(uid, d)?.sleepHrs ?? 0.0)
    ];

    final measured = hours.where((h) => h > 0).toList();
    final average = measured.isEmpty
        ? 0.0
        : measured.reduce((a, b) => a + b) / measured.length;
    // Always at least the goal, so a run of short nights doesn't rescale into
    // looking like good ones.
    final peak = [goalHrs, ...hours].reduce((a, b) => a > b ? a : b);

    Color colour(double h, bool isToday) {
      if (h <= 0) return AppColors.track;
      if (isToday) return AppColors.sleepHero;
      if (h >= 7) return AppColors.sleepViolet;
      if (h >= 6) return _lavender;
      return AppColors.amber;
    }

    return TerraCard(
      padding: const EdgeInsets.all(20),
      radius: AppRadius.hero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('THIS WEEK', style: AppText.labelCaps()),
          const SizedBox(height: 14),
          SizedBox(
            height: 110,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: 28,
                        // A night with no data is a gap in the record, not
                        // zero hours: it draws as a short empty track.
                        height: hours[i] > 0
                            ? (110 * (hours[i] / peak)).clamp(8.0, 110.0)
                            : 8,
                        decoration: BoxDecoration(
                          color: colour(hours[i], i == 6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: Text(
                      _labels[days[i].weekday - 1],
                      style: AppText.bodySm(
                              color:
                                  i == 6 ? AppColors.ink : AppColors.mutedInk)
                          .copyWith(
                              fontWeight:
                                  i == 6 ? FontWeight.w700 : FontWeight.w400),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            measured.isEmpty
                ? 'No nights recorded yet. Your goal is ${goalHrs.toStringAsFixed(0)} h.'
                : 'Average ${_hm(average)}. Your goal is ${goalHrs.toStringAsFixed(0)} h.',
            style: AppText.bodySm(color: AppColors.mutedInk),
          ),
        ],
      ),
    );
  }
}

/// One line that follows from the numbers, never from a guess.
class _TipCard extends StatelessWidget {
  const _TipCard({required this.result, required this.status});

  final SleepResult? result;
  final SleepTrackingStatus status;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final text = r == null
        ? 'Switch tracking on below and your first night will show up here.'
        : r.sleepHours < 7
            ? 'Short nights make you hungrier. Add 25 g protein at breakfast '
                'on days you sleep under 7 h.'
            : 'A steady bedtime helps more than a long lie-in. Keep tonight '
                'close to ${SleepTrackingService.formatTime(status.bedtime, 'your bedtime').toLowerCase()}.';
    return TerraCard(
      child: Row(
        children: [
          const IconTile(Icons.chat_bubble_outline_rounded,
              tone: TileTone.violet),
          const SizedBox(width: 14),
          Expanded(
            child: Text(text,
                style: AppText.body().copyWith(fontSize: 14, height: 1.45)),
          ),
        ],
      ),
    );
  }
}

// ── The schedule: bedtime, wake time and the tracking switch ─────────────
class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.status,
    required this.busy,
    required this.onPickBedtime,
    required this.onPickWake,
    required this.onToggle,
  });

  final SleepTrackingStatus status;
  final bool busy;
  final VoidCallback onPickBedtime;
  final VoidCallback onPickWake;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return TerraCard(
      padding: const EdgeInsets.all(20),
      radius: AppRadius.hero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('SCHEDULE', style: AppText.labelCaps())),
              Text(status.phase.label.toUpperCase(),
                  style: AppText.labelCaps(color: AppColors.sleepViolet)),
            ],
          ),
          const SizedBox(height: 8),
          _row(
            icon: Icons.bedtime_outlined,
            tone: TileTone.violet,
            label: 'Bedtime',
            value: SleepTrackingService.formatTime(status.bedtime, '10:30 PM'),
            onTap: onPickBedtime,
          ),
          const Divider(color: AppColors.line, height: 8),
          _row(
            icon: Icons.wb_sunny_outlined,
            tone: TileTone.amber,
            label: 'Wake time',
            value: SleepTrackingService.formatTime(status.wake, '06:30 AM'),
            onTap: onPickWake,
          ),
          const SizedBox(height: 12),
          // The same control the dashboard used to carry, so tracking is one
          // switch with one meaning.
          SleepCycleSwitch(
            status: status,
            busy: busy,
            onChanged: busy ? (_) {} : onToggle,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Nothing runs outside these hours — the night opens at your '
            'bedtime and closes itself at your wake time.',
            style: AppText.bodySm(color: AppColors.mutedInk),
          ),
        ],
      ),
    );
  }

  Widget _row({
    required IconData icon,
    required TileTone tone,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) =>
      GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Row(
            children: [
              IconTile(icon, tone: tone, size: 40),
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: AppText.bodyBold())),
              Text(value, style: AppText.bodyBold()),
              const SizedBox(width: 6),
              const Icon(Icons.edit_outlined,
                  color: AppColors.mutedInk, size: 16),
            ],
          ),
        ),
      );
}

/// What the numbers can and cannot see. Always visible: the sampler reads the
/// screen every 15 minutes, so a brief pickup leaves no trace and a wake-up
/// count of zero on a night the user remembers waking would otherwise look like
/// a bug.
class _Disclaimer extends StatelessWidget {
  const _Disclaimer();

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded,
              color: AppColors.mutedInk, size: 15),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Measured every 15 minutes, so brief pickups can be missed.',
              style: AppText.bodySm(color: AppColors.mutedInk),
            ),
          ),
        ],
      );
}
