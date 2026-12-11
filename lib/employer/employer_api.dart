import '../api.dart';
import '../i18n.dart';

DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();
Map<String, dynamic> _map(Object? v) => Map<String, dynamic>.from(v as Map? ?? const {});
List<Map<String, dynamic>> _maps(Object? v) => [for (final x in (v as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

/// Text stored per language: the app's language, else English, else whichever there is.
String _inLanguage(Map<String, dynamic> v) => _text(v[lang.lang.name]) ?? _text(v['en']) ?? '${v.values.where((x) => _text(x) != null).firstOrNull ?? ''}';
int? _int(Object? v) => v is num ? v.round() : num.tryParse('${v ?? ''}')?.round();

/// A company the signed-in person works for, with their role in it.
///
/// The role only decides which buttons to show; the server checks every action again
/// (backend/services/permissions.ts).
class EmployerCompany {
  EmployerCompany({required this.id, required this.name, required this.slug, this.verified = false, required this.role});
  final String id, name, slug, role;
  final bool verified;

  factory EmployerCompany.fromJson(Map<String, dynamic> j) =>
      EmployerCompany(id: '${j['id']}', name: '${j['name']}', slug: '${j['slug'] ?? ''}', verified: j['verified'] == true, role: '${j['role']}');

  bool get _admin => role == 'employer_admin';
  bool get _recruiter => role == 'recruiter';
  bool get _manager => role == 'hiring_manager';

  bool get canManageJobs => _admin || _recruiter;
  bool get canSchedule => _admin || _recruiter;
  bool get canApprove => _admin || _manager;

  /// Mark an applicant OK or No for HR.
  bool get canReview => _admin || _manager;

  /// For [CompanyLogo]; the server answers 404 without a logo and the first letter shows instead.
  Company get brand => Company(name: name, slug: slug, verified: verified, logoUrl: '$apiBase/api/v1/public/company-logos/$id');

  String get roleLabel => switch (role) {
    'employer_admin' => t('Company admin'),
    'hiring_manager' => t('Hiring manager'),
    'recruiter' => t('Recruiter'),
    'interview_reviewer' => t('Interview reviewer'),
    _ => role,
  };
}

class HiringSummary {
  HiringSummary(this.j);
  final Map<String, dynamic> j;
  int get openJobs => _int(j['openJobs']) ?? 0;
  int get applications => _int(j['applications']) ?? 0;
  int get shortlisted => _int(j['shortlisted']) ?? 0;
  int get hired => _int(j['hired']) ?? 0;
}

/// One step of the company's hiring pipeline.
class Stage {
  Stage({required this.id, required this.key, required this.names, required this.status, required this.position});
  final String id, key, status;
  final Map<String, dynamic> names;
  final int position;

  String get name => _inLanguage(names);

  /// Closes the application without a hire.
  bool get closes => status == 'not_selected' || status == 'withdrawn';

  factory Stage.fromJson(Map<String, dynamic> j) =>
      Stage(id: '${j['id']}', key: '${j['key']}', names: _map(j['names']), status: '${j['candidateStatus']}', position: _int(j['position']) ?? 0);
}

/// The hiring manager's OK or No on an applicant.
class ManagerReview {
  ManagerReview(this.j);
  final Map<String, dynamic> j;
  bool get required => j['required'] == true;
  bool get pending => j['pending'] == true;
  String? get decision => j['decision'] as String?;
  String? get note => _text(j['note']);
  String? get by => _text(j['reviewedBy']);
}

/// An applicant in a list.
class Applicant {
  Applicant(this.j);
  final Map<String, dynamic> j;
  late final _candidate = _map(j['candidate']);
  late final review = ManagerReview(_map(j['managerReview']));

  String get id => '${j['id']}';
  String get jobId => '${j['jobId']}';
  String get jobTitle => '${j['jobTitle'] ?? ''}';
  String get stageId => '${j['stageId']}';
  String get stageName => '${j['stageName'] ?? ''}';
  String get name => '${_candidate['fullName'] ?? ''}';
  String? get headline => _text(_candidate['headline']);
  String? get location => _text(_candidate['location']);
  bool get hasPhoto => j['hasPhoto'] == true;
  bool get viewed => j['viewed'] == true;
  bool get doNotHire => j['doNotHire'] == true;

  /// AI match with the job, 0–100; null when it was not checked.
  int? get aiMatch => _int(j['aiMatch']);
  DateTime? get appliedAt => _date(j['appliedAt']);
}

class StaffNote {
  StaffNote(this.j);
  final Map<String, dynamic> j;
  String get id => '${j['id']}';
  String get body => '${j['body']}';
  String get author => '${j['author'] ?? ''}';
  DateTime? get createdAt => _date(j['createdAt']);
  bool get canEdit => j['canEdit'] == true;
}

class InterviewFeedback {
  InterviewFeedback(this.j);
  final Map<String, dynamic> j;
  String get reviewerId => '${j['reviewerId']}';
  int get rating => _int(j['rating']) ?? 0;
  String get recommendation => '${j['recommendation']}';
  String? get comments => _text(j['comments']);
}

/// An interview with people ([kind] 'human') or the AI interviewer ('ai').
/// From the interview list, or inside an application (then names and feedback come from there).
class Interview {
  Interview(this.j, {this._application, this._candidate, this._job});
  final Map<String, dynamic> j;
  final String? _application, _candidate, _job;

  String get id => '${j['id']}';
  bool get ai => j['kind'] == 'ai';
  String get applicationId => _application ?? '${j['applicationId']}';
  String get candidate => _candidate ?? '${j['candidateName'] ?? ''}';
  String get job => _job ?? '${j['jobTitle'] ?? ''}';
  DateTime? get at => _date(j['scheduledAt']);
  int get minutes => _int(j['durationMinutes']) ?? 60;
  String? get location => _text(j['location']);
  String? get meetingUrl => _text(j['meetingUrl']);
  String get status => '${j['status']}';
  List<InterviewFeedback> get feedback => [for (final f in _maps(j['feedback'])) InterviewFeedback(f)];
}

class Offer {
  Offer(this.j);
  final Map<String, dynamic> j;
  String get id => '${j['id']}';
  String get position => '${j['positionTitle'] ?? ''}';
  String get status => '${j['status']}';
  String get salary => money(j['salary'], j['currency']);
  String? get startDate => _text(j['startDate']);
  String? get letter => _text(j['letterBody']);
}

/// Everything about one application, as on the website's candidate page.
class ApplicationDetail {
  ApplicationDetail(this.j);
  final Map<String, dynamic> j;
  late final candidate = _map(j['candidate']);
  late final _can = _map(j['permissions']);
  late final review = ManagerReview(_map(j['managerReview']));
  late final notes = [for (final n in _maps(j['notes'])) StaffNote(n)];
  late final offers = [for (final o in _maps(j['offers'])) Offer(o)];
  late final interviews = [for (final i in _maps(j['interviews'])) Interview(i, application: id, candidate: name, job: jobTitle)];

  String get id => '${j['id']}';
  String get jobTitle => '${j['jobTitle'] ?? ''}';
  String get stageId => '${j['stageId']}';
  String get name => '${candidate['fullName'] ?? ''}';
  String? get email => _text(candidate['email']);
  String? get phone => _text(candidate['phone']);
  String? get photoUrl => candidate['photoUrl'] as String?;
  String? get headline => _text(candidate['headline']);
  String? get summary => _text(candidate['summary']);
  String? get location => _text(candidate['location']);
  DateTime? get appliedAt => _date(j['appliedAt']);
  bool get doNotHire => j['doNotHire'] == true;
  String? get expectedSalary => candidate['expectedSalary'] == null ? null : money(candidate['expectedSalary'], candidate['salaryCurrency']);
  int? get noticeDays => _int(candidate['noticePeriodDays']);
  List<Map<String, dynamic>> get experiences => _maps(candidate['experiences']);
  List<Map<String, dynamic>> get educations => _maps(candidate['educations']);
  List<String> get skills => [for (final s in _maps(candidate['skills'])) '${s['skill']}'];
  List<Map<String, dynamic>> get languages => _maps(candidate['languages']);

  Map<String, dynamic>? get cv => j['cv'] is Map ? _map(j['cv']) : null;
  Map<String, dynamic>? get aiMatch => j['aiMatch'] is Map ? _map(j['aiMatch']) : null;

  bool get canManage => _can['manage'] == true;
  bool get canNote => _can['notes'] == true;
  bool get canSchedule => _can['schedule'] == true;
  bool get canFeedback => _can['feedback'] == true;

  /// Screening questions with the applicant's answers.
  List<({String question, String answer})> get answers {
    final given = {for (final a in _maps(j['answers'])) a['id']: a['value']};
    return [
      for (final q in _maps(j['screeningQuestions']))
        if ('${given[q['id']] ?? ''}'.trim().isNotEmpty) (question: _inLanguage(_map(q['label'])), answer: _answer(given[q['id']])),
    ];
  }

  static String _answer(Object? v) => switch (v) {
    true || 'yes' => t('Yes'),
    false || 'no' => t('No'),
    _ => '$v',
  };
}

/// A job post, as the company sees it.
class EmployerJob {
  EmployerJob(this.j);
  final Map<String, dynamic> j;
  late final _counts = _map(j['stageCounts']);

  String get id => '${j['id']}';
  String get title => '${j['title'] ?? ''}';
  String get status => '${j['status']}';

  /// Open, but past its closing day: takes no more applications.
  bool get expired => j['expired'] == true;
  String? get location => _text(j['location']);
  String? get employmentType => _text(j['employmentType']);
  int get views => _int(j['viewCount']) ?? 0;
  int get applicants => _int(j['applicationCount']) ?? 0;
  int count(String candidateStatus) => _int(_counts[candidateStatus]) ?? 0;
  DateTime? get closesAt => DateTime.tryParse('${j['closesAt'] ?? ''}');
}

class StaffMember {
  StaffMember(this.j);
  final Map<String, dynamic> j;
  String get id => '${j['id']}';
  String get name => _text(j['fullName']) ?? '${j['email']}';
  String get roleLabel => switch (j['role']) {
    'employer_admin' => t('Employer admin'),
    'recruiter' => t('Recruiter'),
    'hiring_manager' => t('Hiring manager'),
    _ => '${j['role'] ?? ''}',
  };
  bool get active => j['status'] == 'active' && j['invitePending'] != true;
}

/// Job requests and offers waiting for this person.
class Approvals {
  Approvals(this.requests, this.offers);
  final List<Map<String, dynamic>> requests, offers;
  int get count => requests.length + offers.length;
}

/// An AI interview in the results list.
class AiResult {
  AiResult(this.j);
  final Map<String, dynamic> j;
  String get id => '${j['id']}';
  String get candidate => '${j['candidateName'] ?? ''}';
  String get job => '${j['jobTitle'] ?? ''}';
  String get status => '${j['status']}';
  String? get decision => j['decision'] as String?;
  DateTime? get completedAt => _date(j['completedAt']);
  DateTime? get dueAt => _date(j['dueAt']);
  int? get percent => percentOf(j['score'], j['maxScore']);
}

int? percentOf(Object? score, Object? max) {
  final s = num.tryParse('${score ?? ''}'), m = num.tryParse('${max ?? ''}');
  return s == null || m == null || m == 0 ? null : (s * 100 / m).round();
}

class AiReport {
  AiReport(this.j);
  final Map<String, dynamic> j;
  late final scores = _maps(j['scores']);
  late final turns = _maps(j['turns']);

  String get id => '${j['id']}';
  String get applicationId => '${j['applicationId']}';
  String get candidate => '${j['candidateName'] ?? ''}';
  String get job => '${j['jobTitle'] ?? ''}';
  String get status => '${j['status']}';
  DateTime? get completedAt => _date(j['completedAt']);
  String? get decision => j['decision'] as String?;
  String? get decisionNote => _text(j['decisionNote']);
  int get leftWindow => _int(j['tabSwitches']) ?? 0;

  /// The AI's short summary.
  String? get summary => _text(j['aiSuggestion']);

  /// Over scored items only, so a partly scored interview does not look weak (as on the website).
  int? get percent {
    num score = 0, max = 0;
    for (final s in scores) {
      final v = num.tryParse('${s['humanScore'] ?? s['aiScore'] ?? ''}');
      if (v == null) continue;
      score += v;
      max += num.tryParse('${s['maxScore']}') ?? 0;
    }
    return percentOf(max == 0 ? null : score, max);
  }
}

/// 'US$1,200' from 1200 or '1200.00'.
String money(Object? amount, Object? currency) {
  final n = num.tryParse('${amount ?? ''}');
  if (n == null) return '';
  final s = n.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return switch ('${currency ?? 'USD'}') {
    'USD' => 'US\$$s',
    'KHR' => '$s ៛',
    final c => '$c $s',
  };
}

extension EmployerApi on Api {
  Future<List<EmployerCompany>> myCompanies() async => [for (final c in _maps((await send('GET', '/employers'))['data'])) EmployerCompany.fromJson(c)];

  Future<HiringSummary> hiringSummary(String org) async => HiringSummary(_map((await send('GET', '/employers/$org/summary'))['data']));

  Future<List<Stage>> stages(String org) async => [for (final s in _maps((await send('GET', '/employers/$org/stages'))['data'])) Stage.fromJson(s)];

  /// Applicants, newest first. A server without paging sends them all at once ([hasMore] false).
  Future<({List<Applicant> items, bool hasMore, int? total})> applicants(
    String org, {
    String? q,
    String? stageKey,
    String? jobId,
    bool onlyNew = false,
    String sort = 'newest',
    int limit = 30,
    int offset = 0,
  }) async {
    final j = await send(
      'GET',
      '/employers/$org/applications',
      query: {
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        'stage': ?stageKey,
        'jobId': ?jobId,
        if (onlyNew) 'viewed': 'unviewed',
        'sort': sort,
        'limit': '$limit',
        'offset': '$offset',
      },
    );
    final page = _map(j['pagination']);
    return (items: [for (final a in _maps(j['data'])) Applicant(a)], hasMore: page['hasMore'] == true, total: _int(page['total']));
  }

  Future<ApplicationDetail> application(String org, String id) async =>
      ApplicationDetail(_map((await send('GET', '/employers/$org/applications/$id'))['data']));

  Future<void> moveApplicant(String org, String id, String stageId) =>
      send('POST', '/employers/$org/applications/$id/stage', body: {'stageId': stageId});

  Future<void> reviewApplicant(String org, String id, {required bool ok, String? note}) =>
      send('POST', '/employers/$org/applications/$id/manager-review', body: {'decision': ok ? 'approved' : 'rejected', 'note': note});

  Future<void> addNote(String org, String id, String body) => send('POST', '/employers/$org/applications/$id/notes', body: {'body': body});

  Future<void> deleteNote(String org, String id, String noteId) => send('DELETE', '/employers/$org/applications/$id/notes/$noteId');

  Future<List<Interview>> interviews(String org, {required DateTime from, required DateTime to}) async => [
    for (final i in _maps(
      (await send(
        'GET',
        '/employers/$org/interviews',
        query: {'from': from.toUtc().toIso8601String(), 'to': to.toUtc().toIso8601String()},
      ))['data'],
    ))
      Interview(i),
  ];

  Future<void> scheduleInterview(
    String org,
    String applicationId, {
    required DateTime at,
    required int minutes,
    String? location,
    String? meetingUrl,
    List<String> panel = const [],
    bool invite = true,
  }) => send(
    'POST',
    '/employers/$org/applications/$applicationId/interviews',
    body: {
      'scheduledAt': at.toUtc().toIso8601String(),
      'durationMinutes': minutes,
      'location': location,
      'meetingUrl': meetingUrl,
      'panel': panel,
      'sendInvite': invite,
    },
  );

  /// [status]: 'completed' or 'cancelled'.
  Future<void> setInterviewStatus(String org, String id, String status) =>
      send('POST', '/employers/$org/interviews/$id/status', body: {'status': status});

  Future<void> giveFeedback(String org, String id, {required int rating, required String recommendation, String? comments}) =>
      send('PUT', '/employers/$org/interviews/$id/feedback', body: {'rating': rating, 'recommendation': recommendation, 'comments': comments});

  Future<({List<AiResult> items, bool hasMore})> aiInterviews(String org, {int offset = 0, int limit = 25}) async {
    final j = await send('GET', '/employers/$org/ai-interviews', query: {'limit': '$limit', 'offset': '$offset'});
    return (items: [for (final a in _maps(j['data'])) AiResult(a)], hasMore: _map(j['pagination'])['hasMore'] == true);
  }

  Future<AiReport> aiReport(String org, String id) async => AiReport(_map((await send('GET', '/employers/$org/ai-interviews/$id'))['data']));

  /// [decision]: 'advance', 'hold' or 'not_moving_forward'.
  Future<void> decideAiInterview(String org, String id, String decision, String? note) =>
      send('POST', '/employers/$org/ai-interviews/$id/decision', body: {'decision': decision, 'note': note});

  Future<List<EmployerJob>> employerJobs(String org) async => [for (final x in _maps((await send('GET', '/employers/$org/jobs'))['data'])) EmployerJob(x)];

  /// New jobs are drafts; publishing uses the existing status endpoint.
  Future<String> createJob(String org, Map<String, dynamic> input) async {
    final response = await send('POST', '/employers/$org/jobs', body: input);
    final data = response is Map ? response['data'] : null;
    final id = data is Map ? data['id'] : null;
    if (id is! String || id.isEmpty) {
      throw ApiException(t('Something went wrong. Please try again.'), status: 201);
    }
    return id;
  }

  Future<void> setJobOpen(String org, String id, bool open) => send('POST', '/employers/$org/jobs/$id/status', body: {'status': open ? 'open' : 'closed'});

  Future<String> draftJobDescription(
    String org, {
    required String title,
    required String notes,
    required String language,
    required String location,
    required String employmentType,
  }) async {
    final response = await send(
      'POST',
      '/employers/$org/jobs/ai-description',
      body: {'title': title, 'notes': notes, 'language': language, 'location': location, 'employmentType': employmentType},
    );
    final description = response is Map && response['data'] is Map ? response['data']['description'] : null;
    if (description is! String || description.trim().isEmpty || description.length > 50000) throw ApiException(t('Something went wrong. Please try again.'));
    return description;
  }

  Future<List<Map<String, dynamic>>> jobDepartments(String org) async => _maps((await send('GET', '/employers/$org/departments'))['data']);

  Future<List<String>> recommendJobSkills(String org, Map<String, dynamic> input) async {
    final response = await send('POST', '/employers/$org/jobs/ai-skills', body: input, timeout: const Duration(seconds: 60));
    final data = response is Map ? response['data'] : null;
    final skills = data is Map ? data['skills'] : null;
    if (skills is! List || skills.any((s) => s is! String)) throw ApiException(t('Something went wrong. Please try again.'));
    final seen = <String>{};
    return skills.cast<String>().map((s) => s.trim()).where((s) => s.isNotEmpty && s.length <= 40 && seen.add(s.toLowerCase())).take(8).toList();
  }

  Future<int> addJobInterviewQuestions(String org, String id, List<Map<String, dynamic>> questions) async {
    final response = await send('POST', '/employers/$org/jobs/$id/interview-questions', body: {'questions': questions});
    final added = response is Map && response['data'] is Map ? response['data']['added'] : null;
    if (added is! List) throw ApiException(t('Something went wrong. Please try again.'), status: 201);
    return added.length;
  }

  Future<void> setJobInterviewCount(String org, String id, int count) => send('PUT', '/employers/$org/jobs/$id/interview-settings', body: {'questionsPerCandidate': count});

  Future<({List<Map<String, dynamic>> questions, String model})> generateJobInterviewQuestions(String org, Map<String, dynamic> input) async {
    final response = await send('POST', '/employers/$org/jobs/ai-interview-questions', body: input, timeout: const Duration(seconds: 120));
    final data = _map(response is Map ? response['data'] : null);
    final model = data['aiModel'];
    if (data['questions'] is! List || model is! String || !RegExp(r'^[A-Za-z0-9._:/-]{1,100}$').hasMatch(model)) {
      throw ApiException(t('Something went wrong. Please try again.'));
    }
    final questions = _maps(data['questions']);
    if (questions.any((q) => q['textEn'] is! String || (q['textEn'] as String).trim().isEmpty || (q['textEn'] as String).length > 1000 ||
      (q['category'] != null && !['motivation', 'technical', 'teamwork', 'situational', 'experience', 'other'].contains(q['category'])))) {
      throw ApiException(t('Something went wrong. Please try again.'));
    }
    return (questions: questions, model: model);
  }

  Future<List<StaffMember>> members(String org) async => [for (final m in _maps((await send('GET', '/employers/$org/members'))['data'])) StaffMember(m)];

  Future<Approvals> approvals(String org) async {
    final d = _map((await send('GET', '/employers/$org/approvals'))['data']);
    return Approvals(_maps(d['requisitions']), _maps(d['offers']));
  }

  Future<List<Map<String, dynamic>>> requisitions(String org) async => _maps((await send('GET', '/employers/$org/requisitions'))['data']);

  /// [kind]: 'requisitions' or 'offers'. An approved offer is emailed to the candidate at once.
  Future<void> decide(String org, String kind, String id, {required bool approve, String? note}) =>
      send('POST', '/employers/$org/$kind/$id/decision', body: {'decision': approve ? 'approved' : 'rejected', 'note': note});
}
