import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ops_recruitment/api.dart';
import 'package:ops_recruitment/app_state.dart';
import 'package:ops_recruitment/employer/applicants.dart';
import 'package:ops_recruitment/employer/interviews.dart';
import 'package:ops_recruitment/i18n.dart';
import 'package:ops_recruitment/main.dart' as app;
import 'package:ops_recruitment/notifications.dart';
import 'package:ops_recruitment/push.dart';
import 'package:ops_recruitment/widgets.dart';
import 'package:provider/provider.dart';

/// Both sides of the app, signed in, against a LOCAL server with test accounts (never production: it changes data).
///   flutter drive --driver test_driver/integration_test.dart --target integration_test/employer_test.dart \
///     --dart-define=RECRUIT_API=http://127.0.0.1:4000 --dart-define=E2E_PASSWORD=PASSWORD \
///     --dart-define=E2E_AI=ID --dart-define=E2E_JOB=ID
const password = String.fromEnvironment('E2E_PASSWORD');
const aiInterview = String.fromEnvironment('E2E_AI');

/// A job without screening questions that seeker@e2e.test has not applied for.
const openJob = String.fromEnvironment('E2E_JOB');

/// Folder on the Mac for screenshots (the simulator can write there); empty = none.
const shotsDir = String.fromEnvironment('E2E_SHOTS');

/// A candidate applies on the website while the recruiter has the app open.
Future<void> applyAsSeeker() async {
  final client = HttpClient();
  Future<HttpClientResponse> post(String path, Object body, [List<Cookie> cookies = const []]) async {
    final q = await client.postUrl(Uri.parse('$apiBase/api/v1$path'));
    q.headers
      ..contentType = ContentType.json
      ..set('Origin', apiBase);
    q.cookies.addAll(cookies);
    q.write(jsonEncode(body));
    return q.close();
  }

  final signIn = await post('/auth/signin', {'email': 'seeker@e2e.test', 'password': password});
  final applied = await post('/candidate/jobs/$openJob/apply', {'answers': <Object>[]}, signIn.cookies);
  expect(applied.statusCode, 201);
  client.close();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var shots = 0;

  Future<void> settle(WidgetTester tester, [int seconds = 2]) async {
    for (var i = 0; i < seconds * 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('employer and job seeker', (tester) async {
    /// Drawn by Flutter itself: the plugin's screenshots are blank on iOS 27, and the permission alert covers the screen.
    Future<void> shot(String name) async {
      if (shotsDir.isEmpty) return;
      final view = tester.binding.renderViews.first;
      // ignore: invalid_use_of_protected_member
      final image = await (view.layer! as OffsetLayer).toImage(Offset.zero & view.size * view.flutterView.devicePixelRatio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shotsDir/${'${++shots}'.padLeft(2, '0')}-$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    }

    Future<void> tap(Finder f, [int wait = 2]) async {
      if (f.evaluate().isEmpty) {
        await tester.scrollUntilVisible(f, 250, scrollable: find.byType(Scrollable).hitTestable().last);
        await settle(tester, 1);
      }
      // Built but still behind the tab bar or a footer: scroll a little more.
      for (var i = 0; i < 4 && f.hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(find.byType(Scrollable).hitTestable().last, const Offset(0, -220));
        await settle(tester, 1);
      }
      await tester.tap(f.hitTestable().last);
      await settle(tester, wait);
    }

    Future<void> back() async {
      final close = find.byTooltip('Close').hitTestable();
      await tester.tap(close.evaluate().isNotEmpty ? close.last : find.byType(BackButton).hitTestable().last);
      await settle(tester);
    }

    Future<void> signIn(String email) async {
      await tap(find.text('Sign in with email'));
      await tester.enterText(find.byType(TextField).at(0), email);
      await tester.enterText(find.byType(TextField).at(1), password);
      await settle(tester, 1);
      await tap(find.text('Log in'), 5);
    }

    Future<void> signOut(String tab) async {
      await tap(find.text(tab));
      await tap(find.text('Sign out'));
      await tap(find.text('Sign out'), 4);
      expect(find.text('Sign in with email'), findsOneWidget);
    }

    app.main();
    await settle(tester, 4);
    await shot('start');

    // ----- recruiter
    await signIn('recruiter@e2e.test');
    await shot('recruiter-home');
    expect(unreadNotifications.value, greaterThanOrEqualTo(2));

    // Live: the banner appears by itself, the badge goes up, and View opens the applicant.
    final before = unreadNotifications.value;
    await applyAsSeeker();
    await settle(tester, 4);
    expect(find.text('New application'), findsWidgets);
    expect(unreadNotifications.value, before + 1);
    await shot('live-banner');
    await tap(find.text('View'), 4);
    expect(find.text('Team notes'), findsWidgets);
    expect(unreadNotifications.value, before);
    await back();
    await tap(find.byTooltip('Notifications'), 3);
    await shot('notifications');
    await tap(find.byTooltip('Notification settings'), 3);
    await shot('notification-settings');
    await back();
    await back();

    await tap(find.text('Candidates'), 3);
    await shot('candidates');
    final list = find.descendant(of: find.byType(ApplicantList), matching: find.byType(ListView)).hitTestable().last;
    for (var i = 0; i < 14; i++) {
      await tester.drag(list, const Offset(0, -900));
      await settle(tester, 1);
    }
    expect(find.text('Applicant 70'), findsOneWidget, reason: 'Scrolling loads every page.');
    await tester.enterText(find.byType(TextField).hitTestable().first, 'Seeker');
    await settle(tester, 3);
    expect(find.byType(ApplicantCard), findsNWidgets(2));
    await tap(find.text('Seeker Dara'), 3);
    await shot('candidate');
    await tap(find.text('CV'), 4);
    await shot('candidate-cv');
    await back();
    await tap(find.text('Interview'), 3);
    await shot('schedule');
    await tester.enterText(find.byType(TextField).hitTestable().first, 'https://meet.example.com/e2e');
    await tap(find.widgetWithText(PrimaryButton, 'Schedule interview'), 4);
    expect(find.textContaining('Tomorrow, 9:00'), findsOneWidget);
    await tap(find.text('Add').first);
    await tester.enterText(find.byType(TextField).hitTestable().last, 'Good first call');
    await settle(tester, 1);
    await tap(find.text('Add').last, 3);
    expect(find.text('Good first call'), findsWidgets);
    await tap(find.text('Move to…'));
    await shot('move-sheet');
    await tap(find.text('Screening'), 4);
    expect(find.textContaining('Moved to Screening'), findsOneWidget);
    await back();

    await tap(find.text('Interviews'), 3);
    await shot('interviews');
    await tap(find.byType(InterviewCard), 3);
    await shot('interview');
    await tap(find.text('Give feedback'));
    await tap(find.byTooltip('4 / 5'), 1);
    await tap(find.text('Hire'), 1);
    await shot('feedback');
    await tap(find.text('Save feedback'), 3);
    expect(find.text('Change my feedback'), findsOneWidget);
    await back();
    await tap(find.text('AI results'));
    await shot('ai-results');

    await tap(find.text('Jobs'), 3);
    await shot('jobs');
    await tap(find.text('Senior Accountant'), 3);
    await shot('job');
    await tap(find.text('Close job'));
    await tap(find.text('Close job'), 4);
    // The test company is on a trial with more open jobs than allowed, so the server says no.
    await tap(find.text('Open again'), 1);
    expect(find.textContaining('reached its number of open jobs'), findsOneWidget);
    await settle(tester, 4);
    await back();

    // A push tap opens the right screen and marks the notification read.
    final (items, unread) = await notificationsOf(tester);
    final news = items.firstWhere((n) => n.kind == 'emp.new_application' && !n.read);
    Push.instance.opened.add((id: news.id, link: news.link!));
    await settle(tester, 4);
    expect(find.text('Seeker Dara'), findsWidgets);
    expect(unreadNotifications.value, unread - 1);
    await back();
    Push.instance.opened.add((id: '', link: '/dashboard/interviews/ai/$aiInterview'));
    await settle(tester, 4);
    expect(find.text('Your decision'), findsOneWidget);
    await shot('ai-report');
    await back();

    await tap(find.text('Account'));
    await shot('account');

    // Longer Khmer words and Chinese must fit (an overflow fails the test).
    for (final l in [Lang.km, Lang.zh]) {
      await lang.set(l);
      await settle(tester);
      for (final tab in ['Home', 'Candidates', 'Interviews', 'Jobs', 'Account']) {
        await tap(find.text(t(tab)), 2);
        await shot('${l.name}-${tab.toLowerCase()}');
        if (tab == 'Candidates') expect(find.text(l == Lang.km ? 'ថ្មី' : '新申请'), findsWidgets, reason: 'Stage names follow the language.');
      }
      Push.instance.opened.add((id: '', link: news.link!));
      await settle(tester, 3);
      await shot('${l.name}-candidate');
      await back();
    }
    await lang.set(Lang.en);
    await settle(tester);
    await signOut('Account');

    // ----- company admin
    await signIn('admin@e2e.test');
    await shot('admin-home');
    Push.instance.opened.add((id: '', link: '/dashboard/approvals'));
    await settle(tester, 4);
    await shot('approvals');
    expect(find.text('Finance Lead'), findsOneWidget);
    await tap(find.text('Approve').last);
    await shot('approve-ask');
    await tap(find.text('Approve').last, 4);
    expect(find.text('Finance Lead'), findsNothing);
    await back();
    await signOut('Account');

    // ----- no company
    await signIn('lonely@e2e.test');
    expect(find.text('No company yet'), findsOneWidget);
    await shot('no-company');
    await tap(find.text('Sign out'));
    await tap(find.text('Sign out'), 4);

    // ----- job seeker
    await signIn('seeker@e2e.test');
    await shot('seeker-home');
    for (final tab in ['Companies', 'Saved', 'Profile']) {
      await tap(find.text(tab), 3);
      await shot('seeker-${tab.toLowerCase()}');
    }
    Push.instance.opened.add((id: '', link: '/me?tab=applications'));
    await settle(tester, 4);
    await shot('seeker-notifications');
    await back();
    await signOut('Profile');
  });
}

Future<(List<AppNotification>, int)> notificationsOf(WidgetTester tester) =>
    tester.element(find.byType(Navigator).first).read<AppState>().api.notifications();
