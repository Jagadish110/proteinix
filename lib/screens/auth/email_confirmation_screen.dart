import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../services/supabase_service.dart';
import '../../widgets/ui/ui.dart';
import 'auth_shell.dart';

/// Shown right after email/password sign-up when Supabase requires the
/// address to be confirmed before it issues a session.
///
/// Tapping the link in that email opens the app via the same
/// `io.supabase.proteinix://login-callback/` deep link already used for Google
/// sign-in — the listener in app.dart picks that up, waits for the new
/// session, and routes on to onboarding automatically. This screen just
/// holds the user here with a clear "check your inbox" message and a resend
/// option while that happens; it doesn't need its own redirect logic.
class EmailConfirmationScreen extends StatefulWidget {
  const EmailConfirmationScreen({super.key, required this.email});

  final String email;

  @override
  State<EmailConfirmationScreen> createState() =>
      _EmailConfirmationScreenState();
}

class _EmailConfirmationScreenState extends State<EmailConfirmationScreen> {
  static const _cooldownSeconds = 30;
  static const _redirectTo = 'io.supabase.proteinix://login-callback/';

  bool _resending = false;
  bool _sentAgain = false;
  int _cooldown = 0;
  Timer? _timer;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    setState(() => _cooldown = _cooldownSeconds);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() {
        _cooldown--;
        if (_cooldown <= 0) t.cancel();
      });
    });
  }

  Future<void> _resend() async {
    if (_resending || _cooldown > 0) return;
    setState(() {
      _resending = true;
      _error = null;
      _sentAgain = false;
    });
    try {
      await SupabaseService.client.auth.resend(
        type: OtpType.signup,
        email: widget.email,
        emailRedirectTo: _redirectTo,
      );
      if (!mounted) return;
      setState(() => _sentAgain = true);
      _startCooldown();
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = "Couldn't resend — try again in a moment.");
      }
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Future<void> _openMail() async {
    // The mail-app picker; falls back silently if no mail app is installed.
    try {
      await launchUrl(Uri.parse('mailto:'),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/login');
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.page, 12, AppSpacing.page, AppSpacing.md),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: RoundBackButton(onTap: () => context.go('/login')),
              ),
              const SizedBox(height: AppSpacing.lg),
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(
                      color: AppColors.mint, shape: BoxShape.circle),
                  child: const Icon(Icons.mail_outline_rounded,
                      size: 40, color: AppColors.ink),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Check your inbox',
                  textAlign: TextAlign.center,
                  style: AppText.headlineLg().copyWith(fontSize: 30)),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  style: AppText.body(color: AppColors.mutedInk)
                      .copyWith(fontSize: 15),
                  children: [
                    const TextSpan(text: 'We sent a confirmation link to '),
                    TextSpan(
                      text: widget.email,
                      style: AppText.bodyBold(color: AppColors.ink)
                          .copyWith(fontSize: 15),
                    ),
                    const TextSpan(text: ''),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: AppRadius.cardR,
                  boxShadow: AppColors.cardShadow,
                ),
                child: const Column(
                  children: [
                    _Step(1, 'Open the email from Proteinix'),
                    SizedBox(height: 12),
                    _Step(2, 'Tap the confirmation link'),
                    SizedBox(height: 12),
                    _Step(3, "You'll land right back in the app"),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.sm),
                AuthErrorBanner(message: _error!),
              ] else if (_sentAgain) ...[
                const SizedBox(height: AppSpacing.sm),
                Text('Confirmation email sent again.',
                    textAlign: TextAlign.center,
                    style: AppText.bodySm(color: AppColors.deepGreen)),
              ],
              const SizedBox(height: AppSpacing.md),
              PillButton(label: 'Open mail app', onPressed: _openMail),
              const SizedBox(height: 12),
              PillButton(
                label: _cooldown > 0
                    ? 'Resend link in 0:${_cooldown.toString().padLeft(2, '0')}'
                    : 'Resend link',
                tone: PillTone.outline,
                loading: _resending,
                onPressed: (_resending || _cooldown > 0) ? null : _resend,
              ),
              Center(
                child: TextLink('Use a different email',
                    onTap: () => context.go('/signup')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.n, this.text);

  final int n;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
                color: AppColors.mintTint, shape: BoxShape.circle),
            child:
                Text('$n', style: AppText.bodyBold(color: AppColors.deepGreen)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: AppText.body())),
        ],
      );
}
