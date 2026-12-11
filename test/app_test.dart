import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ops_recruitment/api.dart';
import 'package:ops_recruitment/i18n_table.dart';
import 'package:ops_recruitment/location_filter.dart';
import 'package:ops_recruitment/screens/cv_autofill.dart';

void main() {
  test('every t() text in lib/ has a translation row', () {
    final re = RegExp(r"\bt\('((?:[^'\\]|\\.)*)'");
    final missing = <String>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final m in re.allMatches(f.readAsStringSync())) {
        if (!kTr.containsKey(m.group(1))) missing.add('${f.path}: ${m.group(1)}');
      }
    }
    for (final tab in ['Explore', 'Companies', 'Saved', 'Profile', 'Home', 'Candidates', 'Interviews', 'Jobs', 'Account']) {
      if (!kTr.containsKey(tab)) missing.add('tab: $tab');
    }
    expect(missing, isEmpty);
  });

  test('parses a public job as the server sends it', () {
    final j = Job.fromJson({
      'id': 'e61cbaca',
      'title': 'Software Engineer',
      'location': 'Phnom Penh',
      'jobFunction': 'Software Engineer',
      'employmentType': 'full_time',
      'labels': ['onsite', 'urgent'],
      'skills': ['React', 'Node'],
      'salary': {'min': '500.00', 'max': '700.00', 'currency': 'USD'},
      'closesAt': '2026-12-31T17:00:00.000Z',
      'company': {'name': 'XGroup', 'slug': 'xgroup', 'verified': true, 'logoUrl': '/api/v1/public/company-logos/1?v=2'},
    });
    expect(j.urgent, isTrue);
    expect(j.salary!.label, r'US$500–US$700');
    expect(j.company.logoUrl, '$apiBase/api/v1/public/company-logos/1?v=2');
    expect(Job.fromJson({'id': 'x', 'title': 'Dev', 'salary': null, 'company': {}}).salary, isNull);
  });

  test('reads the account name from /auth/me', () {
    final me = Me.fromJson({'id': 1, 'email': 'sok.dara@example.com', 'full_name': 'Sok Dara'});
    expect(me.displayName, 'Sok Dara');
    expect(me.initials, 'SD');
    expect(Me.fromJson({'id': 2, 'email': 'dara@example.com'}).initials, 'D');
  });

  test('fill from CV keeps what the person wrote and adds no duplicates', () {
    expect(mergeCvList('skills', ['Flutter', 'SQL'], ['flutter ', 'Dart']), ['Flutter', 'SQL', 'Dart']);
    final mine = {'title': 'Developer', 'company': 'OPS', 'description': 'mine'};
    final merged = mergeCvList('experiences', [mine], [
      {'title': 'developer', 'company': 'ops ', 'description': 'from CV'},
      {'title': 'Intern', 'company': 'ABC'},
    ]);
    expect(merged.length, 2);
    // Entries from GET /candidate/profile carry an id; the save must not send it.
    final withId = mergeCvList('educations', [{'id': 'x1', 'school': 'BUI', 'degree': 'BSc', 'startDate': '2025-10-01', 'endDate': null}], []);
    expect((withId.single as Map).containsKey('id'), isFalse);
    expect((merged.first as Map)['description'], 'mine');
    expect(mergeCvList('languages', [{'language': 'km', 'proficiency': 'native'}], [{'language': 'km', 'proficiency': 'basic'}]).length, 1);
  });

  test('area picker groups districts under provinces, without links', () {
    expect(
      jobAreas([
        'Phum 2, Tonle Basak, Chamkar Mon, Phnom Penh',
        'phnom penh',
        'Phum 2, Chrouy Changvar, Chraoy Chongvar, Phnom Penh',
        'https://www.google.com/maps/place/x',
        'Ou Thum, Banteay Neang, Mongkol Borei, Banteay Meanchey',
      ]),
      {
        'Banteay Meanchey': ['Mongkol Borei'],
        'Phnom Penh': ['Chamkar Mon', 'Chraoy Chongvar'],
      },
    );
  });
}
