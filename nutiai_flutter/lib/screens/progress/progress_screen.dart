import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_utils.dart';
import '../../models/local/local_daily_log.dart';
import '../../models/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/daily_log_provider.dart';
import '../../services/local_db_service.dart';
import '../../services/supabase_service.dart';
import '../../widgets/ui/ui.dart';

enum ProgressRange {
  week('Week', 7),
  month('Month', 30),
  quarter('3 months', 90);

  const ProgressRange(this.label, this.days);
  final String label;
  final int days;
}

/// Progress: protein first, then weight, then the streak and average calories.
/// Everything is read from the local database, so it works offline.
class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressState();
}

class _ProgressState extends ConsumerState<ProgressScreen> {
  ProgressRange _range = ProgressRange.week;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider).value;
    // Re-read Hive whenever a sync writes new rows.
    ref.watch(dataRevisionProvider);
    final streak = ref.watch(proteinStreakProvider);

    final uid = SupabaseService.currentUserId;
    final today = AppDateUtils.toDateOnly(DateTime.now());
    final days = [
      for (var i = _range.days - 1; i >= 0; i--)
        today.subtract(Duration(days: i))
    ];
    final byDay = <String, LocalDailyLog>{};
    if (uid != null) {
      for (final l in LocalDBService.getLogsForRange(uid, days.first, today)) {
        byDay[LocalDailyLog.isoDate(l.date)] = l;
      }
    }
    final kcal = [
      for (final d in days)
        byDay[LocalDailyLog.isoDate(d)]?.caloriesConsumed ?? 0
    ].where((k) => k > 0).toList();
    final avgKcal =
        kcal.isEmpty ? null : kcal.reduce((a, b) => a + b) ~/ kcal.length;

    // Weight points inside the range, oldest first.
    final history =
        uid == null ? const [] : LocalDBService.getWeightHistory(uid);
    final weights = <(DateTime, double)>[
      for (final w in history)
        if (!AppDateUtils.toDateOnly(w.date).isBefore(days.first))
          (AppDateUtils.toDateOnly(w.date), w.weightKg)
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final latestWeight =
        history.isNotEmpty ? history.first.weightKg : profile?.weightKg;
    final delta =
        weights.length >= 2 ? weights.last.$2 - weights.first.$2 : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.page, 16, AppSpacing.page, AppSpacing.navClearance),
          children: [
            Row(
              children: [
                Expanded(child: Text('Progress', style: AppText.headlineLg())),
                AppChip(
                  label: 'Sleep',
                  icon: Icons.bedtime_outlined,
                  onTap: () => context.push('/sleep'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in ProgressRange.values)
                  AppChip(
                    label: r.label,
                    selected: r == _range,
                    onTap: () => setState(() => _range = r),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            _MetricPager(days: days, byDay: byDay, profile: profile),
            const SizedBox(height: 14),
            _WeightCard(
              latest: latestWeight,
              delta: delta,
              points: weights,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    label: 'Streak',
                    value: '$streak ${streak == 1 ? 'day' : 'days'}',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    label: 'Avg calories',
                    value: avgKcal == null
                        ? '—'
                        : NumberFormat.decimalPattern().format(avgKcal),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// What the swipeable chart can show. Protein is first: it is the number the
/// app is about.
enum ProgressMetric {
  protein('Protein'),
  water('Water'),
  steps('Steps'),
  sleep('Sleep');

  const ProgressMetric(this.label);
  final String label;

  double value(LocalDailyLog? l) => l == null
      ? 0
      : switch (this) {
          ProgressMetric.protein => l.proteinG,
          ProgressMetric.water => l.waterMl.toDouble(),
          ProgressMetric.steps => l.steps.toDouble(),
          ProgressMetric.sleep => l.sleepHrs,
        };

  double goal(UserProfile? p) => switch (this) {
        ProgressMetric.protein => p?.proteinGoalG ?? 110,
        ProgressMetric.water => (p?.waterGoalMl ?? 2500).toDouble(),
        ProgressMetric.steps => (p?.stepsGoal ?? 10000).toDouble(),
        ProgressMetric.sleep => p?.sleepGoalHrs ?? 8,
      };

  /// Bars that reached the goal, and the ones that did not.
  Color get hit => switch (this) {
        ProgressMetric.protein => AppColors.deepGreen,
        ProgressMetric.water => AppColors.waterBlue,
        ProgressMetric.steps => AppColors.greenMid,
        ProgressMetric.sleep => AppColors.sleepViolet,
      };

  Color get miss => switch (this) {
        ProgressMetric.protein => AppColors.mint,
        ProgressMetric.water => const Color(0xFFA9CDEE),
        ProgressMetric.steps => AppColors.mint,
        ProgressMetric.sleep => const Color(0xFFB7A3F5),
      };

  String format(double v) => switch (this) {
        ProgressMetric.protein => '${v.round()} g',
        ProgressMetric.water => '${(v / 1000).toStringAsFixed(1)} L',
        ProgressMetric.steps => NumberFormat.decimalPattern().format(v.round()),
        ProgressMetric.sleep => '${v.toStringAsFixed(1)} h',
      };
}

/// The first card: protein, water, steps and sleep, one swipe apart. Dots
/// underneath say how many there are.
class _MetricPager extends StatefulWidget {
  const _MetricPager(
      {required this.days, required this.byDay, required this.profile});

  final List<DateTime> days;
  final Map<String, LocalDailyLog> byDay;
  final UserProfile? profile;

  @override
  State<_MetricPager> createState() => _MetricPagerState();
}

class _MetricPagerState extends State<_MetricPager> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Grown with the text scale: the card is mostly text, and clamping the
    // scale inside it would override an accessibility setting.
    final height =
        312 * MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.4);
    return Column(
      children: [
        SizedBox(
          height: height,
          child: PageView(
            controller: _controller,
            onPageChanged: (i) => setState(() => _page = i),
            children: [
              for (final m in ProgressMetric.values)
                _MetricCard(
                  metric: m,
                  days: widget.days,
                  values: [
                    for (final d in widget.days)
                      m.value(widget.byDay[LocalDailyLog.isoDate(d)])
                  ],
                  goal: m.goal(widget.profile),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < ProgressMetric.values.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 22 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color:
                      i == _page ? AppColors.deepGreen : AppColors.lineStrong,
                  borderRadius: AppRadius.pill,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.metric,
    required this.days,
    required this.values,
    required this.goal,
  });

  final ProgressMetric metric;
  final List<DateTime> days;
  final List<double> values;
  final double goal;

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final week = days.length <= 7;
    final logged = values.where((v) => v > 0).toList();
    final average =
        logged.isEmpty ? 0.0 : logged.reduce((a, b) => a + b) / logged.length;
    final metDays = values.where((v) => goal > 0 && v >= goal).length;
    final top = [goal, ...values].reduce((a, b) => a > b ? a : b) * 1.15;

    return Padding(
      // Breathing room between pages so a neighbouring card's edge never
      // touches this one mid-swipe.
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: TerraCard(
        padding: const EdgeInsets.all(20),
        radius: AppRadius.hero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${metric.label.toUpperCase()}, LAST ${days.length} DAYS',
                          style: AppText.labelCaps()),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(TextSpan(children: [
                          TextSpan(
                              text: '${metric.format(average)} ',
                              style: AppText.number(size: 28)),
                          TextSpan(
                              text: 'average',
                              style: AppText.bodySm(color: AppColors.mutedInk)),
                        ])),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SpecTag('$metDays of ${days.length} days', kind: TagKind.free),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: BarChart(
                BarChartData(
                  maxY: top <= 0 ? 1 : top,
                  minY: 0,
                  alignment: BarChartAlignment.spaceAround,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: week,
                        reservedSize: 28,
                        getTitlesWidget: (v, _) {
                          final i = v.toInt();
                          if (i < 0 || i >= days.length) {
                            return const SizedBox.shrink();
                          }
                          final isToday = i == days.length - 1;
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              _letters[days[i].weekday - 1],
                              style: AppText.bodySm(
                                      color: isToday
                                          ? AppColors.ink
                                          : AppColors.mutedInk)
                                  .copyWith(
                                      fontWeight: isToday
                                          ? FontWeight.w700
                                          : FontWeight.w400),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(enabled: false),
                  extraLinesData: ExtraLinesData(horizontalLines: [
                    HorizontalLine(
                      y: goal,
                      color: AppColors.amber,
                      strokeWidth: 2,
                      dashArray: [6, 5],
                    ),
                  ]),
                  barGroups: [
                    for (var i = 0; i < days.length; i++)
                      BarChartGroupData(x: i, barRods: [
                        BarChartRodData(
                          toY: values[i],
                          width: week ? 26 : (days.length <= 30 ? 7 : 3),
                          borderRadius: BorderRadius.circular(week ? 8 : 3),
                          color: goal > 0 && values[i] >= goal
                              ? metric.hit
                              : metric.miss,
                        ),
                      ]),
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

class _WeightCard extends StatelessWidget {
  const _WeightCard({
    required this.latest,
    required this.delta,
    required this.points,
  });

  final double? latest;
  final double? delta;
  final List<(DateTime, double)> points;

  @override
  Widget build(BuildContext context) {
    final start = points.isEmpty ? DateTime.now() : points.first.$1;
    final spots = [
      for (final p in points)
        FlSpot(p.$1.difference(start).inDays.toDouble(), p.$2)
    ];
    final ys = points.map((p) => p.$2);
    final minY = ys.isEmpty ? 0.0 : ys.reduce((a, b) => a < b ? a : b) - 1;
    final maxY = ys.isEmpty ? 1.0 : ys.reduce((a, b) => a > b ? a : b) + 1;

    return TerraCard(
      padding: const EdgeInsets.all(20),
      radius: AppRadius.hero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('WEIGHT', style: AppText.labelCaps()),
                    const SizedBox(height: 4),
                    Text(
                      latest == null ? '—' : '${latest!.toStringAsFixed(1)} kg',
                      style: AppText.number(size: 28),
                    ),
                  ],
                ),
              ),
              if (delta != null)
                SpecTag(
                  '${delta! >= 0 ? '+' : ''}${delta!.toStringAsFixed(1)} kg',
                  kind: TagKind.free,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (spots.length < 2)
            Text(
              'Log your weight in a couple of check-ins and the trend shows '
              'up here.',
              style: AppText.bodySm(color: AppColors.mutedInk),
            )
          else
            SizedBox(
              height: 100,
              child: LineChart(
                LineChartData(
                  minY: minY,
                  maxY: maxY,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: const FlTitlesData(show: false),
                  lineTouchData: const LineTouchData(enabled: false),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: AppColors.deepGreen,
                      barWidth: 3,
                      dotData: FlDotData(
                        show: true,
                        checkToShowDot: (spot, _) => spot == spots.last,
                        getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                          radius: 5,
                          color: AppColors.amber,
                          strokeWidth: 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: AppText.labelCaps()),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: AppText.number(size: 26)),
            ),
          ],
        ),
      );
}
