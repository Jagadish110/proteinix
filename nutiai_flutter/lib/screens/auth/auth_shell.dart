import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../widgets/ui/ui.dart';

/// Round 44 px back button used at the top left of every pushed screen.
class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Back',
        child: Material(
          color: AppColors.card,
          shape: const CircleBorder(side: BorderSide(color: AppColors.line)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: const SizedBox(
              width: 44,
              height: 44,
              child: Icon(Icons.arrow_back_rounded,
                  size: 22, color: AppColors.ink),
            ),
          ),
        ),
      );
}

/// Shared chrome for sign-in / sign-up: round back button, a left-aligned
/// Title and one muted line, then the fields straight on the pale ground.
class AuthShell extends StatelessWidget {
  const AuthShell({
    super.key,
    required this.title,
    required this.subtitle,
    this.footer,
    this.onBack,
    required this.children,
  });

  final String title;
  final String subtitle;
  final Widget? footer;
  final VoidCallback? onBack;
  final List<Widget> children;

  /// Most screens using this shell are reached via `context.go(...)`, which
  /// (unlike `push`) doesn't leave anything on the Navigator stack for the
  /// system back button/gesture to pop — only the on-screen arrow, wired to
  /// [onBack], actually went anywhere. Wrapping in PopScope routes system
  /// back through the exact same callback so both behave identically.
  void _handleBack(BuildContext context) =>
      (onBack ?? () => Navigator.maybePop(context))();

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        resizeToAvoidBottomInset: true,
        body: DismissKeyboard(
          child: SafeArea(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              // No manual viewInsets padding here: `resizeToAvoidBottomInset`
              // already shrinks the body by the keyboard height.
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page, 12, AppSpacing.page, AppSpacing.md),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: RoundBackButton(onTap: () => _handleBack(context)),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(title,
                    style: AppText.headlineLg()
                        .copyWith(fontSize: 30, height: 1.15)),
                const SizedBox(height: 8),
                Text(subtitle,
                    style: AppText.body(color: AppColors.mutedInk)
                        .copyWith(fontSize: 15)),
                const SizedBox(height: AppSpacing.md),
                ...children,
                if (footer != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  footer!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "or" divider between the primary action and the Google button.
class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key, this.label = 'or'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider(color: AppColors.lineStrong)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Text(label, style: AppText.body(color: AppColors.mutedInk)),
        ),
        const Expanded(child: Divider(color: AppColors.lineStrong)),
      ],
    );
  }
}

class AuthFooter extends StatelessWidget {
  const AuthFooter({
    super.key,
    required this.question,
    required this.action,
    required this.onTap,
  });

  final String question;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(question, style: AppText.body(color: AppColors.mutedInk)),
        const SizedBox(width: 6),
        TextLink(action, onTap: onTap),
      ],
    );
  }
}

/// A rose card for a message that belongs to the whole form rather than one
/// field (field errors sit under their field in the error colour instead).
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.roseTint,
        borderRadius: AppRadius.fieldR,
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded,
              color: AppColors.rose, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: AppText.bodySm(color: AppColors.rose)),
          ),
        ],
      ),
    );
  }
}
