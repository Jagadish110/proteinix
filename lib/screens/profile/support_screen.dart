import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../services/supabase_service.dart';
import '../../widgets/ui/ui.dart';
import '../auth/auth_shell.dart';

/// Support: six short answers, then one way to reach a person.
///
/// Email rather than a form that posts somewhere. A refund or a locked-out
/// account needs a reply, and a mail thread is a reply channel the user already
/// owns — a fire-and-forget form gives them no record and no way to follow up.
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  static const _faq = <(String, String)>[
    (
      'How are my targets worked out?',
      'Calories come from your age, height, weight and activity, nudged up or '
          'down by your goal. Protein is set from your goal and body size. '
          'Change your answers any time from Profile and the plan updates.'
    ),
    (
      'Why do photo estimates say "About"?',
      'A photo cannot weigh your food, so portions are estimated. Barcode and '
          'typed values are exact; photo values always say About. You can '
          'adjust portions on the results screen before you save.'
    ),
    (
      'How do I cancel?',
      'Open Subscription in Profile and tap Cancel subscription. It opens '
          'Google Play. You keep Pro until the end of the period you have '
          'paid for.'
    ),
    (
      'How do I delete my data?',
      'Profile, then Delete account, removes your account and everything you '
          'logged. If you would rather we do it, email us and say so.'
    ),
    (
      'What about Health Connect?',
      'When your phone has it, Proteinix can read steps and sleep from Health '
          'Connect. Without it, steps come from the phone\'s step counter and '
          'sleep from screen activity.'
    ),
    (
      'Does it work offline?',
      'Yes for saved meals, search and logging, which sync later. The AI '
          'features need a connection.'
    ),
  ];

  /// Facts worth having before the first reply, appended to every draft.
  static String _diagnosticFooter() {
    final uid = SupabaseService.currentUserId;
    return '\n\n---\n'
        'Please keep the details below — they help us find your account.\n'
        'App: ${AppStrings.appFullName} ${AppStrings.appVersion}\n'
        'Account: ${uid ?? 'not signed in'}\n';
  }

  Future<void> _compose(BuildContext context) async {
    final uri = Uri(
      scheme: 'mailto',
      path: AppStrings.supportEmail,
      queryParameters: {
        'subject': '[${AppStrings.appName}] Support request',
        'body': 'Hi,\n\n${_diagnosticFooter()}',
      },
    );

    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (opened || !context.mounted) return;

    // No mail app configured: hand over the address in a form they can paste.
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Email us', style: AppText.headlineMd()),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "We couldn't open a mail app. You can reach us at:",
              style: AppText.body(color: AppColors.mutedInk),
            ),
            const SizedBox(height: AppSpacing.sm),
            SelectableText(AppStrings.supportEmail,
                style: AppText.bodyBold(color: AppColors.deepGreen)),
          ],
        ),
        actions: [
          TextLink('Close', onTap: () => Navigator.pop(ctx)),
          TextLink('Copy address', onTap: () {
            Clipboard.setData(
                const ClipboardData(text: AppStrings.supportEmail));
            Navigator.pop(ctx);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Address copied')),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.page, 12, AppSpacing.page, AppSpacing.lg),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: RoundBackButton(onTap: () => Navigator.maybePop(context)),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Support', style: AppText.headlineLg()),
            const SizedBox(height: AppSpacing.md),
            for (final (q, a) in _faq) ...[
              _FaqRow(question: q, answer: a),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 6),
            TerraCard(
              padding: const EdgeInsets.all(20),
              radius: AppRadius.hero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Still stuck?', style: AppText.headlineMd()),
                  const SizedBox(height: 4),
                  Text('Send us an email. We read every message.',
                      style: AppText.body(color: AppColors.mutedInk)),
                  const SizedBox(height: AppSpacing.sm),
                  PillButton(
                    label: 'Email support',
                    height: 48,
                    onPressed: () => _compose(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Center(
              child: Text('${AppStrings.appName} ${AppStrings.appVersion}',
                  style: AppText.bodySm(color: AppColors.mutedInk)),
            ),
            Center(
              child: TextLink('Share diagnostics',
                  onTap: () => context.push('/diagnostics')),
            ),
          ],
        ),
      ),
    );
  }
}

/// A collapsible white row.
class _FaqRow extends StatefulWidget {
  const _FaqRow({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  State<_FaqRow> createState() => _FaqRowState();
}

class _FaqRowState extends State<_FaqRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      expanded: _open,
      label: widget.question,
      child: GestureDetector(
        onTap: () => setState(() => _open = !_open),
        behavior: HitTestBehavior.opaque,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                    Expanded(
                        child:
                            Text(widget.question, style: AppText.bodyBold())),
                    Icon(
                      _open
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: AppColors.mutedInk,
                    ),
                  ],
                ),
                if (_open) ...[
                  const SizedBox(height: 8),
                  Text(widget.answer,
                      style: AppText.body(color: AppColors.mutedInk)
                          .copyWith(height: 1.5)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
