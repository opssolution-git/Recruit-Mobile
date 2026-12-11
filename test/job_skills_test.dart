import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ops_recruitment/api.dart';
import 'package:ops_recruitment/employer/job_skills.dart';
import 'package:ops_recruitment/i18n.dart';

class SkillsApi extends Api {
  final requests = <Map<String, dynamic>>[];
  final pending = <String, Completer<List<String>>>{};
  bool fail = false;
  @override
  Future<dynamic> send(String method, String path, {Object? body, Map<String, String>? query, Duration timeout = const Duration(seconds: 20)}) async {
    expect(path, '/employers/org/jobs/ai-skills');
    expect(timeout, const Duration(seconds: 60));
    final input = Map<String, dynamic>.from(body as Map);
    requests.add(input);
    if (fail) throw ApiException('Offline');
    final q = input['query'] as String;
    final skills = pending.containsKey(q) ? await pending[q]!.future : ['Flutter', 'flutter', 'Dart'];
    return {
      'data': {'skills': skills},
    };
  }
}

Finder search() => find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'Search skills');
Future<void> open(WidgetTester tester, SkillsApi api, {List<String> initial = const [], ValueChanged<List<String>>? onChange}) async {
  lang.lang = Lang.en;
  var selected = [...initial];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, set) => JobSkillsField(
            api: api,
            companyId: 'org',
            skills: selected,
            position: 'Mobile developer',
            industry: 'Information Technology',
            title: 'Flutter developer',
            onChanged: (skills) {
              set(() => selected = skills);
              onChange?.call(skills);
            },
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Select skills'));
  await tester.pumpAndSettle();
}

Future<void> query(WidgetTester tester, String value) async {
  await tester.enterText(search(), value);
  await tester.pump(const Duration(milliseconds: 320));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('full-height skills search fetches API suggestions with context and adds removable chips', (tester) async {
    final api = SkillsApi();
    List<String> selected = [];
    await open(tester, api, onChange: (s) => selected = s);
    expect(tester.getRect(find.byType(BottomSheet)).top, 0);
    await query(tester, 'mobile');
    expect(api.requests.single, {'query': 'mobile', 'selected': [], 'jobFunction': 'Mobile developer', 'industry': 'Information Technology', 'title': 'Flutter developer'});
    expect(find.text('Flutter'), findsOneWidget);
    expect(find.text('flutter'), findsNothing);
    await tester.tap(find.text('Flutter'));
    await tester.pumpAndSettle();
    expect(selected, ['Flutter']);
    expect(find.text('1/15').last, findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Flutter'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove skill Flutter'));
    await tester.pumpAndSettle();
    expect(selected, isEmpty);
  });

  testWidgets('case-insensitive duplicates are hidden and custom skills can be added if API fails', (tester) async {
    final api = SkillsApi()..fail = true;
    List<String> selected = [];
    await open(tester, api, initial: ['Flutter'], onChange: (s) => selected = s);
    await query(tester, 'flutter');
    expect(find.text('Use “flutter”'), findsNothing);
    await query(tester, 'Customer support');
    expect(find.text('Suggestions could not load. Retry or add your own skill.'), findsOneWidget);
    await tester.tap(find.text('Use “Customer support”'));
    await tester.pumpAndSettle();
    expect(selected, ['Flutter', 'Customer support']);
  });

  testWidgets('15-skill limit disables search until a selected chip is removed', (tester) async {
    await open(tester, SkillsApi(), initial: List.generate(15, (i) => 'Skill $i'));
    expect(tester.widget<TextField>(search()).enabled, false);
    expect(find.text('15/15').last, findsOneWidget);
    await tester.tap(find.byTooltip('Remove skill Skill 0').last);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(search()).enabled, true);
    expect(find.text('14/15').last, findsOneWidget);
  });

  testWidgets('stale results cannot replace current recommendations and late responses after dismissal are ignored', (tester) async {
    final api = SkillsApi();
    final first = Completer<List<String>>(), second = Completer<List<String>>();
    api.pending['first'] = first;
    api.pending['second'] = second;
    await open(tester, api);
    await tester.enterText(search(), 'first');
    await tester.pump(const Duration(milliseconds: 320));
    await tester.enterText(search(), 'second');
    await tester.pump(const Duration(milliseconds: 320));
    second.complete(['Current skill']);
    await tester.pumpAndSettle();
    expect(find.text('Current skill'), findsOneWidget);
    first.complete(['Old skill']);
    await tester.pumpAndSettle();
    expect(find.text('Old skill'), findsNothing);
    final late = Completer<List<String>>();
    api.pending['late'] = late;
    await tester.enterText(search(), 'late');
    await tester.pump(const Duration(milliseconds: 320));
    await tester.tap(find.text('Done'));
    // Complete during route dismissal so the progress animation does not hold settle.
    late.complete(['Late skill']);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
