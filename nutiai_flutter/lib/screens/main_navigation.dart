import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/constants/strings.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/entitlement_gate.dart';
import '../core/utils/require_account.dart';
import '../providers/meal_schedule_provider.dart';
import '../services/meal_schedule_service.dart';
import '../widgets/ui/ui.dart';
import 'home/home_screen.dart';
import 'nutrition/nutrition_screen.dart';
import 'progress/progress_screen.dart';

class MainNavigation extends ConsumerStatefulWidget {
  const MainNavigation({super.key});
  @override
  ConsumerState<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends ConsumerState<MainNavigation> {
  /// Index 2 is the capture action — it opens the scanner instead of a tab.
  static const _captureIndex = 2;

  /// Index 4 is the coach — it opens its own full screen, not a tab, so the
  /// chat gets the whole display and a back arrow.
  static const _coachIndex = 4;

  static const _destinations = [
    NavDestination(icon: Icons.home_outlined, label: AppStrings.home),
    NavDestination(icon: Icons.restaurant_rounded, label: AppStrings.nutrition),
    NavDestination(
        icon: Icons.center_focus_weak_outlined, label: AppStrings.capture),
    NavDestination(icon: Icons.bar_chart_rounded, label: AppStrings.progress),
    NavDestination(
        icon: Icons.chat_bubble_outline_rounded, label: AppStrings.coach),
  ];

  static const _pages = <Widget>[
    HomeScreen(),
    NutritionScreen(),
    SizedBox.shrink(), // capture slot
    ProgressScreen(),
    SizedBox.shrink(), // coach slot
  ];

  int _index = 0;
  final _visited = <int>{0};
  DateTime? _lastBackPress;

  void _onSelect(int i) {
    if (i == _captureIndex) return;
    if (i == _coachIndex) {
      context.push('/coach');
      return;
    }
    setState(() {
      _index = i;
      _visited.add(i);
    });
  }

  /// The four ways in from the capture button's long-press fan. The meal is
  /// the one the user's schedule says it is right now.
  Future<void> _quickAction(CaptureAction action) async {
    if (!await requireAccount(context, action: 'log a meal')) return;
    if (!mounted) return;
    final slots = ref.read(mealScheduleProvider);
    final meal = MealScheduleService.currentKey(slots, DateTime.now());
    // Search is free. The other three are Pro and show the paywall first.
    final feature = switch (action) {
      CaptureAction.search => null,
      CaptureAction.describe => ProFeature.textLog,
      CaptureAction.voice => ProFeature.voiceLog,
      CaptureAction.scan => ProFeature.photoScan,
    };
    if (feature != null &&
        !await requireEntitlement(context, ref, feature: feature)) {
      return;
    }
    if (!mounted) return;
    switch (action) {
      case CaptureAction.search:
        context.push('/log-food?search=1', extra: meal);
      case CaptureAction.describe:
        context.push('/log-food/ai', extra: meal);
      case CaptureAction.voice:
        context.push('/log-food/voice', extra: meal);
      case CaptureAction.scan:
        context.push('/scan', extra: meal);
    }
  }

  void _handleBack(bool didPop) {
    if (didPop) return;
    if (_index != 0) {
      setState(() => _index = 0);
      return;
    }
    final now = DateTime.now();
    if (_lastBackPress != null &&
        now.difference(_lastBackPress!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastBackPress = now;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Press back again to exit'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => _handleBack(didPop),
      child: Scaffold(
        backgroundColor: AppColors.background,
        extendBody: true,
        // This shell has no text input of its own — every tab underneath
        // manages its own Scaffold and keyboard inset. Letting this outer
        // Scaffold ALSO resize for the keyboard means both fight over the
        // same inset whenever a tab (e.g. AI Coach's chat composer) shows
        // the keyboard, which is what caused the flicker / lost focus.
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: List.generate(_pages.length, (i) {
            if (i == _captureIndex ||
                i == _coachIndex ||
                !_visited.contains(i)) {
              return const SizedBox.shrink();
            }
            final active = _index == i;
            // TickerMode halts the background tabs' animations; the boundary
            // keeps each tab's painting independent of its siblings.
            return Offstage(
              offstage: !active,
              child: TickerMode(
                enabled: active,
                child: RepaintBoundary(child: _pages[i]),
              ),
            );
          }),
        ),
        bottomNavigationBar: FloatingNavBar(
          destinations: _destinations,
          currentIndex: _index,
          captureIndex: _captureIndex,
          onSelect: _onSelect,
          captureIcon: Icons.center_focus_weak_outlined,
          onQuickAction: _quickAction,
          onCapture: () async {
            if (!await requireAccount(context, action: 'scan a meal')) return;
            if (!context.mounted) return;
            if (!await requireEntitlement(context, ref,
                feature: ProFeature.photoScan)) {
              return;
            }
            if (context.mounted) context.push('/scan');
          },
        ),
      ),
    );
  }
}
