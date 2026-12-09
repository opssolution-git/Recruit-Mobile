import 'dart:convert';
import 'dart:typed_data';

import 'api.dart';

/// The job seeker profile (GET /candidate/profile), as on the website's "My profile".
class CandidateProfile {
  CandidateProfile(this.j);
  final Map<String, dynamic> j;

  String get fullName => '${j['fullName'] ?? ''}';
  String? get headline => _s('headline');
  String? get phone => _s('phone');
  String? get email => _s('email');
  String? get location => _s('location');
  String? get country => _s('country');
  String? get summary => _s('summary');
  String? get timezone => _s('timezone');
  String get preferredLanguage => _s('preferredLanguage') ?? 'en';
  num? get expectedSalary => num.tryParse('${j['expectedSalary'] ?? ''}');
  String get salaryCurrency => _s('salaryCurrency') ?? 'USD';
  String get salaryPeriod => _s('salaryPeriod') ?? 'month';
  DateTime? get createdAt => DateTime.tryParse('${j['createdAt']}')?.toLocal();
  bool get openToEmployers => j['openToEmployers'] == true;

  /// The server can read CVs with AI ("Fill profile from CV").
  bool get cvReadingAvailable => j['cvReadingAvailable'] == true;

  List<ProfileLink> get links => [for (final l in (j['links'] as List? ?? [])) ProfileLink('${l['kind']}', '${l['url']}')];
  List<String> get skills => [for (final s in (j['skills'] as List? ?? [])) '$s'];
  List<Experience> get experiences => [for (final e in (j['experiences'] as List? ?? [])) Experience.fromJson(Map<String, dynamic>.from(e))];
  List<Education> get educations => [for (final e in (j['educations'] as List? ?? [])) Education.fromJson(Map<String, dynamic>.from(e))];
  List<SpokenLanguage> get languages => [for (final l in (j['languages'] as List? ?? [])) SpokenLanguage('${l['language']}', '${l['proficiency']}')];
  List<CvFile> get files => [for (final f in (j['files'] as List? ?? [])) CvFile.fromJson(Map<String, dynamic>.from(f))];

  /// Steps of the setup guide that still have nothing in them.
  int get missing => [summary == null, skills.isEmpty, experiences.isEmpty, educations.isEmpty, languages.isEmpty, files.isEmpty].where((x) => x).length;

  String? _s(String k) {
    final v = j[k];
    return v is String && v.trim().isNotEmpty ? v : null;
  }
}

class ProfileLink {
  ProfileLink(this.kind, this.url);
  final String kind, url;
  Map<String, dynamic> toJson() => {'kind': kind, 'url': url};
}

class Experience {
  Experience({required this.title, required this.company, this.location, required this.startDate, this.endDate, this.description});
  final String title, company, startDate;
  final String? location, endDate, description;
  factory Experience.fromJson(Map<String, dynamic> j) => Experience(
    title: '${j['title']}',
    company: '${j['company']}',
    location: j['location'] as String?,
    startDate: '${j['startDate']}',
    endDate: j['endDate'] as String?,
    description: j['description'] as String?,
  );
  Map<String, dynamic> toJson() => {
    'title': title,
    'company': company,
    'location': ?location,
    'startDate': startDate,
    'endDate': endDate,
    'description': ?description,
  };
}

class Education {
  Education({required this.school, required this.degree, this.fieldOfStudy, required this.startDate, this.endDate});
  final String school, degree, startDate;
  final String? fieldOfStudy, endDate;
  factory Education.fromJson(Map<String, dynamic> j) => Education(
    school: '${j['school']}',
    degree: '${j['degree']}',
    fieldOfStudy: j['fieldOfStudy'] as String?,
    startDate: '${j['startDate']}',
    endDate: j['endDate'] as String?,
  );
  Map<String, dynamic> toJson() => {'school': school, 'degree': degree, 'fieldOfStudy': ?fieldOfStudy, 'startDate': startDate, 'endDate': endDate};
}

class SpokenLanguage {
  SpokenLanguage(this.language, this.proficiency);
  final String language, proficiency;
  Map<String, dynamic> toJson() => {'language': language, 'proficiency': proficiency};
}

class CvFile {
  CvFile({required this.id, required this.fileName, required this.mimeType, required this.size, this.createdAt});
  final String id, fileName, mimeType;
  final int size;
  final DateTime? createdAt;
  factory CvFile.fromJson(Map<String, dynamic> j) => CvFile(
    id: '${j['id']}',
    fileName: '${j['fileName']}',
    mimeType: '${j['mimeType']}',
    size: int.tryParse('${j['size']}') ?? 0,
    createdAt: DateTime.tryParse('${j['createdAt']}')?.toLocal(),
  );
}

/// One job application (GET /candidate/applications).
class Application {
  Application(this.j);
  final Map<String, dynamic> j;
  String get id => '${j['id']}';
  String get jobId => '${j['jobId']}';
  String get jobTitle => '${j['jobTitle'] ?? ''}';
  String get companyName => '${j['companyName'] ?? ''}';
  String? get companyLogo => absUrl(j['companyLogo']);
  String? get location => j['location'] as String?;
  bool get jobOpen => j['jobOpen'] == true;

  /// received, in_review, interview, offer, hired, not_selected, withdrawn
  String get status => '${j['status']}';
  DateTime? get appliedAt => DateTime.tryParse('${j['appliedAt']}')?.toLocal();
  List<Map<String, dynamic>> get interviews => [for (final i in (j['interviews'] as List? ?? [])) Map<String, dynamic>.from(i)];
  List<Offer> get offers => [for (final o in (j['offers'] as List? ?? [])) Offer(Map<String, dynamic>.from(o))];
}

class Offer {
  Offer(this.j);
  final Map<String, dynamic> j;
  String get id => '${j['id']}';
  String get positionTitle => '${j['positionTitle'] ?? ''}';
  num? get salary => num.tryParse('${j['salary'] ?? ''}');
  String get currency => '${j['currency'] ?? 'USD'}';
  String? get startDate => j['startDate'] as String?;
  String get letterBody => '${j['letterBody'] ?? ''}';

  /// draft, pending_approval, approved, sent, accepted, declined, withdrawn...
  String get status => '${j['status']}';
}

/// An AI interview an employer sent (GET /candidate/interviews).
class AiInterview {
  AiInterview(this.j);
  final Map<String, dynamic> j;
  String get id => '${j['id']}';
  String get jobTitle => '${j['jobTitle'] ?? ''}';
  String get companyName => '${j['companyName'] ?? ''}';

  /// invited, in_progress, completed, expired, cancelled
  String get status => '${j['status']}';
  bool get open => status == 'invited' || status == 'in_progress';
  DateTime? get dueAt => DateTime.tryParse('${j['dueAt']}')?.toLocal();
  String get url => '$apiBase/me/interviews/$id';
}

extension CandidateApi on Api {
  /// Empty when the person has no profile yet (the server answers 404).
  Future<List<AiInterview>> aiInterviews() async {
    try {
      final j = await send('GET', '/candidate/interviews');
      return [for (final i in (j['data'] as List? ?? [])) AiInterview(Map<String, dynamic>.from(i))];
    } on ApiException catch (e) {
      if (e.status == 404) return [];
      rethrow;
    }
  }

  /// Let employers with talent search find this profile, or stop it.
  Future<bool> setOpenToEmployers(bool open) async {
    final j = await send('PUT', '/candidate/profile/visibility', body: {'openToEmployers': open});
    return j['data']['openToEmployers'] == true;
  }

  /// The profile, or null when the person has not set one up yet.
  Future<CandidateProfile?> candidateProfile() async {
    final j = await send('GET', '/candidate/profile');
    final d = j['data'];
    return d is Map ? CandidateProfile(Map<String, dynamic>.from(d)) : null;
  }

  Future<void> createCandidateProfile({
    required String fullName,
    required String consentVersion,
    String? headline,
    String? phone,
    String? location,
    String preferredLanguage = 'en',
  }) => send(
    'POST',
    '/candidate/profile',
    body: {
      'fullName': fullName,
      'phone': ?phone,
      'preferredLanguage': preferredLanguage,
      'location': ?location,
      'headline': ?headline,
      'acceptPrivacy': true,
      'consentVersion': consentVersion,
    },
  );

  /// Change some profile fields (null clears a field; leave a key out to keep it).
  Future<void> updateCandidateProfile(Map<String, dynamic> fields) => send('PATCH', '/candidate/profile', body: fields);

  /// Replace a whole section: experiences, educations, languages or skills.
  Future<void> putSection(String section, List<Object> items) => send('PUT', '/candidate/profile/$section', body: {'items': items});

  Future<void> uploadCv(String fileName, String mimeType, Uint8List bytes) =>
      send('POST', '/candidate/files', body: {'fileName': fileName, 'mimeType': mimeType, 'contentBase64': base64Encode(bytes)});

  /// Read a stored CV with AI: suggested profile fields and section lists. Nothing is saved.
  Future<Map<String, dynamic>> readCv(String id) async {
    final j = await send('POST', '/candidate/files/$id/read');
    return Map<String, dynamic>.from(j['data'] as Map);
  }

  Future<void> deleteCv(String id) => send('DELETE', '/candidate/files/$id');

  /// The CV file itself, to preview it.
  Future<Uint8List> cvBytes(String id) => getBytes('/candidate/files/$id');

  /// Apply for a job. Returns the new application id, and the AI interview id when the job has one.
  Future<({String id, String? interviewId})> apply(String jobId, {String? cvFileId, required List<Map<String, Object>> answers}) async {
    final j = await send('POST', '/candidate/jobs/$jobId/apply', body: {'cvFileId': cvFileId, 'answers': answers, 'source': 'mobile_app'});
    final d = Map<String, dynamic>.from(j['data'] as Map);
    return (id: '${d['id']}', interviewId: d['interviewId'] as String?);
  }

  Future<List<Application>> applications() async {
    final j = await send('GET', '/candidate/applications');
    return [for (final a in (j['data'] as List? ?? [])) Application(Map<String, dynamic>.from(a))];
  }

  Future<void> withdraw(String applicationId) => send('POST', '/candidate/applications/$applicationId/withdraw');

  /// accepted or declined
  Future<void> respondToOffer(String offerId, String answer) => send('POST', '/candidate/offers/$offerId/respond', body: {'response': answer});
}
