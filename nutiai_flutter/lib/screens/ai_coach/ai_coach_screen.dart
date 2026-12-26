import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/meal.dart';
import '../../providers/meal_schedule_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../services/supabase_service.dart';
import '../auth/auth_shell.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../providers/auth_provider.dart';
import '../../providers/connectivity_provider.dart';
import '../../providers/daily_log_provider.dart';
import '../../core/errors/ai_quota_exceeded_exception.dart';
import '../../services/gemini_service.dart';
import '../../widgets/ui/ui.dart';
import '../../core/utils/coach_nudge.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/entitlement_gate.dart';
import '../../services/plan_limits.dart';
import '../../core/utils/require_account.dart';

class _ChatMessage {
  _ChatMessage({required this.text, required this.fromUser});

  final String text;
  final bool fromUser;
}

class AiCoachScreen extends ConsumerStatefulWidget {
  const AiCoachScreen({super.key});

  @override
  ConsumerState<AiCoachScreen> createState() => _AiCoachScreenState();
}

class _AiCoachScreenState extends ConsumerState<AiCoachScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _gemini = GeminiService();

  final List<_ChatMessage> _messages = [];
  bool _thinking = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _newChat() {
    if (_thinking || _messages.isEmpty) return;
    setState(() => _messages.clear());
  }

  Future<void> _send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _thinking) return;
    // Before the entitlement check, not after: someone with no account has no
    // subscription to evaluate, and asking them to pay before asking them to
    // sign up is the wrong order.
    if (!await requireAccount(context, action: 'chat with your coach')) return;
    if (!mounted) return;
    // A Pro feature. See requireEntitlement: it shows the paywall itself and
    // returns true if the user subscribes on the spot, so this tap completes
    // rather than needing to be repeated.
    if (!await requireEntitlement(context, ref, feature: ProFeature.coach)) {
      return;
    }

    // Past today's allowance (5 on Free, 30 on Pro). Said in the chat rather
    // than a dialog, so the conversation so far stays
    // on screen and the user can still read the last answer.
    if (await PlanLimits.coachMessagesLeft() <= 0) {
      final limit = await PlanLimits.coachLimit();
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMessage(text: text, fromUser: true));
        _messages.add(_ChatMessage(
          fromUser: false,
          text: "That's today's $limit coach "
              'messages. I will be back tomorrow — your nudge above keeps '
              'updating in the meantime.',
        ));
      });
      _input.clear();
      _scrollToBottom();
      return;
    }
    if (!mounted) return;

    setState(() {
      _messages.add(_ChatMessage(text: text, fromUser: true));
      _thinking = true;
    });
    _input.clear();
    _scrollToBottom();

    final profile = ref.read(profileProvider).value;
    if (profile == null) {
      setState(() {
        _thinking = false;
        _messages.add(_ChatMessage(
          fromUser: false,
          text: 'I need your profile before I can give tailored advice. '
              'Finish onboarding and try again.',
        ));
      });
      return;
    }

    final date = ref.read(selectedDateProvider);
    final log = ref.read(dailyLogProvider(date));
    final meals = ref.read(mealsForDateProvider(date));

    try {
      final reply = await _gemini.sendMessage(
        profile: profile,
        log: log,
        meals: meals,
        language: profile.language,
        history: _messages
            .take(_messages.length - 1)
            .map((m) => (role: m.fromUser ? 'user' : 'model', text: m.text))
            .toList(),
        userMessage: text,
      );
      // Only a message that was actually answered counts against the day.
      await PlanLimits.recordCoachMessage();
      if (!mounted) return;
      setState(() {
        _thinking = false;
        _messages.add(_ChatMessage(text: reply, fromUser: false));
      });
    } on AiQuotaExceededException catch (e) {
      if (!mounted) return;
      setState(() {
        _thinking = false;
        _messages.add(_ChatMessage(fromUser: false, text: e.message));
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _thinking = false;
        _messages.add(_ChatMessage(
          fromUser: false,
          text: "I couldn't reach the coach service just now. "
              'Check your connection and try again.',
        ));
      });
    }
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final started = _messages.isNotEmpty;

    // Gemini is the one thing here that genuinely can't run offline. Everything
    // else in the app reads from Hive, so this is a per-screen gate rather than
    // anything global.
    final online = ref.watch(isOnlineProvider);
    if (!online) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Column(
            children: [
              _topBar(false),
              // The nudge is arithmetic on local data, so it is the one part
              // of this tab that still works with no connection.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page, AppSpacing.xs, AppSpacing.page, 0),
                child: _nudgeCard(askable: false),
              ),
              const Expanded(
                child: OfflineAIWidget(featureName: 'AI Coach'),
              ),
            ],
          ),
        ),
      );
    }

    // Chat is a Pro feature wherever Pro is enforced; the nudge is not.
    final premium = ref.watch(isPremiumProvider).value ?? false;
    final gated = kEnforcePremium && !premium;

    return Scaffold(
      backgroundColor: AppColors.background,
      // The composer owns the keyboard inset outright — see _Composer.
      //
      // Letting Scaffold resize as well meant the inset was subtracted twice:
      // once here and once by the navigation shell this tab lives inside, which
      // stranded the composer in the middle of the screen with a large gap
      // above the keyboard. One place applies it, so it can't double-count.
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _topBar(started),
            Expanded(child: _body()),
            if (gated)
              _GoProCard(
                onTap: () => context.push('/paywall', extra: ProFeature.coach),
              )
            else
              _Composer(
                controller: _input,
                onSend: () => _send(_input.text),
                onSubmitted: _send,
                thinking: _thinking,
              ),
          ],
        ),
      ),
    );
  }

  Widget _topBar(bool started) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.page, AppSpacing.xs, AppSpacing.page, AppSpacing.xs),
      child: Row(
        children: [
          RoundBackButton(
              onTap: () =>
                  context.canPop() ? context.pop() : context.go('/home')),
          const SizedBox(width: 12),
          Expanded(
            child: Text('Coach', style: AppText.headlineLg()),
          ),
          if (started)
            CircleIconButton(
              icon: Icons.add_comment_outlined,
              onTap: _newChat,
            ),
        ],
      ),
    );
  }

  /// Today's nudge — the main thing this tab is for.
  ///
  /// Rebuilt from the same providers the dashboard reads, so logging a meal
  /// changes it immediately. [askable] is false offline, where the follow-up
  /// question would have nowhere to go.
  Widget _nudgeCard({bool askable = true}) {
    final profile = ref.watch(profileProvider).value;
    if (profile == null) return const SizedBox.shrink();
    // Always today, whatever day the dashboard happens to be showing — a
    // nudge about last Tuesday is not something anyone can act on.
    final now = DateTime.now();
    final today = AppDateUtils.toDateOnly(now);
    final log = ref.watch(dailyLogProvider(today));
    final nudge = CoachNudge.forToday(profile, log, now);

    // A protein gap comes with things to eat, and one tap to log them.
    final foods = nudge.kind == CoachNudgeKind.protein
        ? CoachNudge.suggestions(
            profile.proteinGoalG - (log?.proteinG ?? 0),
            lean: profile.calorieGoal > 0 &&
                profile.calorieGoal - (log?.caloriesConsumed ?? 0) < 200,
          )
        : const <SuggestedFood>[];
    final body = foods.isEmpty
        ? nudge.body
        : (now.hour < 19
            ? 'Eat this to close the gap before dinner.'
            : 'Eat this to close the gap tonight.');

    // The one dark card on this tab: ink ground, amber label and button,
    // light text. Every pairing reads at 4.5:1 or better on the ink.
    const row = Color(0xFF1D3229);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: AppRadius.heroR,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text("TODAY'S NUDGE",
              style: AppText.labelCaps(color: AppColors.amberSoft, size: 12)),
          const SizedBox(height: 12),
          Text(
            nudge.headline,
            style: AppText.display(color: Colors.white)
                .copyWith(fontSize: 34, height: 1.05, letterSpacing: -0.8),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
          Text(body,
              style: AppText.body(color: const Color(0xFFD6E2DB))
                  .copyWith(fontSize: 15, height: 1.45)),
          for (final f in foods) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: row,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(f.name,
                        style: AppText.bodyBold(color: Colors.white)
                            .copyWith(fontSize: 15)),
                  ),
                  Text('${f.proteinG.round()} g',
                      style: AppText.bodyBold(color: AppColors.mint)),
                ],
              ),
            ),
          ],
          if (askable) ...[
            const SizedBox(height: AppSpacing.md),
            Material(
              color: _thinking
                  ? AppColors.amber.withValues(alpha: 0.5)
                  : AppColors.amber,
              borderRadius: AppRadius.pill,
              child: InkWell(
                borderRadius: AppRadius.pill,
                onTap: _thinking
                    ? null
                    : () => foods.isEmpty
                        ? _send(nudge.followUp)
                        : _logFoods(foods),
                child: SizedBox(
                  height: 52,
                  child: Center(
                    child: Text(
                        foods.isEmpty
                            ? 'Ask the coach about this'
                            : 'Log this now',
                        style: AppText.button(color: AppColors.ink)),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Logs the suggested foods into whichever meal slot the clock is in.
  Future<void> _logFoods(List<SuggestedFood> foods) async {
    if (!await requireAccount(context, action: 'log a meal')) return;
    final uid = SupabaseService.currentUserId;
    if (uid == null || !mounted) return;

    final now = DateTime.now();
    final slots = ref.read(mealScheduleProvider);
    var slot = slots.isEmpty ? 'dinner' : slots.first.key;
    for (final s in slots) {
      final p = s.time.split(':');
      final at = (int.tryParse(p.first) ?? 0) * 60 +
          (int.tryParse(p.length > 1 ? p[1] : '0') ?? 0);
      if (at <= now.hour * 60 + now.minute) slot = s.key;
    }

    for (final f in foods) {
      await MealService.addMeal(
        ref,
        Meal(
          userId: uid,
          date: AppDateUtils.toDateOnly(now),
          mealType: slot,
          foodName: f.name,
          quantity: 1,
          unit: 'serving',
          calories: f.calories,
          proteinG: f.proteinG,
          carbsG: f.carbsG,
          fatG: f.fatG,
          logMethod: 'quick',
          loggedAt: now,
        ),
      );
    }
    if (!mounted) return;
    final g = foods.fold<double>(0, (a, f) => a + f.proteinG).round();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Logged. $g g protein added.')));
  }

  static const _chips = ['Meal ideas', 'Am I on track?', 'Analyse my sleep'];

  Widget _body() {
    return ListView(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.page, AppSpacing.xs, AppSpacing.page, AppSpacing.md),
      children: [
        _nudgeCard(),
        const SizedBox(height: 16),
        for (final m in _messages) _Bubble(message: m),
        if (_thinking) const _TypingRow(),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in _chips)
              AppChip(label: t, outlined: true, onTap: () => _send(t)),
          ],
        ),
      ],
    );
  }
}

/// The chat input row. Kept as its own widget so that the keyboard-inset read
/// below only rebuilds this strip, never the TextField's ancestors.
class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.onSend,
    required this.onSubmitted,
    required this.thinking,
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final ValueChanged<String> onSubmitted;
  final bool thinking;

  @override
  Widget build(BuildContext context) {
    // This widget lifts itself over the keyboard: its parent Scaffold has
    // resizeToAvoidBottomInset off, so the full inset is applied here and
    // nowhere else. Reading it in this small leaf also means the chat above
    // doesn't rebuild on every frame of the keyboard animation.
    //
    // Keyboard down, the padding is instead the nav bar's clearance, since the
    // floating nav bar overlaps the bottom of this tab.
    final insets = MediaQuery.viewInsetsOf(context).bottom;
    final bottom = insets > 0
        ? insets + AppSpacing.xs
        : MediaQuery.paddingOf(context).bottom + 16;

    return Container(
      padding:
          EdgeInsets.fromLTRB(AppSpacing.page, 10, AppSpacing.page, bottom),
      color: AppColors.background,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.only(left: 20, right: 4),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(26),
              boxShadow: AppColors.cardShadow,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    style: AppText.body(),
                    cursorColor: AppColors.deepGreen,
                    minLines: 1,
                    maxLines: 5,
                    textInputAction: TextInputAction.send,
                    onSubmitted: onSubmitted,
                    decoration: const InputDecoration(
                      hintText: 'Ask your coach',
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Send',
                  child: GestureDetector(
                    onTap: thinking ? null : onSend,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: AppColors.ink,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_upward_rounded,
                          color: Colors.white, size: 22),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          FutureBuilder<int>(
            future: PlanLimits.coachMessagesLeft(),
            builder: (_, snap) => snap.hasData
                ? Text(
                    '${snap.data} messages left today',
                    style: AppText.bodySm(color: AppColors.mutedInk)
                        .copyWith(fontSize: 12),
                  )
                : const SizedBox(height: 16),
          ),
        ],
      ),
    );
  }
}

/// A ChatGPT-style turn: user messages sit in a plain rounded bubble on the
/// right; assistant replies are unbounded full-width text on the left with a
/// small avatar, not a bubble — easier to read for long coaching replies.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final _ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final maxW = MediaQuery.of(context).size.width * 0.82;
    if (message.fromUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          constraints: BoxConstraints(maxWidth: maxW),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(
            color: AppColors.deepGreen,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(22),
              topRight: Radius.circular(22),
              bottomLeft: Radius.circular(22),
              bottomRight: Radius.circular(6),
            ),
          ),
          child: Text(
            message.text,
            style: AppText.body(color: Colors.white)
                .copyWith(height: 1.5, fontSize: 15),
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        constraints: BoxConstraints(maxWidth: maxW),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.card,
          boxShadow: AppColors.cardShadow,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(22),
            topRight: Radius.circular(22),
            bottomLeft: Radius.circular(6),
            bottomRight: Radius.circular(22),
          ),
        ),
        child: Text(
          message.text,
          style: AppText.body().copyWith(height: 1.55, fontSize: 15),
        ),
      ),
    );
  }
}

/// Free plan: the composer is replaced by this amber card. The daily nudge
/// above stays free.
class _GoProCard extends StatelessWidget {
  const _GoProCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom + 16;
    return Padding(
      padding:
          EdgeInsets.fromLTRB(AppSpacing.page, 10, AppSpacing.page, bottom),
      child: Material(
        color: AppColors.amber,
        borderRadius: AppRadius.heroR,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.heroR,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.chat_bubble_outline_rounded,
                    color: AppColors.ink, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Go Pro to chat',
                          style: AppText.headlineMd(color: AppColors.ink)),
                      Text('Ask your coach anything about today.',
                          style: AppText.bodySm(color: AppColors.ink)),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_rounded,
                    color: AppColors.ink, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Three-dot "typing" indicator shown in place of the next assistant turn
/// while a reply is in flight.
class _TypingRow extends StatefulWidget {
  const _TypingRow();

  @override
  State<_TypingRow> createState() => _TypingRowState();
}

class _TypingRowState extends State<_TypingRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IconBubble(
            icon: Icons.smart_toy_rounded,
            color: AppColors.secondary,
            size: 28,
            tinted: true,
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (_, __) => Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, _dot),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dot(int i) {
    final t = (_ctrl.value - i * 0.2) % 1.0;
    final opacity = 0.25 + 0.75 * (1 - (t - 0.5).abs() * 2).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Opacity(
        opacity: opacity,
        child: Container(
          width: 7,
          height: 7,
          decoration: const BoxDecoration(
            color: AppColors.onSurfaceVariant,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}
