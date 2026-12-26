import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../services/guest_mode.dart';
import '../../widgets/ui/ui.dart';

/// First-run landing screen: full deep green, with the app's promise drawn as
/// one big protein ring before any text is read.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const SpecRing(
                            value: 0.68,
                            size: 36,
                            stroke: 5,
                            color: AppColors.amber,
                            track: AppColors.greenMid,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text('Proteinix',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.headlineMd(color: Colors.white)),
                          ),
                          const Spacer(),
                          TextLink('Log in',
                              color: AppColors.mintTint,
                              onTap: () => context.go('/login')),
                        ],
                      ),
                      const Spacer(),
                      Center(
                        child: Semantics(
                          label: 'Protein ring, 62 of 110 grams',
                          child: SpecRing(
                            value: 62 / 110,
                            size: 200,
                            stroke: 18,
                            color: AppColors.amber,
                            track: AppColors.greenMid,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('62g',
                                      style: AppText.number(
                                          color: Colors.white, size: 52)),
                                ),
                                Text('of 110 g protein',
                                    style: AppText.bodySm(
                                        color: AppColors.mintTint)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text('Hit your protein. Every day.',
                          style: AppText.display(color: Colors.white)),
                      const SizedBox(height: 10),
                      Text(
                        'Snap a plate of dal, dosa or paneer and see calories '
                        'and protein in seconds.',
                        style: AppText.body(color: AppColors.mintTint)
                            .copyWith(fontSize: 16, height: 1.5),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 22,
                            height: 8,
                            decoration: BoxDecoration(
                                color: AppColors.mint,
                                borderRadius: BorderRadius.circular(999)),
                          ),
                          const SizedBox(width: 8),
                          for (var i = 0; i < 2; i++) ...[
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                  color: AppColors.greenMid,
                                  shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      PillButton(
                        label: 'Get started',
                        tone: PillTone.lime,
                        onPressed: () => context.go('/signup'),
                      ),
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () => context.go('/login'),
                        child: Container(
                          height: 56,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            border:
                                Border.all(color: AppColors.mint, width: 1.5),
                          ),
                          child: Text('I already have an account',
                              style: AppText.button(color: Colors.white)),
                        ),
                      ),
                      Center(
                        child: TextLink(
                          'Continue as guest',
                          color: AppColors.mintTint,
                          onTap: () async {
                            await GuestMode.enable();
                            if (context.mounted) context.go('/home');
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
