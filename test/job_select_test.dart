import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ops_recruitment/employer/job_select.dart';
import 'package:ops_recruitment/i18n.dart';

void main() {
  testWidgets('selection sheet fills the screen and keeps controls above the keyboard', (tester) async {
    lang.lang = Lang.en;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: JobSelectField(label: 'Department', value: '', choices: const [JobChoice('it', 'IT & Software')], onChanged: (_) {}),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(JobSelectField));
    await tester.pumpAndSettle();
    final screenHeight = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(tester.getRect(find.byType(BottomSheet)).top, 0);
    expect(tester.getRect(find.byType(BottomSheet)).height, screenHeight);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(BottomSheet)).top, 0);
    expect(tester.getRect(find.byType(TextField)).bottom, lessThan(screenHeight - 300));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  for (final enabled in [true, false]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('empty selector label stays above its placeholder: enabled=$enabled, scale=$scale', (tester) async {
        lang.lang = Lang.en;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              inputDecorationTheme: const InputDecorationTheme(filled: true, contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14), border: OutlineInputBorder()),
            ),
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 350,
                    child: JobSelectField(label: 'District / Khan', value: '', choices: const [], enabled: enabled, onChanged: (_) {}),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final label = tester.getRect(find.text('District / Khan'));
        final placeholder = tester.getRect(find.text('Choose…'));
        expect(label.bottom, lessThanOrEqualTo(placeholder.top));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
