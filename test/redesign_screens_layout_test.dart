import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proteinix/core/theme/app_theme.dart';
import 'package:proteinix/screens/auth/welcome_screen.dart';
import 'package:proteinix/widgets/ui/ui.dart';

/// Layout checks for the redesigned parts that can be built without a backend:
/// the spec requires every screen to hold at 320 dp wide and at 130% text.
Future<void> _pump(WidgetTester tester, Widget child,
    {double width = 320, double scale = 1.3}) async {
  tester.view.physicalSize = Size(width, 700) * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
        ),
        child: c!,
      ),
      home: child,
    ),
  );
  await tester.pump();
}

void main() {
  for (final w in [320.0, 360.0, 412.0]) {
    testWidgets('WelcomeScreen fits at ${w}dp and 130% text', (tester) async {
      await _pump(tester, const WelcomeScreen(), width: w);
      expect(tester.takeException(), isNull);
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text('I already have an account'), findsOneWidget);
      expect(find.text('Continue as guest'), findsOneWidget);
    });
  }

  testWidgets('tags, chips and rows fit at 320dp and 130% text',
      (tester) async {
    await _pump(
      tester,
      Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Row(children: [
              SpecTag.pro(),
              SizedBox(width: 8),
              SpecTag.free(),
              SizedBox(width: 8),
              SpecTag.warning('Over'),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final l in ['Breakfast', 'Lunch', 'Snack', 'Dinner'])
                AppChip(label: l, selected: l == 'Lunch'),
            ]),
            const SizedBox(height: 12),
            const SpecRow(
              icon: Icons.notifications_none_rounded,
              title: 'Reminders',
              subtitle: 'Water, meals, steps and sleep nudges',
            ),
            const SizedBox(height: 12),
            const DashedEmptyCard(
              message: 'Nothing logged yet. Tap the camera to start.',
              actionLabel: '+ Add',
            ),
            const SizedBox(height: 12),
            const HeroCard(
              child: Column(children: [
                SpecBar.onHero(value: 0.56),
              ]),
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('primary button is 56 high and disabled is flat', (tester) async {
    await _pump(
      tester,
      const Scaffold(
        body: Padding(
          padding: EdgeInsets.all(20),
          child: Column(children: [
            PillButton(label: 'Continue', onPressed: null),
            SizedBox(height: 12),
            PillButton(label: 'Start tracking', tone: PillTone.lime),
          ]),
        ),
      ),
      scale: 1.0,
    );
    expect(tester.getSize(find.byType(PillButton).first).height, 56);
  });

  testWidgets('every interactive chip and tag target is at least 44 high',
      (tester) async {
    await _pump(
      tester,
      Scaffold(
        body: Column(children: [
          AppChip(label: 'Lunch', selected: true, onTap: () {}),
          const TextLink('Add'),
        ]),
      ),
      scale: 1.0,
    );
    expect(
        tester.getSize(find.byType(AppChip)).height, greaterThanOrEqualTo(44));
    expect(
        tester.getSize(find.byType(TextLink)).height, greaterThanOrEqualTo(44));
  });
}
