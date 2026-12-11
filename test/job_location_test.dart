import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ops_recruitment/employer/job_location.dart';
import 'package:ops_recruitment/employer/job_select.dart';
import 'package:ops_recruitment/i18n.dart';

Finder search() => find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'Search options');
JobChoiceSheet page(WidgetTester tester) => tester.widget<JobChoiceSheet>(find.byType(JobChoiceSheet));
Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
  await tester.pumpAndSettle();
}

Future<JobAddressDraft> open(WidgetTester tester) async {
  lang.lang = Lang.en;
  final draft = JobAddressDraft(), controller = TextEditingController();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    draft.dispose();
    controller.dispose();
  });
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ListView(
          children: [
            Form(
              child: JobLocationFields(draft: draft, controller: controller, onChanged: () {}),
            ),
          ],
        ),
      ),
    ),
  );
  await settle(tester);
  await tester.tap(find.byWidgetPredicate((w) => w is JobSelectField && w.label == 'Province / Capital'));
  await tester.pumpAndSettle();
  return draft;
}

Future<void> choose(WidgetTester tester, String name) async {
  final item = page(tester).choices.where((c) => c.aliases.contains(name)).first;
  await tester.enterText(search(), name);
  await tester.pumpAndSettle();
  await tester.tap(find.text(item.label).last);
  await settle(tester);
}

void main() {
  testWidgets('location advances in one full-height sheet and finishes on the street input', (tester) async {
    final draft = await open(tester);
    expect(page(tester).label, 'Province / Capital');
    await choose(tester, 'Phnom Penh');
    expect(page(tester).label, 'District / Khan');
    await choose(tester, 'Chamkar Mon');
    expect(page(tester).label, 'Commune / Sangkat');
    await choose(tester, 'Tonle Basak');
    expect(page(tester).label, 'Village');
    expect(page(tester).choices, isNotEmpty);
    final village = page(tester).choices.first.aliases.last;
    await choose(tester, village);
    expect(find.byType(BottomSheet), findsNothing);
    expect(draft.location, '$village, Tonle Basak, Chamkar Mon, Phnom Penh');
    final street = tester.widget<TextField>(find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'Street, house no., building (optional)'));
    expect(street.focusNode!.hasFocus, true);
  });

  testWidgets('next location list slides from the right and settles at zero', (tester) async {
    await open(tester);
    final province = page(tester).choices.firstWhere((c) => c.aliases.contains('Phnom Penh'));
    await tester.enterText(search(), 'Phnom Penh');
    await tester.pumpAndSettle();
    await tester.tap(find.text(province.label).last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final slide = find.byKey(const ValueKey('address-slide-1'));
    expect(tester.widget<SlideTransition>(slide).position.value.dx, greaterThan(0));
    await tester.pumpAndSettle();
    expect(tester.widget<SlideTransition>(slide).position.value, Offset.zero);
    expect(page(tester).label, 'District / Khan');
    expect(tester.getRect(find.byType(BottomSheet)).top, 0);
  });

  testWidgets('Back preserves selections and Done accepts a partial address', (tester) async {
    final draft = await open(tester);
    await choose(tester, 'Phnom Penh');
    await choose(tester, 'Chamkar Mon');
    await tester.tap(find.byTooltip('Back').last);
    await tester.pumpAndSettle();
    expect(page(tester).label, 'District / Khan');
    expect(page(tester).value, draft.codes[1]);
    await tester.tap(find.text('Done').last);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(draft.location, 'Chamkar Mon, Phnom Penh');
  });

  testWidgets('custom address names also advance and Close never opens the next list', (tester) async {
    final draft = await open(tester);
    await tester.enterText(search(), 'Custom province');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use “Custom province”'));
    await settle(tester);
    expect(page(tester).label, 'District / Khan');
    expect(page(tester).choices, isEmpty);
    await tester.tap(find.byTooltip('Close').last);
    await settle(tester);
    expect(find.byType(BottomSheet), findsNothing);
    expect(draft.province.text, 'Custom province');
    expect(draft.district.text, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
