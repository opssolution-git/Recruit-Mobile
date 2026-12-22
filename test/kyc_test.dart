import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kyc_flow/kyc_flow.dart';
import 'package:ops_recruitment/api.dart';
import 'package:ops_recruitment/kyc.dart';
import 'package:ops_recruitment/notifications.dart';

class _Server implements Api {
  _Server(this.status, {this.configured = true, this.sandbox = true, this.url = 'https://kyc.example/verify/1#token'});
  String status;
  final bool configured, sandbox;
  final String url;
  int starts = 0;

  @override
  Future<CandidateKyc> candidateKyc() async => CandidateKyc.fromJson({
    'configured': configured,
    'status': status,
    'sandbox': status == 'not_started' ? null : sandbox,
    'canStart': configured && status != 'verified' && (status != 'manual_review' || sandbox),
  });

  @override
  Future<String> startKyc(String locale) async {
    starts++;
    status = 'pending';
    return url;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final opened = <Uri>[], links = <Uri>[];
  var outcome = KycFlowOutcome.unsupported;
  setUp(() => outcome = KycFlowOutcome.unsupported);
  var closed = 0;

  Future<void> show(WidgetTester tester, _Server server) async {
    opened.clear();
    links.clear();
    closed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KycCard(
            api: server,
            screens: (context, {required link, locale = 'en', renewLink}) async {
              links.add(link);
              return outcome;
            },
            open: (page) async {
              opened.add(page);
              return true;
            },
            close: () async => closed++,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('opens the KYC screens in the app, then waits for the server\'s answer', (tester) async {
    outcome = KycFlowOutcome.submitted;
    final server = _Server('not_started');
    await show(tester, server);
    await tester.tap(find.text('Verify identity'));
    await tester.pump();
    await tester.pump();
    expect(links.single.toString(), server.url);
    expect(opened, isEmpty);
    expect(find.textContaining('Your photos were sent'), findsOneWidget);
    expect(find.text('Continue verification'), findsNothing);

    server.status = 'manual_review';
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(find.text('Under review'), findsOneWidget);
    expect(find.textContaining('Your photos were sent'), findsNothing);
  });

  testWidgets('leaving the KYC screens early keeps the button to continue', (tester) async {
    outcome = KycFlowOutcome.cancelled;
    await show(tester, _Server('not_started'));
    await tester.tap(find.text('Verify identity'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Continue verification'), findsOneWidget);
    expect(opened, isEmpty);
  });

  testWidgets('opens the KYC page when the screens cannot do it, then shows the result the server reports', (tester) async {
    final server = _Server('not_started');
    await show(tester, server);
    expect(find.text('Not verified'), findsOneWidget);
    await tester.tap(find.text('Verify identity'));
    await tester.pump();
    await tester.pump();
    expect((opened.single.toString(), server.starts), (server.url, 1));

    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(find.text('Continue verification'), findsOneWidget);
    expect(find.text('Test mode'), findsOneWidget);
    expect(closed, 0);

    server.status = 'verified';
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(find.text('Your identity is verified.'), findsOneWidget);
    expect(find.text('Continue verification'), findsNothing);
    expect(closed, 1);
  });

  testWidgets('checks again when the person comes back to the app', (tester) async {
    final server = _Server('pending');
    await show(tester, server);
    expect(find.text('In progress'), findsOneWidget);
    server.status = 'rejected';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('a review in test mode can be started again', (tester) async {
    final server = _Server('manual_review');
    await show(tester, server);
    expect(find.text('Under review'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(server.starts, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a real review in progress cannot be restarted', (tester) async {
    await show(tester, _Server('manual_review', sandbox: false));
    expect(find.text('Under review'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('is hidden when the server has no KYC', (tester) async {
    await show(tester, _Server('not_started', configured: false));
    expect(find.text('Identity verification'), findsNothing);
  });

  testWidgets('only an https page is opened', (tester) async {
    await show(tester, _Server('not_started', url: 'http://kyc.example/verify/1'));
    await tester.tap(find.text('Verify identity'));
    await tester.pump();
    await tester.pump();
    expect(opened, isEmpty);
    await tester.pump(const Duration(seconds: 10));
  });

  test('a KYC decision has its own words and opens the profile', () {
    AppNotification result(String kind) => AppNotification.fromJson({'id': '1', 'kind': kind, 'params': const {}, 'link': profileLink});
    expect(result('cand.kyc_verified').title, 'Identity verified');
    expect(result('cand.kyc_verified').body, contains('approved'));
    expect(result('cand.kyc_rejected').title, 'Identity not verified');
    expect(result('cand.kyc_rejected').body, contains('try again'));
  });
}
