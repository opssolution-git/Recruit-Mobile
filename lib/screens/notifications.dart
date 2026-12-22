import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../app_state.dart';
import '../employer/links.dart';
import '../i18n.dart';
import '../live_notifications.dart';
import '../notifications.dart';
import '../push.dart';
import '../theme.dart';
import '../widgets.dart';
import 'applications.dart';
import 'job_detail.dart';
import 'my_profile.dart';

/// True while the list is open, so the app does not also show a banner for the same item.
bool _onNotificationsScreen = false;
bool get onNotificationsScreen => _onNotificationsScreen;

/// Notifications: application updates, interviews, job alerts and tips, newest first.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification>? items;
  String? error;
  bool more = true, loadingMore = false;

  Api get api => context.read<AppState>().api;

  StreamSubscription<List<AppNotification>>? _live;

  @override
  void initState() {
    super.initState();
    _onNotificationsScreen = true;
    _load();
    // New notifications appear at the top while this screen is open.
    _live = LiveNotifications.instance.items.listen((fresh) {
      final current = items;
      if (current == null || !mounted) return;
      final known = {for (final n in current) n.id};
      setState(() => items = [...fresh.where((n) => !known.contains(n.id)).toList().reversed, ...current]);
    });
  }

  @override
  void dispose() {
    _onNotificationsScreen = false;
    _live?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!api.hasSession) {
      setState(() => items = const []);
      return;
    }
    try {
      final (list, _) = await api.notifications();
      if (!mounted) return;
      setState(() {
        items = list;
        more = list.length >= 30;
        error = null;
      });
    } on ApiException catch (e) {
      // A server without the notification center yet answers 404: show the empty list, not an error.
      if (mounted) setState(() => e.status == 404 ? items = const [] : error = e.message);
    }
  }

  Future<void> _loadMore() async {
    final current = items;
    if (current == null || current.isEmpty || !more || loadingMore) return;
    loadingMore = true;
    try {
      final (list, _) = await api.notifications(before: current.last.createdAt.toUtc().toIso8601String());
      if (mounted) {
        setState(() {
          items = [...current, ...list];
          more = list.length >= 30;
        });
      }
    } catch (_) {
    } finally {
      loadingMore = false;
    }
  }

  Future<void> _readAll() async {
    setState(() {
      for (final n in items ?? const <AppNotification>[]) {
        n.read = true;
      }
    });
    try {
      await api.markAllNotificationsRead();
    } catch (_) {}
  }

  Future<void> _open(AppNotification n) async {
    if (!n.read) {
      setState(() => n.read = true);
      api.markNotificationRead(n.id).catchError((_) {});
    }
    final link = n.link ?? '';
    final nav = Navigator.of(context);
    final interview = RegExp(r'^/me/interviews/([\w-]+)').firstMatch(link);
    final job = RegExp(r'^/jobs/([\w-]+)').firstMatch(link);
    if (interview != null) {
      _interviewSheet('$apiBase$link', n.params['job'] as String? ?? '');
    } else if (job != null) {
      try {
        final j = await api.job(job.group(1)!);
        if (mounted) nav.push(MaterialPageRoute(builder: (_) => JobDetailScreen(job: j)));
      } on ApiException catch (e) {
        if (mounted) toast(context, e.message);
      }
    } else if (link.startsWith('/me?tab=applications')) {
      nav.push(MaterialPageRoute(builder: (_) => const ApplicationsScreen()));
    } else if (link == profileLink) {
      // The job seeker shell shows its Profile tab.
      Push.instance.opened.add((id: '', link: link));
    } else if (n.kind == 'cand.profile_tip') {
      final ok = await pickAndUploadCv(context);
      if (ok && mounted) toast(context, t('CV uploaded'));
    } else if (link == '/jobs') {
      nav.pop();
    } else if (link.startsWith('/dashboard')) {
      await openEmployerLink(context, link);
    }
  }

  void _interviewSheet(String link, String job) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.smart_toy_outlined, color: Color(0xFF6D28D9)),
                const SizedBox(width: 8),
                Expanded(child: Text(t('Your AI interview is ready'), style: tH2)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              t('Open this link on a laptop or computer with a camera and microphone. It takes about 15 minutes.'),
              style: tSub,
            ),
            const SizedBox(height: 12),
            SelectableText(link, style: const TextStyle(fontSize: 12.5, color: Color(0xFF6D28D9), fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: link));
                      Navigator.of(sheet).pop();
                      toast(context, t('Link copied'));
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: Text(t('Copy link')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.of(sheet).pop();
                      SharePlus.instance.share(ShareParams(text: '${t('My AI interview for {job}', {'job': job})}\n$link'));
                    },
                    icon: const Icon(Icons.ios_share_rounded, size: 16),
                    label: Text(t('Send to computer')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  void _settings() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationSettingsScreen()));

  @override
  Widget build(BuildContext context) {
    final list = items;
    final hasUnread = list?.any((n) => !n.read) ?? false;
    return Scaffold(
      backgroundColor: XC.bg,
      appBar: AppBar(
        backgroundColor: XC.bg,
        surfaceTintColor: Colors.transparent,
        title: Text(t('Notifications'), style: tH2),
        actions: [
          if (hasUnread) TextButton(onPressed: _readAll, child: Text(t('Mark all read'))),
          if (api.hasSession)
            IconButton(tooltip: t('Notification settings'), onPressed: _settings, icon: const Icon(Icons.tune_rounded)),
        ],
      ),
      body: error != null
          ? Center(
              child: EmptyState(
                icon: Icons.cloud_off_rounded,
                title: t('Could not load notifications'),
                body: error,
                action: OutlinedButton(onPressed: _load, child: Text(t('Try again'))),
              ),
            )
          : list == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: list.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 60),
                        EmptyState(
                          icon: Icons.notifications_none_rounded,
                          title: t('You’re all caught up'),
                          body: context.read<AppState>().isEmployer
                              ? t('New applicants, interviews and approvals will show here.')
                              : t('Application updates, interview invitations and new jobs for you will show here.'),
                        ),
                      ],
                    )
                  : NotificationListener<ScrollNotification>(
                      onNotification: (s) {
                        if (s.metrics.extentAfter < 300) _loadMore();
                        return false;
                      },
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => _NotificationTile(n: list[i], onTap: () => _open(list[i])),
                      ),
                    ),
            ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.n, required this.onTap});
  final AppNotification n;
  final VoidCallback onTap;

  static (IconData, Color, Color) _style(String kind) => switch (kind) {
    'cand.application_received' => (Icons.check_circle_outline_rounded, const Color(0xFF15803D), const Color(0xFFE8F7EE)),
    'cand.status_changed' => (Icons.trending_up_rounded, XC.primaryDark, XC.primarySoft),
    'cand.offer' || 'emp.offer_response' => (Icons.emoji_events_outlined, const Color(0xFFB45309), const Color(0xFFFEF3C7)),
    'cand.interview_scheduled' ||
    'emp.interview_reminder' => (Icons.event_outlined, const Color(0xFF4338CA), const Color(0xFFEEF2FF)),
    'cand.interview_reminder' => (Icons.alarm_rounded, const Color(0xFF4338CA), const Color(0xFFEEF2FF)),
    'cand.ai_interview' ||
    'cand.ai_interview_reminder' ||
    'emp.ai_interview_done' => (Icons.smart_toy_outlined, const Color(0xFF7E22CE), const Color(0xFFF3E8FF)),
    'cand.saved_job_closing' || 'emp.job_expired' => (Icons.timer_outlined, XC.red, XC.redSoft),
    'cand.job_matches' => (Icons.auto_awesome_rounded, XC.primaryDark, XC.primarySoft),
    'cand.profile_tip' => (Icons.description_outlined, const Color(0xFF334155), const Color(0xFFF1F5F9)),
    'cand.kyc_verified' => (Icons.verified_user_outlined, const Color(0xFF15803D), const Color(0xFFE8F7EE)),
    'cand.kyc_rejected' => (Icons.gpp_bad_outlined, XC.red, XC.redSoft),
    _ => (Icons.notifications_none_rounded, const Color(0xFF334155), const Color(0xFFF1F5F9)),
  };

  String _ago() {
    final m = DateTime.now().difference(n.createdAt).inMinutes;
    if (m < 1) return t('Just now');
    if (m < 60) return t('{n} min ago', {'n': m});
    if (m < 60 * 24) return t('{n} h ago', {'n': (m / 60).round()});
    return t('{n} d ago', {'n': (m / 1440).round()});
  }

  @override
  Widget build(BuildContext context) {
    final (icon, fg, bg) = _style(n.kind);
    return Material(
      color: n.read ? Colors.white : const Color(0xFFF5F9FF),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: n.read ? XC.line : const Color(0xFFD6E4FF)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(icon, color: fg, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n.title,
                      style: TextStyle(fontSize: 14.5, fontWeight: n.read ? FontWeight.w500 : FontWeight.w700, color: XC.ink, height: 1.3),
                    ),
                    if (n.body.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(n.body, style: const TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.4)),
                    ],
                    const SizedBox(height: 6),
                    Text(_ago(), style: const TextStyle(fontSize: 11.5, color: XC.ink3)),
                  ],
                ),
              ),
              if (!n.read)
                Container(
                  margin: const EdgeInsets.only(left: 8, top: 6),
                  width: 9,
                  height: 9,
                  decoration: const BoxDecoration(color: XC.primary, shape: BoxShape.circle),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Switch notification groups on or off (saved on the server, so the website follows the same choice).
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});
  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  List<String>? muted;
  String? error;

  @override
  void initState() {
    super.initState();
    context.read<AppState>().api.notificationMuted().then((m) {
      if (mounted) setState(() => muted = m);
    }).catchError((Object e) {
      if (mounted) setState(() => error = e is ApiException ? e.message : '$e');
    });
  }

  Future<void> _toggle(String group, bool on) async {
    final before = muted!;
    final next = on ? before.where((g) => g != group).toList() : [...before, group];
    setState(() => muted = next);
    try {
      await context.read<AppState>().api.setNotificationMuted(next);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => muted = before);
      toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: XC.bg,
    appBar: AppBar(backgroundColor: XC.bg, surfaceTintColor: Colors.transparent, title: Text(t('Notification settings'), style: tH2)),
    body: error != null
        ? Center(child: EmptyState(icon: Icons.cloud_off_rounded, title: t('Could not load notifications'), body: error))
        : muted == null
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Text(t('Choose what you want to hear about. You can change this any time.'), style: tSub),
              ),
              Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: XC.line),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final (i, g) in (context.read<AppState>().isEmployer ? employerNotificationGroups : candidateNotificationGroups).indexed) ...[
                      if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                      SwitchListTile.adaptive(
                        value: !muted!.contains(g.id),
                        onChanged: (on) => _toggle(g.id, on),
                        title: Text(g.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                        subtitle: Text(g.hint, style: const TextStyle(fontSize: 12.5, color: XC.ink2)),
                        activeTrackColor: XC.primary,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
  );
}
