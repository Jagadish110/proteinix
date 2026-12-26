import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_utils.dart';
import '../../models/daily_log.dart';
import '../../models/meal.dart';
import '../../models/meal_slot.dart';
import '../../providers/meal_schedule_provider.dart';
import '../../services/meal_schedule_service.dart';
import '../../models/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/daily_log_provider.dart';
import '../../services/supabase_service.dart';
import '../../widgets/ui/ui.dart';

/// Meals tab: a week strip, the day's energy and macro bars, then one white
/// section per meal slot.
class NutritionScreen extends ConsumerWidget {
  const NutritionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final date = ref.watch(selectedDateProvider);
    final profile = ref.watch(profileProvider).value;
    final log = ref.watch(dailyLogProvider(date));
    final meals = ref.watch(mealsForDateProvider(date));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.page, 16, AppSpacing.page, AppSpacing.navClearance),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Meals', style: AppText.headlineLg()),
                CircleIconButton(
                  icon: Icons.calendar_today_rounded,
                  color: AppColors.ink,
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2024),
                      lastDate: DateTime.now().add(const Duration(days: 1)),
                    );
                    if (picked != null) {
                      ref.read(selectedDateProvider.notifier).state =
                          AppDateUtils.toDateOnly(picked);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _WeekStrip(selected: date),
            const SizedBox(height: AppSpacing.sm),
            _SummaryCard(profile: profile, log: log),
            const SizedBox(height: AppSpacing.md),
            // Straight from Hive — present or genuinely empty, never pending.
            _MealBreakdown(meals: meals, date: date),
          ],
        ),
      ),
    );
  }
}

/// Seven 44 x 56 day chips for the week of the selected day. The selected day
/// is ink; days with something logged carry a small green dot.
class _WeekStrip extends ConsumerWidget {
  const _WeekStrip({required this.selected});

  final DateTime selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = AppDateUtils.toDateOnly(selected);
    final monday = day.subtract(Duration(days: day.weekday - 1));
    const names = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final today = AppDateUtils.toDateOnly(DateTime.now());

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 7; i++)
          Builder(builder: (context) {
            final d = AppDateUtils.toDateOnly(monday.add(Duration(days: i)));
            final isSel = d == day;
            final future = d.isAfter(today);
            final hasLogs = ref.watch(mealsForDateProvider(d)).isNotEmpty;
            return Semantics(
              button: true,
              selected: isSel,
              label: '${names[i]} ${d.day}'
                  '${hasLogs ? ', meals logged' : ''}',
              child: GestureDetector(
                onTap: future
                    ? null
                    : () => ref.read(selectedDateProvider.notifier).state = d,
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 44,
                  height: 56,
                  decoration: BoxDecoration(
                    color: isSel ? AppColors.ink : AppColors.card,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: isSel ? null : AppColors.cardShadow,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(names[i],
                          style: AppText.bodySm(
                              color: isSel
                                  ? AppColors.mint
                                  : (future
                                      ? AppColors.lineStrong
                                      : AppColors.mutedInk))),
                      const SizedBox(height: 2),
                      Text('${d.day}',
                          style: AppText.bodyBold(
                              color: isSel
                                  ? Colors.white
                                  : (future
                                      ? AppColors.lineStrong
                                      : AppColors.ink))),
                      const SizedBox(height: 3),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hasLogs
                              ? (isSel ? AppColors.mint : AppColors.deepGreen)
                              : Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}

/// Calories eaten of target, then three macro bars with protein first.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.profile, required this.log});

  final UserProfile? profile;
  final DailyLog? log;

  @override
  Widget build(BuildContext context) {
    final goal = profile?.calorieGoal ?? 2000;
    final eaten = log?.caloriesConsumed ?? 0;
    final over = eaten - goal;

    Widget macro(String label, double cur, double goal, Color color) {
      final g = goal <= 0 ? 1.0 : goal;
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: AppText.bodyBold())),
                Text('${cur.round()} / ${goal.round()} g',
                    style: AppText.bodySm(color: AppColors.mutedInk)),
              ],
            ),
            const SizedBox(height: 6),
            SpecBar(value: cur / g, fill: color),
          ],
        ),
      );
    }

    return TerraCard(
      padding: const EdgeInsets.all(20),
      radius: AppRadius.hero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('EATEN', style: AppText.labelCaps()),
                    const SizedBox(height: 2),
                    Text('$eaten kcal', style: AppText.headlineMd()),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PROTEIN', style: AppText.labelCaps()),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                          '${(log?.proteinG ?? 0).round()} / '
                          '${(profile?.proteinGoalG ?? 150).round()} g',
                          style: AppText.headlineMd(color: AppColors.amberInk)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(over > 0 ? 'OVER' : 'LEFT',
                        style: AppText.labelCaps()),
                    const SizedBox(height: 2),
                    Text(over > 0 ? '$over kcal' : '${goal - eaten}',
                        style: AppText.headlineMd(
                            color: over > 0 ? AppColors.rose : null)),
                  ],
                ),
              ),
            ],
          ),
          // Protein first: it is the number the app is about.
          macro('Protein', log?.proteinG ?? 0, profile?.proteinGoalG ?? 150,
              AppColors.deepGreen),
          macro('Carbs', log?.carbsG ?? 0, profile?.carbsGoalG ?? 260,
              AppColors.amber),
          macro('Fat', log?.fatG ?? 0, profile?.fatGoalG ?? 70, AppColors.rose),
        ],
      ),
    );
  }
}

class _MealBreakdown extends ConsumerWidget {
  const _MealBreakdown({required this.meals, required this.date});

  final List<Meal> meals;
  final DateTime date;

  /// "08:00" → "8:00 AM".
  static String _time(String hhmm) {
    final p = hhmm.split(':');
    final h = int.tryParse(p[0]) ?? 8;
    final m = int.tryParse(p.length > 1 ? p[1] : '0') ?? 0;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${h >= 12 ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slots = ref.watch(mealScheduleProvider);
    // Keys of meals whose slot has since been deleted are appended so the food
    // stays reachable instead of disappearing from the breakdown.
    final types = [
      for (final s in slots) s.key,
      ...{for (final m in meals) m.mealType}
          .where((k) => !slots.any((s) => s.key == k)),
    ];

    return Column(
      children: types.map((type) {
        final items = meals.where((m) => m.mealType == type).toList();
        final kcal = items.fold<int>(0, (s, m) => s + m.calories);
        final label = MealScheduleService.labelFor(slots, type);
        final slot = slots.where((s) => s.key == type).firstOrNull;

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: items.isEmpty
              ? _EmptySlot(
                  label: label,
                  time: slot == null ? null : _time(slot.time),
                  onAdd: () => context.push('/log-food', extra: type),
                )
              : TerraCard(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconTile(MealSlotStyle.icon(type, label: label),
                              tone: TileTone.green),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(label, style: AppText.headlineMd()),
                                if (slot != null)
                                  Text(_time(slot.time),
                                      style: AppText.bodySm(
                                          color: AppColors.mutedInk)),
                              ],
                            ),
                          ),
                          Text('$kcal kcal',
                              style:
                                  AppText.bodyBold(color: AppColors.amberInk)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final m in items) _MealRow(meal: m, date: date),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextLink('+ Add',
                            onTap: () =>
                                context.push('/log-food', extra: type)),
                      ),
                    ],
                  ),
                ),
        );
      }).toList(),
    );
  }
}

/// An empty slot: dashed outline with the add link.
class _EmptySlot extends StatelessWidget {
  const _EmptySlot({required this.label, this.time, required this.onAdd});

  final String label;
  final String? time;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return DashedEmptyCard(
      message: time == null ? label : '$label · $time',
      actionLabel: '+ Add',
      onAction: onAdd,
    );
  }
}

/// One logged item. Swipe left to delete; an undo bar shows for 5 seconds.
class _MealRow extends ConsumerWidget {
  const _MealRow({required this.meal, required this.date});

  final Meal meal;
  final DateTime date;

  String get _portion {
    final q = meal.quantity;
    if (q == null) return '';
    final n = q == q.roundToDouble() ? '${q.round()}' : q.toStringAsFixed(1);
    final u = (meal.unit ?? '').trim();
    return u.isEmpty ? n : '$n $u';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sub = [
      if (_portion.isNotEmpty) _portion,
      '${meal.proteinG.toStringAsFixed(0)} g protein',
    ].join(' · ');

    return Dismissible(
      key: ValueKey(meal.id ?? '${meal.foodName}-${meal.loggedAt}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.roseTint,
          borderRadius: AppRadius.tileR,
        ),
        child: const Icon(Icons.delete_outline_rounded, color: AppColors.rose),
      ),
      onDismissed: (_) async {
        final uid = SupabaseService.currentUserId;
        if (uid == null || meal.id == null) return;
        final messenger = ScaffoldMessenger.of(context);
        await MealService.deleteMeal(ref, uid, meal.id!, date);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            duration: const Duration(seconds: 5),
            content: Text('${meal.foodName} removed'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () => MealService.addMeal(ref, meal),
            ),
          ));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(meal.foodName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodyBold()),
                  Text(sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodySm(color: AppColors.mutedInk)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text('${meal.calories} kcal',
                style: AppText.bodyBold(color: AppColors.amberInk)),
          ],
        ),
      ),
    );
  }
}
