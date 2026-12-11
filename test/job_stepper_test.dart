import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ops_recruitment/employer/job_stepper.dart';
import 'package:ops_recruitment/i18n.dart';

void main() {
  testWidgets('stepper marks completed steps and allows returning without skipping forward', (tester) async {
    lang.lang = Lang.en;
    var step = 1;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, set) => JobStepper(step: step, onStep: (value) => set(() => step = value)),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.tap(find.text('Interview questions'));
    await tester.pumpAndSettle();
    expect(step, 1);
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(step, 0);
    expect(find.byIcon(Icons.check_rounded), findsNothing);
  });

  testWidgets('step navigation stays locked while busy', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: JobStepper(step: 2, enabled: false, onStep: (_) => tapped = true)),
      ),
    );
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(tapped, false);
  });

  testWidgets('compact stepper fits narrow screens with larger text', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
                child: JobStepper(step: 0, onStep: (_) {}),
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(JobStepper)).height, lessThan(120));
    expect(tester.takeException(), isNull);
  });
}
