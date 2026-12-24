import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../notifications.dart';
import '../screens/notifications.dart';
import '../screens/scan.dart';
import '../theme.dart';
import '../widgets.dart';
import 'account.dart';
import 'applicants.dart';
import 'approvals.dart';
import 'employer_api.dart';
import 'interviews.dart';
import 'parts.dart';

/// Home tab: what needs attention today.
class EmployerHome extends StatefulWidget {
  const EmployerHome({super.key, required this.company, required this.goTab});
  final EmployerCompany company;
  final void Function(int) goTab;
  @override
  State<EmployerHome> createState() => _EmployerHomeState();
}

class _EmployerHomeState extends State<EmployerHome> with EmployerData {
  late HiringSummary summary;
  List<Applicant> fresh = const [];
  int? freshTotal;
  List<Interview> today = const [];
  int waiting = 0;

  EmployerCompany get company => widget.company;

  @override
  Future<VoidCallback> fetch() async {
    final org = company.id, start = dayOf(DateTime.now());
    final (s, a, i, w) = await (
      api.hiringSummary(org),
      api.applicants(org, onlyNew: true, limit: 5),
      api.interviews(org, from: start, to: DateTime(start.year, start.month, start.day + 1)),
      company.canApprove ? api.approvals(org).then((x) => x.count) : Future.value(0),
    ).wait;
    return () {
      summary = s;
      fresh = a.items.take(5).toList();
      freshTotal = a.total ?? a.items.length;
      today = i.where((x) => x.status == 'scheduled').toList();
      waiting = w;
    };
  }

  void _open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: RefreshIndicator(
        onRefresh: load,
        edgeOffset: top,
        child: ListView(
          padding: EdgeInsets.only(bottom: company.canManageJobs ? 200 : 130),
          children: [
            _header(top),
            if (!loaded)
              SizedBox(height: 360, child: whenLoaded(SizedBox.shrink))
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _content()),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content() => [
    Row(
      spacing: 10,
      children: [
        _Stat(Icons.work_outline_rounded, t('Open jobs'), summary.openJobs, () => widget.goTab(3)),
        _Stat(Icons.people_outline_rounded, t('Applicants'), summary.applications, () => widget.goTab(1)),
        _Stat(Icons.emoji_events_outlined, t('Hired'), summary.hired, null),
      ],
    ),
    if (waiting > 0) ...[
      const SizedBox(height: 12),
      ECard(
        onTap: () => _open(ApprovalsScreen(company: company)),
        child: Row(
          children: [
            const Icon(Icons.fact_check_outlined, color: XC.orange),
            const SizedBox(width: 12),
            Expanded(
              child: Text(t('Waiting for your approval: {n}', {'n': waiting}), style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            const Icon(Icons.chevron_right_rounded, color: XC.ink3),
          ],
        ),
      ),
    ],
    SectionTitle(t('Interviews today'), action: t('See all'), onAction: () => widget.goTab(2)),
    if (today.isEmpty) _Nothing(t('No interviews today.')) else for (final i in today) InterviewCard(company: company, interview: i),
    SectionTitle(
      fresh.isEmpty ? t('New applicants') : '${t('New applicants')} ($freshTotal)',
      action: fresh.isEmpty ? null : t('See all'),
      onAction: () => _open(ApplicantsScreen(company: company, title: t('New applicants'), onlyNew: true)),
    ),
    if (fresh.isEmpty) _Nothing(t('You have seen every applicant.')) else for (final a in fresh) ApplicantCard(company: company, applicant: a),
  ];

  Widget _header(double top) {
    final st = context.watch<AppState>();
    final many = (st.companies?.length ?? 0) > 1;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2F5BEA), Color(0xFF4C7DF6), Color(0xFFB9CCFB), XC.bg],
          stops: [0, 0.45, 0.82, 1],
        ),
      ),
      padding: EdgeInsets.fromLTRB(16, top + 10, 16, 44),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: many ? () => showCompanyPicker(context) : null,
              child: Row(
                children: [
                  CompanyLogo(company: company.brand, size: 46),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${t('Hello,')} ${st.me?.displayName ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 12.5),
                        ),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                company.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
                              ),
                            ),
                            if (many) const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          LiquidGlassLayer(
            settings: Glass.clearSettings(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GlassIconButton(icon: Icons.qr_code_scanner_rounded, tooltip: t('Scan QR code'), onTap: () => _open(const ScanScreen())),
                const SizedBox(width: 10),
                ValueListenableBuilder<int>(
                  valueListenable: unreadNotifications,
                  builder: (_, unread, _) => GlassIconButton(
                    icon: unread > 0 ? Icons.notifications_rounded : Icons.notifications_none_rounded,
                    tooltip: t('Notifications'),
                    badge: unread,
                    onTap: () => _open(const NotificationsScreen()),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.label, this.value, this.onTap);
  final IconData icon;
  final String label;
  final int value;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Expanded(
    child: ECard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: XC.primary),
          const SizedBox(height: 8),
          Text('$value', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.1)),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tSmall),
        ],
      ),
    ),
  );
}

class _Nothing extends StatelessWidget {
  const _Nothing(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => ECard(child: Text(text, style: tSub));
}
