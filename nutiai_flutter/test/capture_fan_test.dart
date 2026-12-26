import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proteinix/widgets/ui/floating_nav_bar.dart';

Future<(List<CaptureAction>, int, Finder)> _pump(WidgetTester tester) async {
  final picked = <CaptureAction>[];
  var taps = 0;
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      bottomNavigationBar: FloatingNavBar(
        destinations: const [
          NavDestination(icon: Icons.home, label: 'Home'),
          NavDestination(icon: Icons.restaurant, label: 'Food'),
          NavDestination(icon: Icons.camera, label: 'Scan'),
          NavDestination(icon: Icons.bar_chart, label: 'Progress'),
          NavDestination(icon: Icons.chat, label: 'Coach'),
        ],
        currentIndex: 0,
        captureIndex: 2,
        onSelect: (_) {},
        onCapture: () => taps++,
        onQuickAction: picked.add,
      ),
    ),
  ));
  return (picked, taps, find.byIcon(Icons.photo_camera_rounded));
}

void main() {
  testWidgets('hold, slide onto Voice and let go picks voice', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (picked, _, button) = await _pump(tester);

    final centre = tester.getCenter(button);
    final g = await tester.startGesture(centre);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Slide to choose'), findsOneWidget);

    await g.moveTo(centre + const Offset(47, -88));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Voice'), findsOneWidget);

    await g.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect(picked, [CaptureAction.voice]);
    expect(find.text('Slide to choose'), findsNothing);
  });

  testWidgets('letting go away from every option cancels', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (picked, _, button) = await _pump(tester);

    final centre = tester.getCenter(button);
    final g = await tester.startGesture(centre);
    await tester.pump(const Duration(milliseconds: 700));
    await g.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect(picked, isEmpty);
  });

  testWidgets('a plain tap still scans', (tester) async {
    final tapped = <int>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        bottomNavigationBar: FloatingNavBar(
          destinations: const [
            NavDestination(icon: Icons.home, label: 'Home'),
            NavDestination(icon: Icons.restaurant, label: 'Food'),
            NavDestination(icon: Icons.camera, label: 'Scan'),
          ],
          currentIndex: 0,
          captureIndex: 2,
          onSelect: (_) {},
          onCapture: () => tapped.add(1),
          onQuickAction: (_) {},
        ),
      ),
    ));
    await tester.tap(find.byIcon(Icons.photo_camera_rounded));
    await tester.pump();
    expect(tapped, [1]);
  });
}
