import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'kyc.dart';

/// Recruitment server. Override with --dart-define=RECRUIT_API=http://10.0.2.2:3000
const apiBase = String.fromEnvironment('RECRUIT_API', defaultValue: 'https://recruitment.opssolution.tech');

class ApiException implements Exception {
  ApiException(this.message, {this.code, this.status});
  final String message;
  final String? code;
  final int? status;
  @override
  String toString() => message;
}

// ---------------------------------------------------------------- models

class Company {
  Company({
    required this.name,
    required this.slug,
    this.logoUrl,
    this.industry,
    this.verified = false,
    this.openJobs = 0,
    this.description,
    this.website,
    this.coverUrl,
  });
  final String name, slug;
  final String? logoUrl, industry;

  /// From the company page only (GET /public/companies/:slug).
  final String? description, website, coverUrl;
  final bool verified;
  final int openJobs;

  factory Company.fromJson(Map<String, dynamic> j) => Company(
    name: j['name'] ?? '',
    slug: j['slug'] ?? '',
    logoUrl: absUrl(j['logoUrl']),
    industry: j['industry'],
    verified: j['verified'] == true,
    openJobs: (j['openJobs'] as num?)?.toInt() ?? 0,
    description: j['description'] is String && (j['description'] as String).trim().isNotEmpty ? j['description'] : null,
    website: j['website'] is String && (j['website'] as String).trim().isNotEmpty ? j['website'] : null,
    coverUrl: absUrl(j['coverUrl']),
  );
}

/// A company's news post with photos (company activity).
class ActivityPost {
  ActivityPost({required this.id, required this.body, this.createdAt, this.photos = const [], this.company});
  final String id, body;
  final DateTime? createdAt;
  final List<String> photos;

  /// Set in the all-companies feed.
  final Company? company;

  factory ActivityPost.fromJson(Map<String, dynamic> j) => ActivityPost(
    id: '${j['id']}',
    body: '${j['body'] ?? ''}',
    createdAt: DateTime.tryParse('${j['createdAt']}')?.toLocal(),
    photos: [for (final p in (j['photos'] as List? ?? const [])) ?absUrl(p is Map ? p['url'] : null)],
    company: j['company'] is Map ? Company.fromJson(Map<String, dynamic>.from(j['company'])) : null,
  );
}

class Salary {
  Salary(this.min, this.max, this.currency);
  final double? min, max;
  final String currency;
  String get label {
    String f(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
    final c = currency == 'USD' ? 'US\$' : '$currency ';
    if (min != null && max != null) return '$c${f(min!)}–$c${f(max!)}';
    if (min != null) return t('From {v}', {'v': '$c${f(min!)}'});
    if (max != null) return t('Up to {v}', {'v': '$c${f(max!)}'});
    return t('Negotiable');
  }
}

/// A job category (job function) and how many open jobs it has.
class JobCategory {
  JobCategory(this.name, this.jobs);
  final String name;
  final int jobs;
}

class Job {
  Job({
    required this.id,
    required this.title,
    required this.company,
    this.category,
    this.location,
    this.jobFunction,
    this.employmentType,
    this.labels = const [],
    this.skills = const [],
    this.salary,
    this.publishedAt,
    this.closesAt,
    this.description,
    this.openTo = const [],
    this.aiInterview = false,
    this.questions = const [],
  });
  final String id, title;
  final Company company;
  final String? category, location, jobFunction, employmentType, description;
  final List<String> labels, skills;

  /// 'repatriate' and/or 'expatriate'.
  final List<String> openTo;

  /// Applying starts an AI interview (held on a computer).
  final bool aiInterview;

  /// The employer's screening questions (only on the full job, not on cards).
  final List<ScreeningQuestion> questions;
  final Salary? salary;
  final DateTime? publishedAt, closesAt;

  bool get urgent => labels.contains('urgent');

  factory Job.fromJson(Map<String, dynamic> j) {
    final s = j['salary'];
    double? n(Object? v) => v == null ? null : double.tryParse('$v');
    return Job(
      id: j['id'],
      title: j['title'] ?? '',
      company: Company.fromJson(Map<String, dynamic>.from(j['company'] ?? const {})),
      category: j['category'],
      location: j['location'],
      jobFunction: j['jobFunction'],
      employmentType: j['employmentType'],
      labels: [for (final l in (j['labels'] as List? ?? const [])) '$l'],
      skills: [for (final l in (j['skills'] as List? ?? const [])) '$l'],
      salary: s is Map ? Salary(n(s['min']), n(s['max']), '${s['currency'] ?? 'USD'}') : null,
      publishedAt: DateTime.tryParse('${j['publishedAt']}'),
      closesAt: DateTime.tryParse('${j['closesAt']}'),
      description: j['description'] is String ? j['description'] : null,
      openTo: [for (final l in (j['openTo'] as List? ?? const [])) '$l'],
      aiInterview: j['aiInterview'] == true,
      questions: [
        for (final q in (j['screeningQuestions'] as List? ?? const []))
          if (q is Map) ScreeningQuestion.fromJson(Map<String, dynamic>.from(q)),
      ],
    );
  }
}

/// A question the employer asks when you apply: text, yes_no or number.
class ScreeningQuestion {
  ScreeningQuestion({required this.id, required this.type, required this.required, required this.labels});
  final String id, type;
  final bool required;
  final Map<String, String> labels;

  /// In the app language, else English, else any.
  String get label => labels[lang.lang.name] ?? labels['en'] ?? (labels.values.isEmpty ? '' : labels.values.first);

  factory ScreeningQuestion.fromJson(Map<String, dynamic> j) => ScreeningQuestion(
    id: '${j['id']}',
    type: '${j['type'] ?? 'text'}',
    required: j['required'] == true,
    labels: {for (final e in Map<String, dynamic>.from(j['label'] as Map? ?? const {}).entries) e.key: '${e.value}'},
  );
}

class JobPage {
  JobPage(this.jobs, this.total, this.page);
  final List<Job> jobs;
  final int total, page;
}

class Ad {
  Ad({required this.title, this.imageUrl, this.logoUrl, this.linkUrl, this.cta, this.eventToken});
  final String title;
  final String? imageUrl, logoUrl, linkUrl, cta;

  /// Lets the app report impressions, views and clicks to the ad network.
  final String? eventToken;
  factory Ad.fromJson(Map<String, dynamic> j) {
    final km = lang.lang == Lang.km;
    return Ad(
      title: (km ? j['titleKm'] : null) ?? j['titleEn'] ?? '',
      imageUrl: j['imageUrl'],
      logoUrl: j['logoUrl'],
      linkUrl: j['linkUrl'],
      cta: (km ? j['ctaKm'] : null) ?? j['ctaEn'],
      eventToken: j['eventToken'] as String?,
    );
  }
}

class Me {
  Me({required this.id, required this.email, this.name, this.phone, this.accountRole});
  final String id, email;
  final String? name, phone;

  /// 'candidate' or 'employer' (staff and company accounts). Decides which side of the app opens.
  final String? accountRole;
  bool get isEmployer => accountRole == 'employer';
  String get displayName => (name?.trim().isNotEmpty ?? false) ? name!.trim() : email.split('@').first;
  String get initials {
    final parts = displayName.split(RegExp(r'[\s._-]+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.length == 1 ? parts.first.substring(0, 1) : parts[0][0] + parts[1][0]).toUpperCase();
  }

  Map<String, dynamic> toJson() => {'id': id, 'email': email, 'name': name, 'phone': phone, 'accountRole': accountRole};

  factory Me.fromJson(Map<String, dynamic> j) =>
      Me(
        id: '${j['id']}',
        email: '${j['email'] ?? ''}',
        name: (j['full_name'] ?? j['fullName'] ?? j['name']) as String?,
        phone: j['phone'] as String?,
        accountRole: j['accountRole'] as String?,
      );
}

/// Google sign-in found no account for this Google email: the app may create one.
class GoogleSignupNeeded implements Exception {
  GoogleSignupNeeded(this.signupToken, this.email);
  final String signupToken;
  final String? email;
}

/// A published policy document (Terms of Service or Privacy Policy).
class Policy {
  Policy({required this.id, required this.type, required this.version, required this.title, required this.content});
  final String id, type, version, title, content;
  factory Policy.fromJson(Map<String, dynamic> j) =>
      Policy(id: '${j['id']}', type: '${j['document_type']}', version: '${j['version']}', title: '${j['title'] ?? ''}', content: '${j['content'] ?? ''}');
}

/// New passwords need at least this many characters (the server's rule).
const kMinPasswordLength = 15;

/// Result of a password sign-in.
sealed class SignInResult {}

class SignedIn extends SignInResult {
  SignedIn(this.me);
  final Me me;
}

/// The account still needs its email confirmed: a 6-digit code was emailed.
class NeedsEmailCode extends SignInResult {
  NeedsEmailCode(this.challengeId);
  final String challengeId;
}

/// Two-step login is on: a code from the authenticator app finishes it.
class NeedsMfaCode extends SignInResult {
  NeedsMfaCode(this.mfaToken);
  final String mfaToken;
}

/// Shown when an employer or staff account tries something only job seekers can do.
const kEmployerAccountMessage = 'This email is used for an employer account. To look for jobs, use a different email.';

String? absUrl(Object? u) {
  if (u is! String || u.isEmpty) return null;
  return u.startsWith('http') ? u : '$apiBase$u';
}

// ---------------------------------------------------------------- client

/// HTTP client for the recruitment API. Keeps the session cookie on the phone,
/// and sends the website's Origin, which the server requires on sign-in requests.
class Api {
  static const _cookieKey = 'recruit.session';
  static const _sessionCookie = 'ops_talent_session';

  final http.Client _http = http.Client();
  String? _cookie;

  /// Keychain on iOS, Keystore-encrypted storage on Android.
  static const _secure = FlutterSecureStorage();
  static const _installedKey = 'recruit.installed';

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      // The iOS Keychain outlives an uninstall: a fresh install starts signed out.
      if (p.getBool(_installedKey) != true) {
        await _secure.delete(key: _cookieKey);
        await p.setBool(_installedKey, true);
      }
      _cookie = await _secure.read(key: _cookieKey);
      // Move a session saved by an older version out of plain storage.
      final old = p.getString(_cookieKey);
      if (old != null) {
        _cookie ??= old;
        await _secure.write(key: _cookieKey, value: _cookie);
        await p.remove(_cookieKey);
      }
    } catch (_) {}
  }

  bool get hasSession => _cookie != null;

  /// Called when the server says the saved session is no longer valid (401).
  void Function()? onSessionExpired;

  Future<void> _expired() async {
    final had = _cookie != null;
    await _saveCookie(null);
    if (had) onSessionExpired?.call();
  }

  Future<void> _saveCookie(String? value) async {
    _cookie = value;
    try {
      value == null ? await _secure.delete(key: _cookieKey) : await _secure.write(key: _cookieKey, value: value);
    } catch (_) {}
  }

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    'Origin': apiBase,
    'Accept-Language': lang.lang.name,
    if (_cookie != null || _nonceCookie != null) 'Cookie': [?_cookie, ?_nonceCookie].join('; '),
  };

  /// One-use Google sign-in nonce cookie (kept in memory only).
  String? _nonceCookie;
  static const _googleNonceCookie = 'ops_talent_google_nonce';

  /// For API helpers in other files (see candidate.dart).
  Future<dynamic> send(String method, String path, {Object? body, Map<String, String>? query, Duration timeout = const Duration(seconds: 20)}) =>
      _send(method, path, body: body, query: query, timeout: timeout);

  Future<dynamic> _send(String method, String path, {Object? body, Map<String, String>? query, Duration timeout = const Duration(seconds: 20)}) async {
    final uri = Uri.parse('$apiBase/api/v1$path').replace(queryParameters: query);
    final req = http.Request(method, uri)..headers.addAll(_headers);
    if (body != null) req.body = jsonEncode(body);
    late http.Response res;
    try {
      res = await _http.send(req).then(http.Response.fromStream).timeout(timeout);
    } catch (_) {
      throw ApiException(t('Can’t reach the server. Check your internet and try again.'));
    }
    final setCookie = res.headers['set-cookie'];
    if (setCookie != null && setCookie.contains('$_sessionCookie=')) {
      final m = RegExp('$_sessionCookie=([^;,]*)').firstMatch(setCookie);
      final v = m?.group(1) ?? '';
      await _saveCookie(v.isEmpty ? null : '$_sessionCookie=$v');
    }
    final nonce = setCookie == null ? null : RegExp('$_googleNonceCookie=([^;,]*)').firstMatch(setCookie)?.group(1);
    if (nonce != null) _nonceCookie = nonce.isEmpty ? null : '$_googleNonceCookie=$nonce';
    if (res.statusCode == 204 || res.body.isEmpty) return null;
    dynamic json;
    try {
      json = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw ApiException(t('Something went wrong. Please try again.'), status: res.statusCode);
    }
    if (res.statusCode >= 400) {
      if (res.statusCode == 401) await _expired();
      final err = json is Map ? json['error'] : null;
      final code = err is Map ? '${err['code']}' : null;
      throw ApiException(_friendly(code, err is Map ? '${err['message']}' : null), code: code, status: res.statusCode);
    }
    return json;
  }

  /// A long-lived response (live notifications). Closing [client] ends it.
  Future<http.StreamedResponse> openStream(http.Client client, String path) =>
      client.send(http.Request('GET', Uri.parse('$apiBase/api/v1$path'))..headers.addAll({..._headers, 'Accept': 'text/event-stream'}));

  /// A file the server sends as raw bytes (not JSON), such as the candidate's own CV.
  Future<Uint8List> getBytes(String path) async {
    final req = http.Request('GET', Uri.parse('$apiBase/api/v1$path'))..headers.addAll({..._headers, 'Accept': '*/*'});
    late http.Response res;
    try {
      res = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 30)));
    } catch (_) {
      throw ApiException(t('Can’t reach the server. Check your internet and try again.'));
    }
    if (res.statusCode >= 400) {
      if (res.statusCode == 401) await _expired();
      String? code, message;
      try {
        final err = (jsonDecode(utf8.decode(res.bodyBytes)) as Map)['error'];
        if (err is Map) (code, message) = ('${err['code']}', '${err['message']}');
      } catch (_) {}
      throw ApiException(_friendly(code, message), code: code, status: res.statusCode);
    }
    return res.bodyBytes;
  }

  String _friendly(String? code, String? message) => switch (code) {
    'INVALID_CREDENTIALS' => t('Email or password is incorrect.'),
    'INVALID_CODE' || 'INVALID_OTP' => t('That code is not right. Check the email and try again.'),
    'INVALID_MFA_CODE' => t('That code is not right. Check the time on your phone and try again.'),
    'MFA_LOCKED' => t('Too many wrong codes. Please wait a few minutes.'),
    'MFA_TOKEN_EXPIRED' => t('This sign-in has expired. Please sign in again.'),
    'ACCOUNT_ROLE_CONFLICT_EMPLOYER' => t(kEmployerAccountMessage),
    'PLAN_REQUIRED' => t('Your company’s plan has ended, so jobs can’t be opened right now.'),
    'JOB_LIMIT_REACHED' => t('Your company has reached its number of open jobs. Close one first.'),
    'AI_INTERVIEW_NOT_READY' => t('This job needs more AI interview questions before it can open. Add them on the website.'),
    'REQUISITION_NOT_APPROVED' => t('The job request must be approved first.'),
    'SELF_APPROVAL' => t('Someone else must approve your own request.'),
    'ALREADY_DECIDED' || 'INVALID_STATE' => t('This was already decided.'),
    'QR_EXPIRED' => t('This QR code has expired. Refresh it on the website and scan again.'),
    'QR_ALREADY_USED' => t('This QR code was already used. Refresh it on the website and scan again.'),
    'FORBIDDEN' => t('You don’t have permission to do this.'),
    'CODE_RATE_LIMITED' => t('Please wait a minute before asking for another code.'),
    'AUTH_RATE_LIMITED' => t('Too many tries. Please wait a few minutes.'),
    _ => message ?? t('Something went wrong. Please try again.'),
  };

  // ----- account

  Future<Me?> me() async {
    if (_cookie == null) return null;
    try {
      final j = await _send('GET', '/auth/me');
      return Me.fromJson(Map<String, dynamic>.from(j['data']));
    } on ApiException catch (e) {
      if (e.status == 401) return null;
      rethrow;
    }
  }

  // Sign-in sends no "portal": one form serves job seekers and employers, and the
  // account's role ([Me.accountRole]) picks the side of the app.
  Future<SignInResult> signIn(String email, String password) async {
    final j = await _send('POST', '/auth/signin', body: {'email': email.trim(), 'password': password});
    final d = Map<String, dynamic>.from(j['data']);
    if (d['challengeId'] != null) return NeedsEmailCode('${d['challengeId']}');
    if (d['mfaRequired'] == true) return NeedsMfaCode('${d['mfaToken']}');
    return SignedIn(Me.fromJson(d));
  }

  /// Finish a two-step login with the 6-digit code from the authenticator app.
  Future<Me> verifyMfa(String mfaToken, String code) async {
    final j = await _send('POST', '/auth/mfa/verify', body: {'mfaToken': mfaToken, 'code': code.trim()});
    return Me.fromJson(Map<String, dynamic>.from(j['data']));
  }

  /// The server's Google web client ID (Google ID tokens must be issued for it), or null.
  Future<String?> googleWebClientId() async {
    final j = await _send('GET', '/auth/providers');
    final id = (j['data']?['google'] as Map?)?['clientId'];
    return id is String && id.isNotEmpty ? id : null;
  }

  /// Step 1 of Google sign-in: a nonce that the Google ID token must carry.
  Future<String> googleNonce() async {
    final j = await _send('GET', '/auth/google/nonce');
    return '${j['data']['nonce']}';
  }

  /// Step 2: the Google ID token (made with [googleNonce]) for a session.
  Future<SignInResult> googleSignIn(String idToken) async {
    try {
      final j = await _send('POST', '/auth/google/one-tap', body: {'credential': idToken});
      final d = Map<String, dynamic>.from(j['data']);
      if (d['signupRequired'] == true) {
        throw GoogleSignupNeeded('${d['signupToken']}', d['email'] as String?);
      }
      if (d['mfaRequired'] == true) return NeedsMfaCode('${d['mfaToken']}');
      return SignedIn(Me.fromJson(d));
    } finally {
      _nonceCookie = null;
    }
  }

  /// Finish creating an account from a Google sign-in (after the person agreed to the policies).
  Future<SignInResult> socialSignUp(String signupToken, List<Policy> accepted) async {
    final terms = accepted.firstWhere((p) => p.type == 'terms_of_service');
    final privacy = accepted.firstWhere((p) => p.type == 'privacy_policy');
    final j = await _send(
      'POST',
      '/auth/social-signup',
      body: {
        'signupToken': signupToken,
        'acceptTerms': true,
        'termsVersion': terms.version,
        'privacyVersion': privacy.version,
        'termsDocumentId': terms.id,
        'privacyDocumentId': privacy.id,
        'accountIntent': 'candidate',
      },
    );
    final d = Map<String, dynamic>.from(j['data']);
    if (d['challengeId'] != null) return NeedsEmailCode('${d['challengeId']}');
    return SignedIn(Me.fromJson(d));
  }

  /// The Terms of Service and Privacy Policy a new account must accept.
  /// The server publishes them in English only.
  Future<List<Policy>> policies() async {
    final j = await _send('GET', '/policies', query: {'locale': 'en'});
    return [for (final p in (j['data'] as List)) Policy.fromJson(Map<String, dynamic>.from(p))];
  }

  /// Create a job seeker account. The server emails a 6-digit code; returns its challenge id.
  Future<String> signUp(String email, String password, List<Policy> accepted) async {
    final terms = accepted.firstWhere((p) => p.type == 'terms_of_service');
    final privacy = accepted.firstWhere((p) => p.type == 'privacy_policy');
    final j = await _send(
      'POST',
      '/auth/signup',
      body: {
        'email': email.trim(),
        'password': password,
        'acceptTerms': true,
        'termsVersion': terms.version,
        'privacyVersion': privacy.version,
        'termsDocumentId': terms.id,
        'privacyDocumentId': privacy.id,
        'accountIntent': 'candidate',
      },
    );
    return '${j['data']['challengeId']}';
  }

  Future<Me> verifyEmail(String challengeId, String code) async {
    final j = await _send('POST', '/auth/verify-email', body: {'challengeId': challengeId, 'code': code.trim()});
    return Me.fromJson(Map<String, dynamic>.from(j['data']));
  }

  /// Sends a new code; returns the new challenge id (the old code stops working).
  Future<String> resendCode(String challengeId) async {
    final j = await _send('POST', '/auth/resend-code', body: {'challengeId': challengeId});
    return '${j['data']['challengeId']}';
  }

  /// Email a one-time sign-in code. Returns its challenge id; finish with [verifyEmail].
  /// The server answers the same way for unknown emails, so no code may arrive.
  Future<String> requestSigninCode(String email) async {
    final j = await _send('POST', '/auth/request-signin-code', body: {'email': email.trim()});
    return '${j['data']['challengeId']}';
  }

  /// Email a password reset code. Returns its challenge id for [resetPassword].
  Future<String> requestPasswordReset(String email) async {
    final j = await _send('POST', '/auth/request-password-reset', body: {'email': email.trim()});
    return '${j['data']['challengeId']}';
  }

  /// Set a new password with the emailed code. Every session of the account ends.
  Future<void> resetPassword(String challengeId, String code, String password) async {
    await _send('POST', '/auth/reset-password', body: {'challengeId': challengeId, 'code': code.trim(), 'password': password});
    await _saveCookie(null);
  }

  // ----- security settings (signed in)

  Future<bool> mfaEnabled() async {
    final j = await _send('GET', '/auth/mfa');
    return j['data']['enabled'] == true;
  }

  /// Start turning on two-step login: the key and a QR code (a data: URL) for an authenticator app.
  Future<({String key, String qrImage})> mfaSetup() async {
    final j = await _send('POST', '/auth/mfa/setup');
    return (key: '${j['data']['key']}', qrImage: '${j['data']['qrImage']}');
  }

  Future<void> mfaConfirm(String code) => _send('POST', '/auth/mfa/confirm', body: {'code': code.trim()});

  Future<void> mfaDisable(String code) => _send('POST', '/auth/mfa/disable', body: {'code': code.trim()});

  /// Ends every session of this account except this phone's. Returns how many ended.
  Future<int> signOutOtherDevices() async {
    final j = await _send('POST', '/account/sessions/sign-out-others');
    return (j['data']['signedOut'] as num?)?.toInt() ?? 0;
  }

  Future<void> signOut() async {
    try {
      await _send('POST', '/auth/signout');
    } catch (_) {}
    await _saveCookie(null);
  }

  // ----- public jobs

  Future<JobPage> jobs({
    String? q,
    String? company,
    String? category,
    String? location,
    String? industry,
    String sort = 'new',
    int page = 1,
    int pageSize = 20,
  }) async {
    final j = await _send(
      'GET',
      '/public/jobs',
      query: {
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        'company': ?company,
        'jobFunction': ?category,
        'location': ?location,
        'industry': ?industry,
        'sort': sort,
        'page': '$page',
        'pageSize': '$pageSize',
      },
    );
    return JobPage(
      [for (final x in j['data']) Job.fromJson(Map<String, dynamic>.from(x))],
      (j['total'] as num?)?.toInt() ?? 0,
      (j['page'] as num?)?.toInt() ?? page,
    );
  }

  /// Values the job filters can take, from the live jobs.
  Future<({List<String> categories, List<String> locations, List<String> industries})> jobFilters() async {
    final d = (await _send('GET', '/public/jobs/facets'))['data'] as Map;
    List<String> sorted(Object? v) => [for (final x in (v as List? ?? const [])) '$x']..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return (categories: sorted(d['functions']), locations: sorted(d['locations']), industries: sorted(d['industries']));
  }

  /// Job categories, the ones with most jobs first.
  Future<List<JobCategory>> categories() async {
    final j = await _send('GET', '/public/jobs/facets');
    final counts = Map<String, dynamic>.from(j['data']['functionCounts'] ?? const {});
    return [for (final e in counts.entries) JobCategory(e.key, (e.value as num).toInt())]
      ..sort((a, b) => a.jobs != b.jobs ? b.jobs.compareTo(a.jobs) : a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// The company page: about, website, cover (jobs come from [jobs] with company:).
  Future<Company> company(String slug) async {
    final j = await _send('GET', '/public/companies/$slug', query: {'pageSize': '1'});
    return Company.fromJson(Map<String, dynamic>.from(j['data']['company']));
  }

  /// One company's news posts, newest first.
  Future<({List<ActivityPost> posts, bool hasMore})> companyPosts(String slug, {int offset = 0, int limit = 12}) async {
    final j = await _send('GET', '/public/companies/$slug/activity', query: {'limit': '$limit', 'offset': '$offset'});
    return (
      posts: [for (final p in (j['data'] as List? ?? const [])) ActivityPost.fromJson(Map<String, dynamic>.from(p))],
      hasMore: j['pagination']?['hasMore'] == true,
    );
  }

  /// News from all companies, in a shuffled order that [seed] keeps steady while paging.
  Future<({List<ActivityPost> posts, String? next})> activityFeed(String seed, {String? cursor, int limit = 12}) async {
    final j = await _send('GET', '/public/company-activity', query: {'seed': seed, 'limit': '$limit', 'cursor': ?cursor});
    return (
      posts: [for (final p in (j['data'] as List? ?? const [])) ActivityPost.fromJson(Map<String, dynamic>.from(p))],
      next: j['nextCursor'] as String?,
    );
  }

  Future<Job> job(String id) async {
    final j = await _send('GET', '/public/jobs/$id');
    return Job.fromJson(Map<String, dynamic>.from(j['data']));
  }

  Future<List<Company>> companies() async {
    final j = await _send('GET', '/public/companies');
    return [for (final x in j['data']) Company.fromJson(Map<String, dynamic>.from(x))];
  }

  Future<List<Ad>> ads() async {
    try {
      final j = await _send('GET', '/public/ads');
      return [for (final x in j['data']) Ad.fromJson(Map<String, dynamic>.from(x))];
    } catch (_) {
      return const []; // ads never break the page
    }
  }

  /// Impressions and views already reported this run (each counts once, like on the website).
  final _adReported = <String>{};

  /// Report an ad 'impression', 'view' or 'click'. Never fails the screen.
  Future<void> reportAd(Ad ad, String type) async {
    final token = ad.eventToken;
    if (token == null) return;
    final key = '$token:$type';
    if (type != 'click' && !_adReported.add(key)) return;
    try {
      await _send('POST', '/public/ads/events', body: {'eventToken': token, 'eventType': type, 'externalEventId': _uuid()});
    } catch (_) {
      _adReported.remove(key);
    }
  }

  static String _uuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  // ----- saved jobs (signed in)

  Future<Set<String>> savedJobIds() async {
    final j = await _send('GET', '/candidate/saved-jobs');
    final d = j['data'];
    final out = <String>{};
    for (final x in (d is List ? d : const [])) {
      out.add(x is Map ? '${x['jobId'] ?? x['id']}' : '$x');
    }
    return out;
  }

  Future<List<Job>> savedJobCards() async {
    final j = await _send('GET', '/candidate/saved-jobs', query: {'view': 'cards'});
    return [for (final x in j['data']) Job.fromJson(Map<String, dynamic>.from(x))];
  }

  /// The candidate's identity verification. The server asks KYC for news while one is open.
  Future<CandidateKyc> candidateKyc() async {
    final j = await _send('GET', '/candidate/kyc');
    return CandidateKyc.fromJson(Map<String, dynamic>.from(j['data']));
  }

  /// Starts or resumes verification; returns the address of KYC's page. [locale] is 'en' or 'km'.
  Future<String> startKyc(String locale) async {
    final j = await _send('POST', '/candidate/kyc/sessions', body: {'locale': locale});
    return '${j['data']['url']}';
  }

  Future<void> setSaved(String jobId, bool saved) => _send(saved ? 'PUT' : 'DELETE', '/candidate/saved-jobs/$jobId');

  /// The candidate's own profile photo, or null.
  Future<Uint8List?> photo() async {
    final j = await _send('GET', '/candidate/profile/photo');
    return _dataUrlBytes((j['data'] as Map?)?['photoUrl']);
  }

  /// Upload a JPG as the profile photo (null removes it).
  Future<Uint8List?> setPhoto(Uint8List? jpg) async {
    final j = jpg == null
        ? await _send('DELETE', '/candidate/profile/photo')
        : await _send('PUT', '/candidate/profile/photo', body: {'mimeType': 'image/jpeg', 'contentBase64': base64Encode(jpg)});
    return _dataUrlBytes((j['data'] as Map?)?['photoUrl']);
  }
}

Uint8List? _dataUrlBytes(Object? url) {
  if (url is! String) return null;
  final comma = url.indexOf(',');
  if (!url.startsWith('data:') || comma < 0) return null;
  try {
    return base64Decode(url.substring(comma + 1));
  } catch (_) {
    return null;
  }
}
