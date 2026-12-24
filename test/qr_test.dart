import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ops_recruitment/api.dart';
import 'package:ops_recruitment/app_state.dart';
import 'package:ops_recruitment/qr.dart';
import 'package:ops_recruitment/screens/my_qr.dart';
import 'package:ops_recruitment/screens/qr_confirm.dart';
import 'package:provider/provider.dart';

/// Answers the QR requests without a server and remembers what was asked.
class FakeApi extends Api {
  final calls = <String>[];
  Object? scanError, decideError;
  @override
  Future<dynamic> send(String method, String path, {Object? body, Map<String, String>? query, Duration timeout = Duration.zero}) async {
    final decision = body is Map && body.containsKey('approve') ? ' ${body['approve']}' : '';
    calls.add('$path$decision');
    if (path.endsWith('/scan')) {
      if (scanError != null) throw scanError!;
      return {
        'data': {'browser': 'Chrome', 'os': 'macOS', 'ipAddress': '203.0.113.9'},
      };
    }
    if (decideError != null) throw decideError!;
    return null;
  }
}

void main() {
  final token = 'a' * 43;

  Future<void> open(WidgetTester tester, FakeApi api, Widget page) async {
    final state = AppState(api)..me = Me(id: '1', email: 'dara@example.com', name: 'Sok Dara', phone: '+85512345678');
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page)),
                child: const Text('home'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('home'));
    await tester.pumpAndSettle();
  }

  test('reads only our sign-in codes and contact cards', () {
    expect((readCode('https://recruitment.opssolution.tech/qr-login#$token') as LoginCode).token, token);
    expect(readCode('https://recruitment.opssolution.tech/qr-login#short'), isNull);
    expect(readCode('https://recruitment.opssolution.tech/jobs#$token'), isNull);
    expect(readCode('https://example.com'), isNull);
    expect(readCode(''), isNull);
  });

  test('a contact card keeps special characters', () {
    final card = contactCard(name: r'Sok, Dara; "D" \', phone: '+85512345678', email: 'dara@example.com', company: 'OPS\nSolution');
    final read = readCode(card) as ContactCode;
    expect(read.name, r'Sok, Dara; "D" \');
    expect(read.phone, '+85512345678');
    expect(read.email, 'dara@example.com');
    expect(read.company, 'OPS Solution');
    expect((readCode(contactCard(name: 'Dara', email: 'd@example.com')) as ContactCode).phone, isNull);
  });

  testWidgets('shows the computer, and confirms only on Sign in', (tester) async {
    final api = FakeApi();
    await open(tester, api, QrConfirmScreen(token: token));
    expect(find.text('Chrome · macOS'), findsOneWidget);
    expect(find.text('203.0.113.9'), findsOneWidget);
    expect(find.text('dara@example.com'), findsOneWidget);
    expect(api.calls, ['/auth/qr/scan']);
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Confirmed'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('home'), findsOneWidget);
    expect(api.calls, ['/auth/qr/scan', '/auth/qr/decide true'], reason: 'closing after Sign in must not cancel it');
  });

  testWidgets('Cancel and closing both tell the website no', (tester) async {
    for (final leave in [find.text('Cancel'), find.byType(CloseButton)]) {
      final api = FakeApi();
      await open(tester, api, QrConfirmScreen(token: token));
      await tester.tap(leave);
      await tester.pumpAndSettle();
      expect(api.calls, ['/auth/qr/scan', '/auth/qr/decide false']);
    }
  });

  testWidgets('an expired code offers to scan again; a lost connection can be retried', (tester) async {
    final expired = FakeApi()..scanError = ApiException('Expired', code: 'QR_EXPIRED', status: 410);
    await open(tester, expired, QrConfirmScreen(token: token));
    expect(find.text('Expired'), findsOneWidget);
    expect(find.text('Scan again'), findsOneWidget);

    final offline = FakeApi()..decideError = ApiException('Offline');
    await tester.pumpWidget(const SizedBox());
    await open(tester, offline, QrConfirmScreen(token: token));
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Offline'), findsOneWidget);
    offline.decideError = null;
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Confirmed'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('the QR pages fit a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final page in [QrConfirmScreen(token: token), const MyQrScreen()]) {
      await tester.pumpWidget(const SizedBox());
      await open(tester, FakeApi(), page);
      expect(tester.takeException(), isNull);
    }
  });
}
