import 'package:flutter/foundation.dart';

import 'api.dart';
import 'i18n.dart';

/// One in-app notification (GET /notifications). The server sends a kind and values, never text:
/// the app writes the sentence in the reader's language.
class AppNotification {
  AppNotification(this.j);
  final Map<String, dynamic> j;

  String get id => '${j['id']}';
  String get kind => '${j['kind']}';
  Map<String, dynamic> get params => Map<String, dynamic>.from(j['params'] as Map? ?? const {});
  String? get link => j['link'] as String?;
  bool read = false;
  DateTime get createdAt => DateTime.tryParse('${j['createdAt']}')?.toLocal() ?? DateTime.now();

  static AppNotification fromJson(Map<String, dynamic> j) => AppNotification(j)..read = j['read'] == true;

  String _p(String key) => params[key] == null ? '' : '${params[key]}';

  String get title {
    final v = _values;
    return switch (kind) {
      'cand.application_received' => t('Application sent'),
      'cand.status_changed' => t('Application update: {status}', v),
      'cand.offer' => t('You received a job offer!'),
      'cand.interview_scheduled' => t('Interview scheduled'),
      'cand.interview_reminder' => params['when'] == 'hour' ? t('Interview in 1 hour') : t('Interview tomorrow'),
      'cand.ai_interview' => t('Your AI interview is ready'),
      'cand.ai_interview_reminder' => t('Don’t forget your AI interview'),
      'cand.saved_job_closing' => t('Saved job closing soon'),
      'cand.job_matches' => t('New jobs for you: {count}', v),
      'cand.profile_tip' => t('Add your CV to apply faster'),
      'cand.kyc_verified' => t('Identity verified'),
      'cand.kyc_rejected' => t('Identity not verified'),
      'emp.new_application' => t('New application'),
      'emp.ai_interview_done' => t('AI interview finished'),
      'emp.offer_response' => params['accepted'] == true ? t('Offer accepted') : t('Offer declined'),
      'emp.interview_reminder' => t('Interview in 1 hour'),
      'emp.job_closing' => t('Job closing in 3 days'),
      'emp.job_expired' => t('Job expired'),
      'emp.approval_pending' => t('Waiting for your approval'),
      'emp.member_joined' => t('New team member'),
      _ => t('Notifications'),
    };
  }

  String get body {
    final v = _values;
    return switch (kind) {
      'cand.application_received' => t('Your application for {job} at {company} was sent.', v),
      'cand.status_changed' =>
        params['status'] == 'not_selected'
            ? t('{company} decided not to continue with your application for {job}. Keep going, new jobs are posted every day.', v)
            : t('Your application for {job} at {company} moved forward.', v),
      'cand.offer' => t('{company} sent you an offer for {job}. Open it to read the letter and reply.', v),
      'cand.interview_scheduled' => t('{company} invited you to an interview for {job} on {at}.', v),
      'cand.interview_reminder' => t('{job} at {company}, {at}.', v),
      'cand.ai_interview' => t('Finish your AI interview for {job} at {company}. It takes about 15 minutes on a computer.', v),
      'cand.ai_interview_reminder' => t('Your AI interview for {job} at {company} is still waiting.', v),
      'cand.saved_job_closing' => t('{job} at {company} closes on {date}. Apply before it ends.', v),
      'cand.job_matches' => t('Matching your skills: {jobs}', v),
      'cand.profile_tip' => t('Upload your CV once and use it for every application.'),
      'cand.kyc_verified' => t('Your identity check was approved. Employers now see that you are verified.'),
      'cand.kyc_rejected' => t('We could not verify your identity. Open your profile to try again.'),
      'emp.new_application' => t('{candidate} applied for {job}.', v),
      'emp.ai_interview_done' =>
        params['score'] == null
            ? t('{candidate} finished the AI interview for {job}. Ready to review.', v)
            : t('{candidate} finished the AI interview for {job}. Score: {score}/100.', v),
      'emp.offer_response' => t('{candidate} replied to the offer for {job}.', v),
      'emp.interview_reminder' => t('{candidate} for {job}, {at}.', v),
      'emp.job_closing' => t('{job} closes on {date}. Extend it if you need more applicants.', v),
      'emp.job_expired' => t('{job} stopped taking applications on {date}. Extend or close it.', v),
      'emp.approval_pending' => t('Something needs your decision. Tap to see it.'),
      'emp.member_joined' => t('{name} joined your company on OPS Talent.', v),
      _ => '',
    };
  }

  Map<String, Object?> get _values => {
    'job': _p('job'),
    'company': _p('company'),
    'candidate': _p('candidate'),
    'name': _p('name'),
    'score': _p('score'),
    'count': _p('count'),
    'jobs': (params['jobs'] as List?)?.join(', ') ?? '',
    'at': _when(params['at']),
    'date': _when(params['closesAt'] ?? params['dueAt'], time: false),
    'status': switch (params['status']) {
      'in_review' => t('In review'),
      'interview' => t('Interview stage'),
      'hired' => t('Hired'),
      'not_selected' => t('Not selected'),
      _ => '',
    },
  };

  static String _when(Object? iso, {bool time = true}) {
    final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
    if (d == null) return '';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final day = '${d.day} ${t(months[d.month - 1])} ${d.year}';
    if (!time) return day;
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$day, $h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  }
}

/// Notification groups a candidate can switch off, with their labels.
List<({String id, String label, String hint})> get candidateNotificationGroups => [
  (id: 'applications', label: t('Application updates'), hint: t('Sent, moved forward, offers and results')),
  (id: 'interviews', label: t('Interviews'), hint: t('Invitations, AI interviews and reminders')),
  (id: 'job_alerts', label: t('Job alerts'), hint: t('New jobs that fit your skills or headline, saved jobs closing soon')),
  (id: 'job_alert_emails', label: t('Job match emails'), hint: t('A daily email with new jobs that fit your profile')),
  (id: 'tips', label: t('Profile tips'), hint: t('Ways to make your profile stronger')),
];

/// Notification groups company staff can switch off.
List<({String id, String label, String hint})> get employerNotificationGroups => [
  (id: 'new_applications', label: t('New applicants'), hint: t('When someone applies for your jobs')),
  (id: 'staff_interviews', label: t('Interviews'), hint: t('A reminder one hour before')),
  (id: 'ai_results', label: t('AI interview results'), hint: t('When a candidate finishes an AI interview')),
  (id: 'offers', label: t('Offer replies'), hint: t('When a candidate accepts or declines')),
  (id: 'approvals', label: t('Approvals'), hint: t('Job requests and offers waiting for you')),
  (id: 'jobs', label: t('Your jobs'), hint: t('Jobs closing soon or expired')),
  (id: 'team', label: t('Team'), hint: t('New members of your company')),
];

/// The website's link to the job seeker's own profile, where the identity check is.
const profileLink = '/me?tab=profile';

/// Unread count for the bell badges; refreshed on launch, on resume and after reading.
final unreadNotifications = ValueNotifier<int>(0);

extension NotificationApi on Api {
  Future<(List<AppNotification>, int)> notifications({String? before}) async {
    final j = await send('GET', '/notifications', query: {'before': ?before});
    final data = Map<String, dynamic>.from(j['data'] as Map);
    final items = [for (final e in data['items'] as List) AppNotification.fromJson(Map<String, dynamic>.from(e))];
    final unread = (data['unread'] as num?)?.toInt() ?? 0;
    unreadNotifications.value = unread;
    return (items, unread);
  }

  /// Quietly updates [unreadNotifications]; a signed-out app or an older server just shows no badge.
  Future<void> refreshUnread() async {
    if (!hasSession) {
      unreadNotifications.value = 0;
      return;
    }
    try {
      final j = await send('GET', '/notifications/unread-count');
      unreadNotifications.value = ((j['data'] as Map)['unread'] as num?)?.toInt() ?? 0;
    } catch (_) {}
  }

  Future<void> markNotificationRead(String id) async {
    final j = await send('POST', '/notifications/$id/read');
    unreadNotifications.value = ((j['data'] as Map)['unread'] as num?)?.toInt() ?? 0;
  }

  Future<void> markAllNotificationsRead() async {
    await send('POST', '/notifications/read-all');
    unreadNotifications.value = 0;
  }

  Future<List<String>> notificationMuted() async {
    final j = await send('GET', '/notifications/settings');
    return [for (final m in (j['data'] as Map)['muted'] as List) '$m'];
  }

  Future<List<String>> setNotificationMuted(List<String> muted) async {
    final j = await send('PUT', '/notifications/settings', body: {'muted': muted});
    return [for (final m in (j['data'] as Map)['muted'] as List) '$m'];
  }
}
