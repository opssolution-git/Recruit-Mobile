import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ops_recruitment/screens/job_list.dart';
import 'package:ops_recruitment/main.dart' as app;

/// Taps through the app as a guest and takes a screenshot of each screen.
/// Run on a simulator: flutter drive --driver test_driver/integration_test.dart --target integration_test/walkthrough_test.dart
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester tester, [int seconds = 2]) async {
    for (var i = 0; i < seconds * 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('guest walkthrough', (tester) async {
    app.main();
    await settle(tester, 4);
    await binding.convertFlutterSurfaceToImage();
    await settle(tester);
    await binding.takeScreenshot('01-sign-in');
    await tester.tap(find.text('English'));
    await settle(tester, 2);
    await binding.takeScreenshot('01b-language');
    await tester.tap(find.text('English').last);
    await settle(tester, 2);

    await tester.tap(find.text('Sign in with email'));
    await settle(tester, 2);
    await binding.takeScreenshot('02-email-form');
    await tester.enterText(find.byType(TextField).first, 'someone@example.com');
    await settle(tester, 1);
    await binding.takeScreenshot('03-typing');

    await tester.tap(find.text('Other ways to sign in'));
    await settle(tester, 2);
    await tester.tap(find.text('Sign up'));
    await settle(tester, 2);
    await tester.enterText(find.byType(TextField).at(1), 'short');
    await tester.tap(find.text('Create account').last);
    await settle(tester, 1);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester, 1);
    await binding.takeScreenshot('03b-signup');
    await tester.tap(find.text('Terms of Service'));
    await settle(tester, 3);
    await binding.takeScreenshot('03c-terms');
    await tester.tapAt(const Offset(200, 60));
    await settle(tester, 2);
    await tester.tap(find.text('Already have an account? Log in'));
    await settle(tester, 2);
    await tester.tap(find.text('Other ways to sign in'));
    await settle(tester, 2);
    await tester.tap(find.text('Jobs'));
    await settle(tester, 5);
    await binding.takeScreenshot('04-explore');

    for (final (i, tab) in ['Companies', 'Saved', 'Profile'].indexed) {
      await tester.tap(find.text(tab).last);
      await settle(tester, 4);
      await binding.takeScreenshot('0${5 + i}-${tab.toLowerCase()}');
    }

    await tester.tap(find.text('About OPS Talent'));
    await settle(tester, 2);
    await binding.takeScreenshot('08-about');
    await tester.tap(find.text('Close'));
    await settle(tester, 1);

    await tester.tap(find.text('Explore').last);
    await settle(tester, 1);
    await tester.tap(find.byTooltip('Search').first);
    await settle(tester, 3);
    await binding.takeScreenshot('09-search');
    await tester.enterText(find.byType(TextField).last, 'dev');
    await settle(tester, 3);
    await binding.takeScreenshot('10-search-results');

    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester, 1);
    await tester.tap(find.byType(JobTile).first);
    await settle(tester, 3);
    await binding.takeScreenshot('11-job');
  });
}
