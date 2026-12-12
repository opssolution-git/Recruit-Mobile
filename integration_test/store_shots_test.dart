import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ops_recruitment/main.dart' as app;
import 'package:ops_recruitment/widgets.dart';

// Temporary: pauses on each App Store screen and writes a marker; the Mac takes the screenshot with simctl.
const mode = String.fromEnvironment('E2E_MODE'); // guest | employer
const email = String.fromEnvironment('E2E_EMAIL');
const password = String.fromEnvironment('E2E_PASSWORD');
const marker = String.fromEnvironment('E2E_MARKER');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('store shots', (tester) async {
    Future<void> settle([int seconds = 2]) async {
      for (var i = 0; i < seconds * 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> shot(String name) async {
      await settle(2);
      File(marker).writeAsStringSync(name);
      // Wait until the Mac has taken it (it deletes the marker).
      for (var i = 0; i < 300 && File(marker).existsSync(); i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tap(Finder f, [int wait = 2]) async {
      if (f.hitTestable().evaluate().isEmpty) {
        final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').where((t) => t.isNotEmpty).join(' | ');
        File('$marker.debug').writeAsStringSync('missing $f\n$texts');
      }
      await tester.tap(f.hitTestable().first);
      await settle(wait);
    }

    app.main();
    await settle(5);
    if (mode == 'guest') {
      await tap(find.text('Jobs'), 6);
      await shot('1-explore');
      final centre = tester.getCenter(find.byType(Scaffold).first);
      for (var i = 0; i < 4; i++) {
        await tester.dragFrom(centre, const Offset(0, -350));
        await settle(1);
      }
      await settle(2);
      await shot('2-jobs');
      await tap(find.byType(JobCard), 4);
      await shot('3-job');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await settle(2);
      await tap(find.text('Companies').last, 5);
      await shot('4-companies');
    } else {
      await tap(find.text('Sign in with email'));
      await tester.enterText(find.byType(TextField).at(0), email);
      await tester.enterText(find.byType(TextField).at(1), password);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(1);
      await tap(find.text('Log in'), 6);
      await shot('4-employer-home');
      await tap(find.text('Candidates'), 3);
      await shot('5-candidates');
      await tap(find.text('Sokha Chan'), 3);
      await shot('6-candidate');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await settle(2);
      await tap(find.text('Jobs'), 3);
      await shot('7-jobs');
    }
  });
}
