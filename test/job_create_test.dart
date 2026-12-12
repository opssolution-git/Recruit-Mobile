import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ops_recruitment/api.dart';
import 'package:ops_recruitment/app_state.dart';
import 'package:ops_recruitment/employer/employer_api.dart';
import 'package:ops_recruitment/employer/job_create.dart';
import 'package:ops_recruitment/employer/job_options.dart';
import 'package:ops_recruitment/employer/job_select.dart';
import 'package:ops_recruitment/employer/jobs.dart';
import 'package:ops_recruitment/i18n.dart';
import 'package:provider/provider.dart';

class JobApi extends Api {
  final calls = <({String method, String path, Object? body})>[];
  bool failPublish = false, failCreate = false, loseCreateResponse = false, failQuestions = false, failSettings = false;
  bool failLists = false;
  bool noEligibleMembers = false;
  String? companyIndustry;
  bool failGenerate = false;
  Completer<void>? generationGate;
  Duration? generationTimeout;
  List<Map<String, dynamic>>? generatedQuestions;
  int? addedCount;
  int? createErrorStatus;
  Iterable<({String method, String path, Object? body})> get writes => calls.where((c) => c.method != 'GET');
  @override
  Future<dynamic> send(String method, String path, {Object? body, Map<String, String>? query, Duration timeout = const Duration(seconds: 20)}) async {
    calls.add((method: method, path: path, body: body));
    if (method == 'GET') {
      if (failLists) throw ApiException('Offline');
      if (path == '/employers/org') {
        return {
          'data': {'industry': companyIndustry},
        };
      }
      if (path.endsWith('/departments')) {
        return {
          'data': [
            {'id': 'dept', 'name': 'Engineering'},
          ],
        };
      }
      if (path.endsWith('/requisitions')) {
        return {
          'data': [
            {'id': 'req', 'roleTitle': 'Developer', 'status': 'approved'},
            {'id': 'closed', 'roleTitle': 'Closed request', 'status': 'closed'},
          ],
        };
      }
      if (path.endsWith('/members')) {
        if (noEligibleMembers) return {'data': <Object>[]};
        return {
          'data': [
            {'id': 'recruiter', 'fullName': 'Dara', 'status': 'active', 'role': 'recruiter'},
            {'id': 'recruiter', 'fullName': 'Dara', 'status': 'active', 'role': 'employer_admin'},
            {'id': 'reviewer', 'fullName': 'Reviewer', 'status': 'active', 'role': 'interview_reviewer'},
          ],
        };
      }
      return {'data': <Object>[]};
    }
    if (path.endsWith('/ai-skills')) {
      return {
        'data': {
          'skills': ['Flutter', 'Dart'],
        },
      };
    }
    if (path.endsWith('/ai-interview-questions')) {
      generationTimeout = timeout;
      if (generationGate != null) await generationGate!.future;
      if (failGenerate) throw ApiException('AI temporarily unavailable', status: 503);
      return {
        'data': {
          'aiModel': 'test-model',
          'questions': generatedQuestions ?? List.generate(10, (i) => {'textEn': 'Interview question number $i?', 'category': 'technical'}),
        },
      };
    }
    if (path.endsWith('/ai-description')) {
      return {
        'data': {'description': 'AI drafted responsibilities and benefits.'},
      };
    }
    if (path.endsWith('/status')) {
      if (failPublish) throw ApiException('Plan required');
      return null;
    }
    if (path.endsWith('/interview-questions')) {
      if (failQuestions) throw ApiException('Connection interrupted');
      return {
        'data': {
          'added': List.generate(addedCount ?? ((body as Map)['questions'] as List).length, (i) => {'id': '$i'}),
        },
      };
    }
    if (path.endsWith('/interview-settings')) {
      if (failSettings) throw ApiException('Server unavailable', status: 503);
      return {'data': {}};
    }
    if (failCreate) throw ApiException('Server unavailable', status: 400);
    if (loseCreateResponse) throw ApiException('Connection interrupted', status: createErrorStatus);
    return {
      'data': {'id': 'new-job'},
    };
  }
}

EmployerCompany company(String role) => EmployerCompany(id: 'org', name: 'OPS', slug: 'ops', role: role);
Finder field(String label) => find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == label);
Future<void> tap(WidgetTester tester, String label) async {
  final matches = find.text(label);
  if (matches.evaluate().isEmpty) {
    await tester.scrollUntilVisible(matches, 500, scrollable: find.byType(Scrollable).first, maxScrolls: 30);
  }
  final target = matches.last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> select(WidgetTester tester, String label, String value) async {
  final target = find.byWidgetPredicate((w) => w is JobSelectField && w.label == label);
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pumpAndSettle();
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  final widget = tester.widget<JobSelectField>(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
  expect(tester.getRect(find.byType(BottomSheet)).top, 0);
  if (value.isEmpty) {
    await tester.tap(find.text('Clear').last);
  } else {
    await tester.enterText(field('Search options'), value);
    await tester.pumpAndSettle();
    final choice = widget.choices.where((c) => c.value == value || c.label == value || c.keywords == value || c.aliases.contains(value)).firstOrNull;
    if (choice != null) {
      expect(find.text('Use “$value”'), findsNothing);
      await tester.tap(find.text(choice.label).last);
    } else {
      await tester.tap(find.text('Use “$value”').last);
    }
  }
  await tester.pumpAndSettle();
  if (['Province / Capital', 'District / Khan', 'Commune / Sangkat', 'Village'].contains(label) && find.byType(BottomSheet).evaluate().isNotEmpty) {
    await tester.tap(find.byTooltip('Close').last);
    await tester.pumpAndSettle();
  }
}

Future<void> enter(WidgetTester tester, String label, String value) async {
  if (find.byWidgetPredicate((w) => w is JobSelectField && w.label == label).evaluate().isNotEmpty) {
    return select(tester, label, value);
  }
  final target = field(label);
  await tester.ensureVisible(target);
  await tester.enterText(target, value);
  await tester.pump();
}

Future<AppState> openForm(WidgetTester tester, JobApi api, {String role = 'recruiter', bool withUser = false}) async {
  lang.lang = Lang.en;
  tester.view.physicalSize = const Size(430, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final state = AppState(api);
  if (withUser) state.me = Me.fromJson({'id': 'recruiter', 'email': 'dara@example.com'});
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: state,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<String>(builder: (_) => CreateJobScreen(company: company(role)))),
              child: const Text('Start'),
            ),
          ),
        ),
      ),
    ),
  );
  await tap(tester, 'Start');
  return state;
}

Future<void> details(WidgetTester tester) async {
  await enter(tester, 'Position', 'Software Engineer');
  await enter(tester, 'Province / Capital', 'Phnom Penh');
}

Future<void> description(WidgetTester tester) async {
  await tap(tester, 'Next');
  await enter(tester, 'Job title', 'Mobile developer');
  await enter(tester, 'Job description', 'Build our mobile app.');
  await tap(tester, 'Next');
}

Future<void> fill(WidgetTester tester) async {
  await details(tester);
  await description(tester);
}

Future<void> question(WidgetTester tester) async {
  await tap(tester, 'Add interview question');
  await enter(tester, 'Interview question in English', 'How would you test a mobile app?');
  await tester.ensureVisible(find.byTooltip('Fewer questions'));
  await tester.pumpAndSettle();
  for (var i = 0; i < 4; i++) {
    await tester.tap(find.byTooltip('Fewer questions'));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('three steps validate details and retain text across Back and Next', (tester) async {
    final api = JobApi();
    await openForm(tester, api);
    expect(field('Job title'), findsNothing);
    await tap(tester, 'Next');
    expect(find.text('This field is required.'), findsNWidgets(2));
    expect(api.writes, isEmpty);
    await details(tester);
    await tap(tester, 'Next');
    await enter(tester, 'Job title', 'Mobile developer');
    await tap(tester, 'Back');
    expect(tester.widget<TextField>(field('Position')).controller!.text, 'Software Engineer');
    await tap(tester, 'Next');
    expect(tester.widget<TextField>(field('Job title')).controller!.text, 'Mobile developer');
    await enter(tester, 'Job description', 'Build our mobile app.');
    await tap(tester, 'Next');
    expect(find.text('Publish job'), findsOneWidget);
    expect(api.writes, isEmpty);
  });

  testWidgets('details follow the website section order', (tester) async {
    await openForm(tester, JobApi());
    final labels = [
      'How do you want to screen applicants?',
      'Position',
      'Department',
      'Industry',
      'Employment type',
      'Location',
      'Skills',
      'Job labels',
      'Notify when someone applies',
      'Salary',
      'Posting dates',
    ];
    final positions = [for (final label in labels) tester.getTopLeft(find.text(label).first).dy];
    for (var i = 1; i < positions.length; i++) {
      expect(positions[i], greaterThan(positions[i - 1]), reason: labels[i]);
    }
  });

  testWidgets('AI draft appears between title and description and uses the job context', (tester) async {
    final api = JobApi();
    await openForm(tester, api);
    await details(tester);
    await tap(tester, 'Next');
    await enter(tester, 'Job title', 'Mobile developer');
    await enter(tester, 'Skills, duties, hours…', 'Flutter, full time');
    expect(tester.getTopLeft(find.text('Job title').first).dy, lessThan(tester.getTopLeft(find.text('AI Draft')).dy));
    await tap(tester, 'Draft with AI');
    expect(tester.widget<TextField>(field('Job description')).controller!.text, 'AI drafted responsibilities and benefits.');
    final request = api.writes.single.body as Map;
    expect(request['title'], 'Mobile developer');
    expect(request['notes'], 'Flutter, full time');
    expect(request['location'], 'Phnom Penh');
    expect(request['employmentType'], 'full_time');
  });

  testWidgets('address hierarchy composes the website format and clears dependent fields', (tester) async {
    final api = JobApi();
    await openForm(tester, api);
    await enter(tester, 'Province / Capital', 'Phnom Penh');
    await enter(tester, 'District / Khan', 'Chamkar Mon');
    await enter(tester, 'Commune / Sangkat', 'Tonle Basak');
    await enter(tester, 'Village', 'Phum 2');
    await enter(tester, 'Street, house no., building (optional)', 'Street 1');
    await enter(tester, 'Position', 'Developer');
    await description(tester);
    await tap(tester, 'Save draft');
    expect((api.writes.single.body as Map)['location'], 'Street 1, Phum 2, Tonle Basak, Chamkar Mon, Phnom Penh');
  });

  testWidgets('Save draft cannot bypass salary or province validation by changing steps', (tester) async {
    final api = JobApi();
    await openForm(tester, api);
    await details(tester);
    await enter(tester, 'Salary from', 'abc');
    await tap(tester, 'Save draft');
    expect(field('Job title'), findsNothing);
    expect(find.text('Enter a valid salary amount.'), findsOneWidget);
    expect(api.writes, isEmpty);
    await enter(tester, 'Salary from', '500');
    await enter(tester, 'Province / Capital', '');
    await enter(tester, 'Street, house no., building (optional)', 'Street 1');
    await tap(tester, 'Save draft');
    expect(field('Job title'), findsNothing);
    expect(find.text('This field is required.'), findsOneWidget);
    expect(api.writes, isEmpty);
  });

  testWidgets('department select searches built-ins and clears the name when picking an existing department', (tester) async {
    await openForm(tester, JobApi());
    await select(tester, 'Department', 'Human Resources');
    final options = tester.widget<JobOptionsFields>(find.byType(JobOptionsFields)).options;
    expect(options.departmentName.text, 'Human Resources');
    expect(options.departmentId, isNull);
    await select(tester, 'Department', 'Engineering');
    expect(options.departmentId, 'dept');
    expect(options.departmentName.text, isEmpty);
    await select(tester, 'Department', '');
    expect(options.departmentId, isNull);
    expect(options.departmentName.text, isEmpty);
  });

  testWidgets('industry preserves company defaults and legacy values; clearing stays cleared across steps', (tester) async {
    final api = JobApi()..companyIndustry = 'IT (legacy)';
    await openForm(tester, api, withUser: true);
    final options = tester.widget<JobOptionsFields>(find.byType(JobOptionsFields)).options;
    expect(options.industry.text, 'IT (legacy)');
    expect(options.recruiters, {'recruiter'});
    await select(tester, 'Industry', 'Information Technology');
    expect(options.industry.text, 'Information Technology');
    await select(tester, 'Industry', '');
    await details(tester);
    await tap(tester, 'Next');
    await tap(tester, 'Back');
    expect(options.industry.text, isEmpty);
  });

  testWidgets('address selection preserves children on same parent and resets them on a different parent', (tester) async {
    await openForm(tester, JobApi());
    await select(tester, 'Province / Capital', 'Phnom Penh');
    await select(tester, 'District / Khan', 'Chamkar Mon');
    await select(tester, 'Commune / Sangkat', 'Tonle Basak');
    final district = find.byWidgetPredicate((w) => w is JobSelectField && w.label == 'District / Khan');
    final commune = find.byWidgetPredicate((w) => w is JobSelectField && w.label == 'Commune / Sangkat');
    final selectedDistrict = tester.widget<JobSelectField>(district).value;
    await select(tester, 'Province / Capital', 'Phnom Penh');
    expect(tester.widget<JobSelectField>(district).value, selectedDistrict);
    await select(tester, 'Province / Capital', 'Kampot');
    expect(tester.widget<JobSelectField>(district).value, isEmpty);
    expect(tester.widget<JobSelectField>(commune).value, isEmpty);
    expect(tester.widget<JobSelectField>(commune).enabled, false);
  });

  testWidgets('exact Khmer address search uses the canonical province and keeps district choices', (tester) async {
    await openForm(tester, JobApi());
    await select(tester, 'Province / Capital', 'ភ្នំពេញ');
    final province = tester.widget<JobSelectField>(find.byWidgetPredicate((w) => w is JobSelectField && w.label == 'Province / Capital'));
    final district = tester.widget<JobSelectField>(find.byWidgetPredicate((w) => w is JobSelectField && w.label == 'District / Khan'));
    expect(province.value.startsWith('custom:'), false);
    expect(district.choices, isNotEmpty);
    expect(district.enabled, true);
  });

  testWidgets('selector cancel leaves value unchanged and empty searches show feedback', (tester) async {
    await openForm(tester, JobApi());
    await select(tester, 'Industry', 'Information Technology');
    final target = find.byWidgetPredicate((w) => w is JobSelectField && w.label == 'Industry');
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
    await tester.enterText(field('Search options'), 'not-a-real-industry');
    await tester.pumpAndSettle();
    expect(find.text('No matching options'), findsOneWidget);
    await tester.tap(find.byTooltip('Close').last);
    await tester.pumpAndSettle();
    expect(tester.widget<JobSelectField>(target).value, 'Information Technology');
  });

  testWidgets('invalid salary and maps link block advancing', (tester) async {
    final api = JobApi();
    await openForm(tester, api);
    await details(tester);
    await enter(tester, 'Salary from', '700');
    await enter(tester, 'Salary to', '500');
    await tap(tester, 'Next');
    expect(find.text('Maximum salary must be at least the minimum.'), findsOneWidget);
    await enter(tester, 'Salary to', '900');
    await enter(tester, 'Google Maps link', 'https://example.com/maps');
    await tap(tester, 'Next');
    expect(find.text('Enter a valid HTTPS Google Maps link.'), findsOneWidget);
    expect(api.writes, isEmpty);
  });

  testWidgets('draft keeps website fields and always publishes the address', (tester) async {
    final api = JobApi();
    final state = await openForm(tester, api);
    await details(tester);
    await select(tester, 'Department', 'IT & Software');
    await select(tester, 'Industry', 'Information Technology');
    await enter(tester, 'Google Maps link', 'https://maps.app.goo.gl/abc');
    await tap(tester, 'Expat OK');
    await tap(tester, 'Dara · Recruiter');
    await tap(tester, 'Hiring manager reviews new applicants');
    await tap(tester, 'Fresh graduates welcome');
    await tap(tester, 'Next');
    await enter(tester, 'Job title', 'Mobile developer');
    await enter(tester, 'Job description', 'Build our mobile app.');
    await tap(tester, 'Next');
    await tap(tester, 'Save draft');
    expect(api.writes.length, 1);
    final body = api.writes.single.body as Map;
    expect(body['departmentName'], 'IT & Software');
    expect(body['industry'], 'Information Technology');
    expect(body['showLocation'], true);
    expect(body['openTo'], ['expatriate']);
    expect(body['recruiterIds'], ['recruiter']);
    expect(body['managerReview'], true);
    expect(body['labels'], ['onsite', 'fresh_graduate']);
    expect(body['screeningQuestions'], isEmpty);
    expect(body.containsKey('requisitionId'), false);
    expect((body['translations'] as List).length, 1);
    expect(state.employerChanges.value, 1);
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('website-style chips toggle labels, eligibility and recipients without losing the payload', (tester) async {
    final api = JobApi();
    await openForm(tester, api, withUser: true);
    final options = tester.widget<JobOptionsFields>(find.byType(JobOptionsFields)).options;
    expect(options.recruiters, {'recruiter'});
    await tap(tester, 'Remote');
    expect(options.labels, {'remote'});
    await tap(tester, 'Remote');
    expect(options.labels, isEmpty);
    await tap(tester, 'On-site');
    await tap(tester, 'Hybrid');
    expect(options.labels, {'hybrid'});
    await tap(tester, 'Urgent hiring');
    await tap(tester, 'Fresh graduates welcome');
    await tap(tester, 'Repatriate');
    await tap(tester, 'Expat OK');
    await tap(tester, 'Dara · Recruiter');
    expect(options.recruiters, isEmpty);
    await tap(tester, 'Dara · Recruiter');
    await tap(tester, 'Hiring manager reviews new applicants');
    expect(find.text('New applicants go to Auto-Screen and wait for an OK or No with a note. HR can still move them at any time.'), findsOneWidget);
    await fill(tester);
    await tap(tester, 'Save draft');
    final payload = api.writes.first.body as Map;
    expect(payload['labels'], unorderedEquals(['hybrid', 'urgent', 'fresh_graduate']));
    expect(payload['openTo'], unorderedEquals(['repatriate', 'expatriate']));
    expect(payload['recruiterIds'], ['recruiter']);
    expect(payload['managerReview'], true);
  });

  testWidgets('notification box is hidden when there are no eligible members, like the website', (tester) async {
    await openForm(tester, JobApi()..noEligibleMembers = true);
    expect(find.text('Notify when someone applies'), findsNothing);
    expect(find.text('Hiring manager reviews new applicants'), findsNothing);
  });

  testWidgets('remaining job selectors use full-height sheets and save the selected values', (tester) async {
    final api = JobApi();
    await openForm(tester, api);
    await details(tester);
    await select(tester, 'Employment type', 'part_time');
    await select(tester, 'Currency', 'KHR');
    await tap(tester, 'AI interview');
    await description(tester);
    await select(tester, 'Interview mode', 'voice');
    await question(tester);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    expect(find.byType(DropdownButtonFormField<int>), findsNothing);
    await tap(tester, 'Save draft');
    final payload = api.writes.first.body as Map;
    expect(payload['employmentType'], 'part_time');
    expect(payload['currency'], 'KHR');
    expect(payload['hiringFlow'], 'ai_interview');
    expect(payload['aiInterviewMode'], 'voice');
    expect(api.writes.firstWhere((c) => c.path.endsWith('/interview-settings')).body, {'questionsPerCandidate': 1});
  });

  testWidgets('AI generation uses job context, supports editing/categories, and saves only chosen questions', (tester) async {
    final api = JobApi();
    await openForm(tester, api);
    await fill(tester);
    await enter(tester, 'Focus (optional), e.g. Excel skills, night shifts', 'Customer support');
    await tap(tester, '20');
    await tap(tester, 'Generate');
    final request = api.writes.firstWhere((c) => c.path.endsWith('/ai-interview-questions')).body as Map;
    expect(request['count'], 20);
    expect(request['hint'], 'Customer support');
    expect(request['title'], 'Mobile developer');
    expect(request['jobFunction'], 'Software Engineer');
    expect(api.generationTimeout, const Duration(seconds: 120));
    final options = tester.widget<JobOptionsFields>(find.byType(JobOptionsFields)).options;
    expect(options.questions.length, 10);
    expect(find.textContaining('returned 10 of 20'), findsNothing);
    await tap(tester, 'Clear selection');
    final selected = find.byType(Checkbox).first;
    await tester.ensureVisible(selected);
    await tester.pumpAndSettle();
    await tester.tap(selected);
    await tester.pumpAndSettle();
    final edit = find.byTooltip('Edit question').first;
    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await enter(tester, 'Interview question in English', 'Describe your approach to customer support.');
    await tap(tester, 'Motivation');
    await tap(tester, 'Done');
    await tester.ensureVisible(find.byTooltip('Fewer questions'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byTooltip('Fewer questions'));
      await tester.pumpAndSettle();
    }
    await tap(tester, 'Save draft');
    final body = api.writes.firstWhere((c) => c.path.endsWith('/new-job/interview-questions')).body as Map;
    final question = (body['questions'] as List).single as Map;
    expect(question['textEn'], 'Describe your approach to customer support.');
    expect(question['category'], 'motivation');
    expect(question['source'], 'ai');
    expect(question['aiModel'], 'test-model');
    expect(question['edited'], true);
  });

  testWidgets('generation merges unique drafts and drops unfinished manual placeholders', (tester) async {
    final api = JobApi()
      ..generatedQuestions = [
        {'textEn': 'Tell us about teamwork.', 'category': 'teamwork'},
        {'textEn': 'tell us about teamwork!', 'category': 'teamwork'},
        {'textEn': 'Explain your technical experience.', 'category': 'technical'},
      ];
    await openForm(tester, api);
    await fill(tester);
    await tap(tester, 'Add interview question');
    await tap(tester, 'Generate');
    final options = tester.widget<JobOptionsFields>(find.byType(JobOptionsFields)).options;
    expect(options.questions.length, 2);
    expect(options.questions.every((q) => q.source == 'ai'), true);
    expect(find.textContaining('skipped 1'), findsNothing);
    expect(find.text('Not enough: 2 ready — add 3 more.'), findsOneWidget);
    await tap(tester, 'Clear all');
    expect(options.questions, isEmpty);
    expect(options.customInterviewSettings, false);
    await tap(tester, 'Save draft');
    expect(api.writes.where((c) => c.path.endsWith('/new-job/interview-questions')), isEmpty);
  });

  testWidgets('AI generation stops at the draft cap and clearing makes room again', (tester) async {
    final api = JobApi()..generatedQuestions = List.generate(50, (i) => {'textEn': 'Question $i?', 'category': 'technical'});
    await openForm(tester, api);
    await fill(tester);
    await tap(tester, '50');
    await tap(tester, 'Generate');
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Generate')).onPressed, isNull);
    expect(find.text('Choose a smaller batch or remove questions. Up to 50 draft questions can be kept.'), findsOneWidget);
    expect(api.writes.where((c) => c.path.endsWith('/ai-interview-questions')).length, 1);
    await tap(tester, 'Clear all');
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Generate')).onPressed, isNotNull);
  });

  testWidgets('custom generation count validates whole numbers and retains the requested number of drafts', (tester) async {
    final api = JobApi();
    await openForm(tester, api);
    await fill(tester);
    await tap(tester, 'Custom');
    await enter(tester, 'Number of questions', '0');
    await tap(tester, 'Done');
    expect(find.text('Enter a whole number from 1 to 50.'), findsOneWidget);
    await enter(tester, 'Number of questions', '7');
    await tap(tester, 'Done');
    expect(find.text('Custom: 7'), findsOneWidget);
    await tap(tester, 'Generate');
    final options = tester.widget<JobOptionsFields>(find.byType(JobOptionsFields)).options;
    expect(options.questions.length, 7);
    final request = api.writes.firstWhere((c) => c.path.endsWith('/ai-interview-questions')).body as Map;
    expect(request['count'], 10);
  });

  testWidgets('AI errors preserve manually written questions and allow saving them', (tester) async {
    final api = JobApi()..failGenerate = true;
    await openForm(tester, api);
    await fill(tester);
    await question(tester);
    await tap(tester, 'Generate');
    expect(find.text('AI temporarily unavailable'), findsOneWidget);
    final options = tester.widget<JobOptionsFields>(find.byType(JobOptionsFields)).options;
    expect(options.questions.single.en.text, 'How would you test a mobile app?');
    await tap(tester, 'Save draft');
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('saving and navigation are disabled while AI generation is pending', (tester) async {
    final gate = Completer<void>();
    final api = JobApi()..generationGate = gate;
    await openForm(tester, api);
    await fill(tester);
    // The Generate button is full width now; reveal the whole button, not just its label.
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Generate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Generate'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Publish job')).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Save draft')).onPressed, isNull);
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Back')).onPressed, isNull);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Generating 10 questions…'), findsNothing);
  });

  testWidgets('skills selected in the sheet are included in the job payload', (tester) async {
    final api = JobApi();
    await openForm(tester, api);
    await details(tester);
    await tap(tester, 'Select skills');
    await enter(tester, 'Search skills', 'mobile');
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pumpAndSettle();
    await tap(tester, 'Flutter');
    await tap(tester, 'Done');
    expect(find.byType(InputChip), findsOneWidget);
    await description(tester);
    await tap(tester, 'Save draft');
    final payload = api.writes.firstWhere((c) => c.path == '/employers/org/jobs').body as Map;
    expect(payload['skills'], ['Flutter']);
  });

  testWidgets('publish retry uses the existing draft', (tester) async {
    final api = JobApi()..failPublish = true;
    await openForm(tester, api);
    await fill(tester);
    await tap(tester, 'Publish job');
    expect(find.text('Your draft was saved, but publishing failed: Plan required'), findsOneWidget);
    api.failPublish = false;
    await tap(tester, 'Publish job');
    expect(api.writes.where((c) => c.path == '/employers/org/jobs').length, 1);
    expect(api.writes.where((c) => c.path.endsWith('/status')).length, 2);
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('interview questions and settings are saved before publishing; retries do not append twice', (tester) async {
    final api = JobApi()..failSettings = true;
    await openForm(tester, api);
    await fill(tester);
    await question(tester);
    await tap(tester, 'Publish job');
    expect(api.writes.map((c) => c.path).toList(), ['/employers/org/jobs', '/employers/org/jobs/new-job/interview-questions', '/employers/org/jobs/new-job/interview-settings']);
    api.failSettings = false;
    await tap(tester, 'Publish job');
    expect(api.writes.where((c) => c.path.endsWith('/interview-questions')).length, 1);
    expect(api.writes.last.path, '/employers/org/jobs/new-job/status');
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('uncertain question save keeps draft and blocks publishing retry', (tester) async {
    final api = JobApi()..failQuestions = true;
    await openForm(tester, api);
    await fill(tester);
    await question(tester);
    await tap(tester, 'Publish job');
    expect(find.text('Your draft is saved. Check interview questions on the website before publishing.'), findsOneWidget);
    await tap(tester, 'Publish job');
    expect(api.writes.where((c) => c.path.endsWith('/interview-questions')).length, 1);
    expect(api.writes.where((c) => c.path.endsWith('/status')), isEmpty);
    await tap(tester, 'Keep as draft');
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('app-only input fields are absent throughout the three-step form', (tester) async {
    final api = JobApi();
    await openForm(tester, api);
    final extras = [
      'Show location publicly',
      'Hiring requisition',
      'Job language',
      'Additional languages',
      'Screening questions',
      'Add screening question',
      'Interview question in Khmer',
      'Interview question in Chinese',
    ];
    for (final text in extras) {
      expect(find.text(text), findsNothing);
    }
    expect(api.calls.where((c) => c.path.endsWith('/requisitions')), isEmpty);
    await details(tester);
    await tap(tester, 'Next');
    for (final text in extras) {
      expect(find.text(text), findsNothing);
    }
    expect(find.byType(DropdownButtonFormField<Lang>), findsNothing);
    await enter(tester, 'Job title', 'Developer');
    await enter(tester, 'Job description', 'Build apps.');
    await tap(tester, 'Next');
    await question(tester);
    for (final text in extras) {
      expect(find.text(text), findsNothing);
    }
    await tap(tester, 'Save draft');
    final create = api.writes.first.body as Map;
    expect(create['translations'], [
      {'language': 'en', 'title': 'Developer', 'description': 'Build apps.'},
    ]);
    expect(create['showLocation'], true);
    expect(create['screeningQuestions'], isEmpty);
    expect(create.containsKey('requisitionId'), false);
    final questionBody = api.writes.firstWhere((c) => c.path.endsWith('/interview-questions')).body as Map;
    final savedQuestion = (questionBody['questions'] as List).single as Map;
    expect(savedQuestion.keys.toSet(), {'textEn', 'category', 'source', 'aiModel', 'edited'});
    expect(savedQuestion['aiModel'], isNull);
    expect(savedQuestion['source'], 'manual');
  });

  testWidgets('AI flow requires questions to publish but can be saved as a draft', (tester) async {
    final api = JobApi();
    await openForm(tester, api);
    await details(tester);
    await tap(tester, 'AI interview');
    await description(tester);
    await tap(tester, 'Publish job');
    expect(api.writes, isEmpty);
    expect(find.text('Add at least 5 interview questions before publishing.'), findsOneWidget);
    await tap(tester, 'Save draft');
    expect((api.writes.single.body as Map)['hiringFlow'], 'ai_interview');
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('server duplicate filtering requires confirmation with the actual question count', (tester) async {
    final api = JobApi()..addedCount = 1;
    await openForm(tester, api);
    await fill(tester);
    final options = tester.widget<JobOptionsFields>(find.byType(JobOptionsFields)).options;
    options.perCandidate = 2;
    options.questions.add(InterviewQuestionDraft()..en.text = 'A');
    await tap(tester, 'Add interview question');
    final question = field('Interview question in English').last;
    await tester.ensureVisible(question);
    await tester.enterText(question, 'Ａ');
    await tap(tester, 'Publish job');
    expect(find.textContaining('The question count is now 1'), findsOneWidget);
    expect(api.writes.where((c) => c.path.endsWith('/status')), isEmpty);
    await tap(tester, 'Publish job');
    expect(api.writes.where((c) => c.path.endsWith('/interview-questions')).length, 1);
    expect(api.writes.where((c) => c.path.endsWith('/interview-settings')).single.body, {'questionsPerCandidate': 1});
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('optional lists failing do not prevent a basic job draft', (tester) async {
    final api = JobApi()..failLists = true;
    await openForm(tester, api);
    expect(find.text('Some company options could not load. You can retry or continue without them.'), findsOneWidget);
    await fill(tester);
    await tap(tester, 'Save draft');
    expect(find.text('Start'), findsOneWidget);
  });

  for (final status in <int?>[null, 201, 502]) {
    testWidgets('ambiguous creation response ($status) offers drafts without another POST', (tester) async {
      final api = JobApi()
        ..loseCreateResponse = true
        ..createErrorStatus = status;
      await openForm(tester, api);
      await fill(tester);
      await tap(tester, 'Publish job');
      await tap(tester, 'Check drafts');
      expect(api.writes.length, 1);
      expect(find.text('Start'), findsOneWidget);
    });
  }

  testWidgets('hiring managers cannot create jobs', (tester) async {
    final api = JobApi();
    await openForm(tester, api, role: 'hiring_manager');
    expect(find.text('You don’t have permission to do this.'), findsOneWidget);
    expect(api.writes, isEmpty);
  });

  testWidgets('Jobs tab offers creation only to admins and recruiters', (tester) async {
    final api = JobApi();
    for (final role in ['employer_admin', 'recruiter', 'hiring_manager', 'interview_reviewer']) {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          key: ValueKey(role),
          create: (_) => AppState(api),
          child: MaterialApp(
            home: Scaffold(body: JobsTab(company: company(role))),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Post job'), role == 'employer_admin' || role == 'recruiter' ? findsOneWidget : findsNothing);
    }
  });

  test('posting dates and AI question readiness validate together', () {
    final options = JobCreateOptions();
    addTearDown(options.dispose);
    final today = DateUtils.dateOnly(DateTime.now().toUtc().add(const Duration(hours: 7)));
    options.startsAt = today.add(const Duration(days: 2));
    expect(options.validate(today, false), 'Closing date must be on or after the posting date.');
    options.startsAt = today;
    options.flow = 'ai_interview';
    expect(options.validate(null, true), contains('5'));
    expect(options.validate(null, false), isNull);
    expect(options.toJson()['startsAt'], jobDate(today));
  });

  test('Google Maps links match supported HTTPS hosts', () {
    for (final url in [
      'https://maps.app.goo.gl/abc',
      'https://maps.google.com/a',
      'https://www.google.com/maps/place/abc',
      'https://google.com.kh/maps',
      'https://goo.gl/maps/abc',
    ]) {
      expect(isJobMapUrl(url), true, reason: url);
    }
    for (final url in ['http://maps.google.com/maps', 'https://example.com/maps', 'https://google.com.evil/maps', 'https://goo.gl/abc']) {
      expect(isJobMapUrl(url), false, reason: url);
    }
  });
}
