import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../services/connectivity_service.dart';
import '../../services/daily_mission_gate.dart';
import '../../services/guest_mode.dart';
import '../../services/local_db_service.dart';
import '../../services/supabase_service.dart';
import '../../services/sync_service.dart';
import '../../widgets/ui/ui.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _SplashState();
}

class _SplashState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    // Deferred a frame: the signed-out branch below calls context.go with no
    // await before it, and initState runs inside the first build — calling
    // straight from here made that go() land mid-build and crash the Router
    // ("setState() or markNeedsBuild() called during build"). Only visible
    // once signed out, which made it look like a fresh install just broke.
    WidgetsBinding.instance.addPostFrameCallback((_) => _route());
  }

  /// Decides the first screen.
  ///
  /// The session is stored on device, so being signed in is knowable with no
  /// network. The only remote fact needed is `onboarding_complete`, and that is
  /// cached in Hive — so an offline launch routes straight into the app instead
  /// of stalling on an unroutable socket and then dumping a signed-in user back
  /// on /welcome, which is what made the app look broken without internet.
  Future<void> _route() async {
    if (!mounted) return;
    if (!SupabaseService.isLoggedIn) {
      // Someone who chose to look around first shouldn't be sent back to the
      // welcome screen on every launch — that would make "explore" a one-time
      // trip rather than a state they're in until they sign up or back out.
      context.go(GuestMode.isActive ? '/home' : '/welcome');
      return;
    }
    final uid = SupabaseService.currentUserId!;

    final cached =
        LocalDBService.isReady ? LocalDBService.getProfile(uid) : null;
    bool? onboarded = cached?.onboardingComplete;

    // Only ask the server when we have no cached answer *and* a connection to
    // ask over. Bounded either way — this must never outlast the splash.
    if (onboarded == null && ConnectivityService.isOnline) {
      try {
        final row = await SupabaseService.client
            .from('profiles')
            .select('onboarding_complete')
            .eq('id', uid)
            .maybeSingle()
            .timeout(SyncService.timeout);
        onboarded = row != null && row['onboarding_complete'] == true;
      } catch (_) {
        onboarded = null;
      }
    }

    if (!mounted) return;

    if (onboarded == null) {
      // Signed in, nothing cached, server unreachable. Onboarding is the safe
      // landing spot: it's reachable offline and won't lose data if the user
      // has in fact already completed it.
      context.go('/onboarding');
      return;
    }

    if (!onboarded) {
      context.go('/onboarding');
      return;
    }

    final showMission = await DailyMissionGate.shouldShow();
    if (!mounted) return;
    context.go(showMission ? '/daily-mission' : '/home');
  }

  @override
  Widget build(BuildContext context) {
    // Full-screen deep green. Routing kicks off in initState and normally
    // finishes before this is seen for long; the native launch window is the
    // same green so the hand-off between the two is invisible.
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
          child: Column(
            children: [
              const Spacer(flex: 5),
              const _LogoRing(),
              const SizedBox(height: 24),
              Text(AppStrings.appName,
                  style: AppText.display(color: Colors.white)),
              const SizedBox(height: 8),
              Text('Eat smart. Hit your protein.',
                  style: AppText.body(color: AppColors.mintTint)
                      .copyWith(fontSize: 16)),
              const Spacer(flex: 5),
              const _LoadingDots(),
              const SizedBox(height: 12),
              Text('Loading your day…',
                  style: AppText.body(color: AppColors.mintTint)
                      .copyWith(fontSize: 12)),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

/// 132 px ring: #14784F track, an amber arc over about two thirds, and a white
/// "P" in Space Grotesk.
class _LogoRing extends StatelessWidget {
  const _LogoRing();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Proteinix',
      child: SpecRing(
        value: 0.66,
        size: 132,
        stroke: 12,
        color: AppColors.amber,
        track: AppColors.greenMid,
        child: Text('P',
            style: AppText.display(color: Colors.white)
                .copyWith(fontSize: 52, height: 1)),
      ),
    );
  }
}

/// Three dots, the middle one a 22 px mint pill.
class _LoadingDots extends StatelessWidget {
  const _LoadingDots();

  @override
  Widget build(BuildContext context) {
    Widget dot(double w, Color c) => Container(
          width: w,
          height: 8,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration:
              BoxDecoration(color: c, borderRadius: BorderRadius.circular(999)),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        dot(8, AppColors.greenMid),
        dot(22, AppColors.mint),
        dot(8, AppColors.greenMid),
      ],
    );
  }
}
