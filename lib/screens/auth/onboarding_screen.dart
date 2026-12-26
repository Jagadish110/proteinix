import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/avatar_picker_sheet.dart';
import '../../core/utils/nutrition_calculator.dart';
import '../../core/utils/technical_issue.dart';
import '../../models/local/local_weight_log.dart';
import '../../providers/auth_provider.dart';
import '../../services/avatar_service.dart';
import '../../services/daily_mission_gate.dart';
import '../../services/local_db_service.dart';
import '../../services/notification_service.dart';
import '../../services/onboarding_draft_service.dart';
import '../../services/supabase_service.dart';
import '../../widgets/ui/ui.dart';
import 'auth_shell.dart';

enum WeightUnit { kg, lbs }

enum HeightUnit { cm, ft }

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.isEditing = false});

  /// True when opened from Profile → "Edit all" to update an existing
  /// profile, rather than during first-time account setup. Changes how the
  /// back button and the final step behave — an edit should return to
  /// Profile, not restart the welcome flow or drop into onboarding's own
  /// post-signup routing.
  final bool isEditing;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingState();
}

class _OnboardingState extends ConsumerState<OnboardingScreen>
    with WidgetsBindingObserver {
  // Goal, About you, Activity, Your plan.
  static const _steps = 4;

  final _page = PageController();
  int _step = 0;
  bool _saving = false;

  final _name = TextEditingController();
  final _age = TextEditingController(text: '28');
  final _weight = TextEditingController(text: '70');
  final _height = TextEditingController(text: '170');
  final _targetWeight = TextEditingController();

  final _nameFocus = FocusNode();
  final _ageFocus = FocusNode();
  final _weightFocus = FocusNode();
  final _heightFocus = FocusNode();
  final _targetWeightFocus = FocusNode();

  String _gender = 'Male';
  WeightUnit _weightUnit = WeightUnit.kg;
  HeightUnit _heightUnit = HeightUnit.cm;

  String? _goal;
  String? _activity;

  String? _avatarUrl;
  bool _uploadingAvatar = false;

  Future<void> _changeAvatar() async {
    final uid = SupabaseService.currentUserId;
    if (uid == null) return;
    final file = await pickAvatarImage(context);
    if (file == null || !mounted) return;

    setState(() => _uploadingAvatar = true);
    try {
      final url = await AvatarService.upload(file, uid);
      if (mounted) setState(() => _avatarUrl = url);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Couldn't update your photo — try again.")),
      );
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  @override
  void initState() {
    super.initState();
    // Step 1's Next button depends on the field contents, so rebuild as they
    // change; step 2's does too once a weight-change goal adds the target
    // weight field.
    for (final c in [_name, _age, _weight, _height, _targetWeight]) {
      c.addListener(_onFieldChanged);
    }
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => widget.isEditing ? _prefill() : _restoreDraft());
  }

  /// True once the profile has been written, so the exit hooks below know the
  /// difference between abandoning the wizard and finishing it.
  bool _completed = false;

  /// Saves whatever has been filled in so far, and books the follow-up nudges.
  ///
  /// Called when the user leaves — the app going to the background, or backing
  /// out of step 1 — and never on keystrokes. Someone who fills all three
  /// steps in one sitting therefore never writes a draft at all: there is
  /// nothing to resume, so there is nothing to keep.
  Future<void> _saveDraft() async {
    if (widget.isEditing || _completed) return;

    final draft = OnboardingDraft(
      step: _step,
      name: _name.text,
      age: _age.text,
      weight: _weight.text,
      height: _height.text,
      targetWeight: _targetWeight.text,
      weightUnit: _weightUnit.name,
      heightUnit: _heightUnit.name,
      gender: _gender,
      goal: _goal,
      activity: _activity,
      avatarUrl: _avatarUrl,
      savedAt: DateTime.now(),
    );
    if (draft.isEmpty) return;

    final uid = SupabaseService.currentUserId;
    await OnboardingDraftService.save(draft, uid: uid);
    await NotificationService.scheduleOnboardingFollowUp();
  }

  /// Puts an abandoned run back on screen, on the step it was abandoned at.
  Future<void> _restoreDraft() async {
    final draft =
        await OnboardingDraftService.load(uid: SupabaseService.currentUserId);
    if (draft == null || !mounted) return;

    setState(() {
      if (draft.name != null) _name.text = draft.name!;
      if (draft.age != null && draft.age!.isNotEmpty) _age.text = draft.age!;
      if (draft.weight != null && draft.weight!.isNotEmpty) {
        _weight.text = draft.weight!;
      }
      if (draft.height != null && draft.height!.isNotEmpty) {
        _height.text = draft.height!;
      }
      if (draft.targetWeight != null) _targetWeight.text = draft.targetWeight!;
      _weightUnit = draft.weightUnit == WeightUnit.lbs.name
          ? WeightUnit.lbs
          : WeightUnit.kg;
      _heightUnit = draft.heightUnit == HeightUnit.ft.name
          ? HeightUnit.ft
          : HeightUnit.cm;
      if (draft.gender != null) _gender = draft.gender!;
      _goal = draft.goal;
      _activity = draft.activity;
      _avatarUrl = draft.avatarUrl;
      _step = draft.step.clamp(0, _steps - 1);
    });

    // jumpToPage, not animateToPage: the controller has no viewport until the
    // PageView has laid out, and sliding through the steps the user already
    // answered is motion that says nothing.
    if (_page.hasClients) _page.jumpToPage(_step);
  }

  /// Loads the saved profile into the form when opened from Profile → "Edit
  /// all".
  ///
  /// [isEditing] used to change only the routing at either end, so the wizard
  /// itself opened blank every time: no goal or activity selected, and name,
  /// age, weight and height sitting at the placeholder defaults 28 / 70 / 170.
  /// Someone on Build Muscle who came here to switch to Gain Weight found
  /// nothing selected — and finishing the flow wrote those defaults over their
  /// real height and weight, which then recalculated every macro target from
  /// numbers they never entered.
  ///
  /// Runs after the first frame so the provider is readable, and touches only
  /// the fields the user is about to edit.
  Future<void> _prefill() async {
    var p = ref.read(profileProvider).value;
    if (p == null) {
      // Still loading, or never pulled on this launch. Waiting beats opening
      // a blank form — that is the whole bug this method exists for.
      try {
        await ref.read(profileProvider.notifier).load();
      } catch (_) {
        // Offline with nothing cached. The defaults below are all there is.
      }
      if (!mounted) return;
      p = ref.read(profileProvider).value;
    }
    if (p == null || !mounted) return;

    setState(() {
      if (p!.name != null && p.name!.trim().isNotEmpty) _name.text = p.name!;
      if (p.age != null) _age.text = '${p.age}';
      // Always stored in metric, so the form starts in metric too rather than
      // reinterpreting 70kg as 70lbs under whatever unit was last shown.
      _weightUnit = WeightUnit.kg;
      _heightUnit = HeightUnit.cm;
      if (p.weightKg != null) _weight.text = _trim(p.weightKg!);
      if (p.heightCm != null) _height.text = _trim(p.heightCm!);
      if (p.targetWeightKg != null) {
        _targetWeight.text = _trim(p.targetWeightKg!);
      }
      // Case-insensitive: `gender` is written lowercased on save but the
      // selector's values are capitalised, so a straight assignment left the
      // segmented control matching nothing.
      final gender = p.gender?.trim().toLowerCase();
      _gender = switch (gender) {
        'male' => 'Male',
        'female' => 'Female',
        'other' => 'Other',
        // Anything else would leave the segmented control matching none of its
        // three values and so showing nothing selected.
        _ => _gender,
      };
      _goal = p.goal;
      _activity = p.activityLevel;
    });
  }

  /// "70.0" reads as unfinished in a field the user is about to edit; "70"
  /// does not. Keeps one decimal only when it carries information.
  static String _trim(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  void _onFieldChanged() {
    if (_step == 1 && mounted) setState(() {});
  }

  /// Leaving the app mid-wizard is the moment worth persisting: it is the one
  /// signal that separates "still filling this in" from "gone".
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_saveDraft());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final c in [_name, _age, _weight, _height, _targetWeight]) {
      c.removeListener(_onFieldChanged);
    }
    _page.dispose();
    _name.dispose();
    _age.dispose();
    _weight.dispose();
    _height.dispose();
    _targetWeight.dispose();
    _nameFocus.dispose();
    _ageFocus.dispose();
    _weightFocus.dispose();
    _heightFocus.dispose();
    _targetWeightFocus.dispose();
    super.dispose();
  }

  // ── Unit conversion ───────────────────────────────────────────────────
  double get _weightKg {
    final raw = double.tryParse(_weight.text) ?? 70;
    return _weightUnit == WeightUnit.kg ? raw : raw * 0.453592;
  }

  double get _heightCm {
    final raw = double.tryParse(_height.text) ?? 170;
    return _heightUnit == HeightUnit.cm ? raw : raw * 30.48;
  }

  /// Only 'Lose Weight' and 'Gain Weight' name a scale-weight target — the
  /// other goals (Build Muscle, Stay Active, Maintain Weight) aren't
  /// centered on a number the scale would confirm.
  bool get _needsTargetWeight =>
      _goal == 'Lose Weight' || _goal == 'Gain Weight';

  double? get _targetWeightKg {
    final raw = double.tryParse(_targetWeight.text);
    if (raw == null) return null;
    return _weightUnit == WeightUnit.kg ? raw : raw * 0.453592;
  }

  void _switchWeightUnit(WeightUnit u) {
    if (u == _weightUnit) return;
    final raw = double.tryParse(_weight.text);
    final rawTarget = double.tryParse(_targetWeight.text);
    setState(() {
      _weightUnit = u;
      if (raw != null) {
        final converted = u == WeightUnit.kg ? raw * 0.453592 : raw / 0.453592;
        _weight.text = converted.toStringAsFixed(1);
      }
      if (rawTarget != null) {
        final converted =
            u == WeightUnit.kg ? rawTarget * 0.453592 : rawTarget / 0.453592;
        _targetWeight.text = converted.toStringAsFixed(1);
      }
    });
  }

  void _switchHeightUnit(HeightUnit u) {
    if (u == _heightUnit) return;
    final raw = double.tryParse(_height.text);
    setState(() {
      _heightUnit = u;
      if (raw != null) {
        final converted = u == HeightUnit.cm ? raw * 30.48 : raw / 30.48;
        _height.text = converted.toStringAsFixed(u == HeightUnit.cm ? 0 : 1);
      }
    });
  }

  // ── Navigation ────────────────────────────────────────────────────────
  // Plausible ranges. Out-of-range values show a rose message under the
  // field rather than a blocking dialog.
  String? get _ageError {
    if (_age.text.isEmpty) return null;
    final a = int.tryParse(_age.text) ?? 0;
    return (a < 10 || a > 100) ? 'Enter an age from 10 to 100.' : null;
  }

  String? get _weightError {
    if (_weight.text.isEmpty) return null;
    final kg = _weightKg;
    return (kg < 25 || kg > 350) ? 'That weight looks off.' : null;
  }

  String? get _heightError {
    if (_height.text.isEmpty) return null;
    final cm = _heightCm;
    return (cm < 100 || cm > 250) ? 'That height looks off.' : null;
  }

  String? get _targetError {
    if (!_needsTargetWeight || _targetWeight.text.isEmpty) return null;
    final target = _targetWeightKg;
    if (target == null || target <= 0) return 'Enter a target weight.';
    // Directionally sane, not just present — a "goal" weight above current
    // weight for someone who picked Lose Weight is a typo, not a target the
    // recalibration math can act on.
    if (_goal == 'Lose Weight' && target >= _weightKg) {
      return 'Should be lower than your weight now.';
    }
    if (_goal == 'Gain Weight' && target <= _weightKg) {
      return 'Should be higher than your weight now.';
    }
    return null;
  }

  bool get _canAdvance {
    switch (_step) {
      case 0:
        return _goal != null;
      case 1:
        if (_name.text.trim().isEmpty) return false;
        if (_ageError != null || _weightError != null || _heightError != null) {
          return false;
        }
        if ((int.tryParse(_age.text) ?? 0) <= 0 ||
            _weightKg <= 0 ||
            _heightCm <= 0) {
          return false;
        }
        if (_needsTargetWeight) {
          final target = _targetWeightKg;
          if (target == null || target <= 0 || _targetError != null) {
            return false;
          }
        }
        return true;
      case 2:
        return _activity != null;
      case 3:
        return true;
      default:
        return false;
    }
  }

  void _next() {
    if (_step < _steps - 1) {
      setState(() => _step++);
      _page.nextPage(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic);
    } else {
      _finish();
    }
  }

  void _back() {
    if (_step == 0) {
      // Editing was entered via push from Profile, so there's a real
      // screen to return to — popping back to /welcome instead (the old
      // behavior, unconditional) threw the in-progress edit away and
      // dumped the user on the signed-out landing screen.
      if (widget.isEditing) {
        context.pop();
      } else {
        // Backing out of the first step is leaving, same as backgrounding the
        // app — keep the answers and book the nudges.
        unawaited(_saveDraft());
        context.go('/welcome');
      }
      return;
    }
    setState(() => _step--);
    _page.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic);
  }

  Future<void> _finish() async {
    final uid = SupabaseService.currentUserId;
    if (uid == null) {
      context.go('/login');
      return;
    }

    final targets = NutritionCalculator.dailyTargets(
      gender: _gender,
      age: int.tryParse(_age.text) ?? 28,
      heightCm: _heightCm,
      weightKg: _weightKg,
      goal: _goal ?? 'Maintain Weight',
      activityLevel: _activity ?? 'Moderately Active',
    );

    setState(() => _saving = true);
    try {
      await SupabaseService.client.from('profiles').upsert({
        'id': uid,
        'name':
            _name.text.trim().isEmpty ? 'Proteinix User' : _name.text.trim(),
        if (_avatarUrl != null) 'avatar_url': _avatarUrl,
        'gender': _gender.toLowerCase(),
        'age': int.tryParse(_age.text) ?? 28,
        'height_cm': _heightCm,
        'weight_kg': _weightKg,
        'target_weight_kg': _needsTargetWeight ? _targetWeightKg : null,
        'goal': _goal,
        'activity_level': _activity,
        'calorie_goal': targets['calories'],
        'protein_goal_g': targets['protein_g'],
        'carbs_goal_g': targets['carbs_g'],
        'fat_goal_g': targets['fat_g'],
        'fiber_goal_g': targets['fiber_g'],
        'water_goal_ml': targets['water_ml'],
        'steps_goal': targets['steps'],
        'sleep_goal_hrs': targets['sleep_hrs'],
        'onboarding_complete': true,
      });

      // A baseline weigh-in, once, on first-time completion only — an
      // "Edit all" pass through this same screen must not spam weight_logs
      // or reset the weekly check-in's anchor date every time a detail
      // changes.
      if (!widget.isEditing) {
        await LocalDBService.saveWeightLog(LocalWeightLog(
          id: LocalDBService.newId(),
          userId: uid,
          weightKg: _weightKg,
          date: DateTime.now(),
        ));
      }

      // The wizard is done, so the draft has nothing left to resume and the
      // nudges have nothing left to nudge about. Cleared before routing
      // onward: a draft that outlives its own completion is exactly how a
      // finished user gets dropped back into step 2 on their next launch.
      _completed = true;
      await OnboardingDraftService.clear();
      await NotificationService.cancelOnboardingFollowUp();

      await ref.read(profileProvider.notifier).load();
      if (!mounted) return;
      if (widget.isEditing) {
        // Return to Profile with the updated goals rather than routing
        // through post-signup screens meant for a brand-new account.
        context.pop();
        return;
      }
      final showMission = await DailyMissionGate.shouldShow();
      if (!mounted) return;
      context.go(showMission ? '/daily-mission' : '/home');
    } catch (e, s) {
      if (!mounted) return;
      setState(() => _saving = false);
      await showTechnicalIssue(
        context,
        action: 'save your profile',
        reportContext: 'onboarding_save_profile',
        error: e,
        stack: s,
        onRetry: _finish,
      );
    }
  }

  Map<String, num> get _plan => NutritionCalculator.dailyTargets(
        gender: _gender,
        age: int.tryParse(_age.text) ?? 28,
        heightCm: _heightCm,
        weightKg: _weightKg,
        goal: _goal ?? 'Maintain Weight',
        activityLevel: _activity ?? 'Moderately Active',
      );

  // ── Build ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final last = _step == _steps - 1;
    return PopScope(
      // Most entry points reach this screen via `context.go(...)`, which
      // leaves nothing on the Navigator stack for system back to pop —
      // routing it through the same _back() the on-screen arrow uses keeps
      // both consistent (step-by-step back, and edit-mode popping to
      // Profile instead of restarting the welcome flow).
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        resizeToAvoidBottomInset: true,
        body: DismissKeyboard(
          child: SafeArea(
            child: Column(
              children: [
                // Back button and step dots; the current dot is a 22 px pill.
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.page, 12, AppSpacing.page, 0),
                  child: Row(
                    children: [
                      RoundBackButton(onTap: _back),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Semantics(
                          label: 'Step ${_step + 1} of $_steps',
                          child: SpecBar(value: (_step + 1) / _steps),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text('${_step + 1} of $_steps',
                          style: AppText.bodyBold(color: AppColors.mutedInk)),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _page,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _stepGoal(),
                      _stepAbout(),
                      _stepActivity(),
                      _stepPlan(),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.page, AppSpacing.xs, AppSpacing.page, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PillButton(
                        label: last
                            ? 'Looks good'
                            : (_step == 2 ? 'Build my plan' : 'Continue'),
                        tone: last ? PillTone.lime : PillTone.primary,
                        loading: _saving,
                        onPressed: _canAdvance && !_saving ? _next : null,
                      ),
                      if (last)
                        TextLink('Edit targets', onTap: () {
                          setState(() => _step = 1);
                          _page.animateToPage(1,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutCubic);
                        }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  EdgeInsets get _stepPadding => const EdgeInsets.fromLTRB(
      AppSpacing.page, AppSpacing.md, AppSpacing.page, AppSpacing.md);

  Widget _stepHeader(String title, String sub) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: AppText.headlineLg().copyWith(fontSize: 30, height: 1.15)),
          const SizedBox(height: 6),
          Text(sub,
              style: AppText.body(color: AppColors.mutedInk)
                  .copyWith(fontSize: 15)),
          const SizedBox(height: AppSpacing.md),
        ],
      );

  // ── Step 1: goal ──────────────────────────────────────────────────────
  Widget _stepGoal() {
    // Gain Weight was missing once: NutritionCalculator had a branch for it
    // that nothing could ever select.
    const goals = [
      (
        'Build Muscle',
        'High protein, small surplus',
        Icons.fitness_center_rounded
      ),
      (
        'Lose Weight',
        'Calorie deficit, keep muscle',
        Icons.trending_down_rounded
      ),
      ('Gain Weight', 'Eat a little more, steadily', Icons.trending_up_rounded),
      (
        'Stay Active',
        'Balanced eating, no pressure',
        Icons.directions_run_rounded
      ),
      (
        'Maintain Weight',
        'Hold a steady protein number',
        Icons.balance_rounded
      ),
    ];

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: _stepPadding,
      children: [
        _stepHeader("What's your goal?", 'Pick the one that fits best.'),
        for (final g in goals)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ChoiceCard(
              title: g.$1,
              subtitle: g.$2,
              icon: g.$3,
              selected: _goal == g.$1,
              onTap: () => setState(() => _goal = g.$1),
            ),
          ),
      ],
    );
  }

  // ── Step 2: about you ─────────────────────────────────────────────────
  Widget _stepAbout() {
    final targetLabel =
        _goal == 'Lose Weight' ? 'Target weight' : 'Target weight';
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: _stepPadding,
      children: [
        _stepHeader('About you',
            'We use this to work out your daily targets. It stays private.'),
        Center(
          child: GestureDetector(
            onTap: _uploadingAvatar ? null : _changeAvatar,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ProfileBadge(
                  name: _name.text,
                  avatarUrl: _avatarUrl,
                  size: 80,
                  ringColor: AppColors.deepGreen,
                ),
                if (_uploadingAvatar)
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0x8010201A),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: -2,
                  bottom: 0,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: AppColors.ink,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.background, width: 3),
                    ),
                    child: const Icon(Icons.photo_camera_rounded,
                        color: Colors.white, size: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TerraField(
          controller: _name,
          focusNode: _nameFocus,
          nextFocus: _ageFocus,
          label: 'Name',
          hint: 'Your first name',
          keyboardType: TextInputType.name,
          textCapitalization: TextCapitalization.words,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text('SEX', style: AppText.labelCaps()),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final g in const ['Female', 'Male', 'Other'])
              AppChip(
                label: g,
                selected: _gender == g,
                onTap: () => setState(() => _gender = g),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TerraField(
                controller: _age,
                focusNode: _ageFocus,
                nextFocus: _heightFocus,
                label: 'Age',
                hint: '28',
                error: _ageError,
                keyboardType: TextInputType.number,
                trailingText: 'yrs',
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(3),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TerraField(
                controller: _height,
                focusNode: _heightFocus,
                nextFocus: _weightFocus,
                label: 'Height',
                hint: '0',
                error: _heightError,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                      RegExp(r'^\d{0,4}\.?\d{0,2}')),
                ],
                trailingText: _heightUnit.name,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TerraField(
                controller: _weight,
                focusNode: _weightFocus,
                nextFocus: _targetWeightFocus,
                label: 'Weight',
                hint: '0.0',
                error: _weightError,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                      RegExp(r'^\d{0,4}\.?\d{0,2}')),
                ],
                trailingText: _weightUnit.name,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TerraField(
                controller: _targetWeight,
                focusNode: _targetWeightFocus,
                label: targetLabel,
                hint: _needsTargetWeight ? '0.0' : 'Optional',
                error: _targetError,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                      RegExp(r'^\d{0,4}\.?\d{0,2}')),
                ],
                trailingText: _weightUnit.name,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _unitRow(
                label: 'Weight in',
                toggle: SegmentedPill<WeightUnit>(
                  values: WeightUnit.values,
                  selected: _weightUnit,
                  compact: true,
                  labelBuilder: (u) => u.name,
                  onChanged: _switchWeightUnit,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _unitRow(
          label: 'Height in',
          toggle: SegmentedPill<HeightUnit>(
            values: HeightUnit.values,
            selected: _heightUnit,
            compact: true,
            labelBuilder: (u) => u.name,
            onChanged: _switchHeightUnit,
          ),
        ),
        if (_bmiLine() case final line?) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.mintTint,
              borderRadius: AppRadius.cardR,
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    color: AppColors.deepGreen, size: 22),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(line,
                        style: AppText.bodySm(color: AppColors.ink))),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// "Your BMI is 22.1. That is in the healthy range." — null until the
  /// height and weight are plausible.
  String? _bmiLine() {
    final kg = _weightKg;
    final m = _heightCm / 100;
    if (_weightError != null || _heightError != null) return null;
    if (_weight.text.isEmpty || _height.text.isEmpty || m <= 0) return null;
    final bmi = kg / (m * m);
    final where = bmi < 18.5
        ? 'below the healthy range'
        : bmi < 25
            ? 'in the healthy range'
            : bmi < 30
                ? 'above the healthy range'
                : 'in the higher range';
    return 'Your BMI is ${bmi.toStringAsFixed(1)}. That is $where.';
  }

  Widget _unitRow({required String label, required Widget toggle}) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
              child: Text(label.toUpperCase(), style: AppText.labelCaps())),
          toggle,
        ],
      );

  // ── Step 3: activity level ────────────────────────────────────────────
  Widget _stepActivity() {
    const levels = [
      ('Sedentary', 'Desk or study, little exercise', Icons.weekend_outlined),
      (
        'Lightly Active',
        'Walks, gym 1 to 3 days a week',
        Icons.directions_walk
      ),
      (
        'Moderately Active',
        'Training 4 to 5 days a week',
        Icons.directions_run_rounded
      ),
      (
        'Very Active',
        'Daily hard training or a physical job',
        Icons.local_fire_department_outlined
      ),
    ];

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: _stepPadding,
      children: [
        _stepHeader('How active are you?',
            'This sets how much energy you burn in a day.'),
        for (final l in levels)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ChoiceCard(
              title: const {
                    'Sedentary': 'Mostly seated',
                    'Lightly Active': 'Lightly active',
                    'Moderately Active': 'Very active',
                    'Very Active': 'Athlete',
                  }[l.$1] ??
                  l.$1,
              subtitle: l.$2,
              icon: l.$3,
              selected: _activity == l.$1,
              onTap: () => setState(() => _activity = l.$1),
            ),
          ),
      ],
    );
  }

  // ── Step 4: your plan ─────────────────────────────────────────────────
  Widget _stepPlan() {
    // Only built once the step is shown; the plan is a pure function of the
    // answers, so there is nothing to keep in sync.
    final t = _step == 3 ? _plan : const <String, num>{};
    final kcal = (t['calories'] ?? 0).round();
    final p = (t['protein_g'] ?? 0).toDouble();
    final c = (t['carbs_g'] ?? 0).toDouble();
    final f = (t['fat_g'] ?? 0).toDouble();
    final water = ((t['water_ml'] ?? 0) / 1000)
        .toStringAsFixed((t['water_ml'] ?? 0) % 1000 == 0 ? 0 : 1);
    final perKg = _weightKg > 0 ? (p / _weightKg) : 0;

    Widget stat(String label, String value, String unit) => Expanded(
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
                Text(label.toUpperCase(), style: AppText.labelCaps()),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value, style: AppText.number(size: 26)),
                ),
                Text(unit, style: AppText.bodySm(color: AppColors.mutedInk)),
              ],
            ),
          ),
        );

    return ListView(
      padding: _stepPadding,
      children: [
        _stepHeader('Your daily plan', 'Built from your answers.'),
        HeroCard(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PROTEIN TARGET',
                  style: AppText.labelCaps(color: AppColors.amberSoft)),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text('${p.round()}',
                      style: AppText.number(color: Colors.white, size: 56)),
                  Text(' g a day',
                      style: AppText.headlineMd(color: AppColors.mintTint)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'About ${perKg.toStringAsFixed(1)} g per kg of your weight. '
                'Spread over 4 meals.',
                style: AppText.bodySm(color: AppColors.mintTint),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          stat('Calories', '$kcal', 'kcal'),
          const SizedBox(width: 12),
          stat('Water', water, 'litres'),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          stat('Carbs', '${c.round()}', 'grams'),
          const SizedBox(width: 12),
          stat('Fat', '${f.round()}', 'grams'),
        ]),
      ],
    );
  }
}

/// 72 high option card: icon tile, name, one line, and a check circle at the
/// right. Selected gets a 2 px deep-green ring.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $subtitle',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: AppRadius.cardR,
            border: selected
                ? Border.all(color: AppColors.deepGreen, width: 2)
                : null,
            boxShadow: selected ? null : AppColors.cardShadow,
          ),
          child: Row(
            children: [
              IconTile(icon, tone: selected ? TileTone.green : TileTone.green),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.bodyBold()),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: AppText.bodySm(color: AppColors.mutedInk)),
                  ],
                ),
              ),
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
