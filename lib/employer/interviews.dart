import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../screens/my_profile.dart' show confirm;
import '../theme.dart';
import '../widgets.dart';
import 'ai_report.dart';
import 'applicant.dart';
import 'employer_api.dart';
import 'parts.dart';

/// Interviews tab: upcoming and past ones with people, and AI interview results.
class InterviewsTab extends StatefulWidget {
  const InterviewsTab({super.key, required this.company});
  final EmployerCompany company;
  @override
  State<InterviewsTab> createState() => _InterviewsTabState();
}

class _InterviewsTabState extends State<InterviewsTab> with EmployerData {
  int view = 0;
  List<Interview> upcoming = const [], past = const [];
  List<AiResult> ai = const [];
  bool moreAi = false, loadingAi = false;

  @override
  Future<VoidCallback> fetch() async {
    final org = widget.company.id, now = DateTime.now(), today = dayOf(now);
    final (list, results) = await (
      api.interviews(
        org,
        from: DateTime(today.year, today.month, today.day - 60),
        to: DateTime(today.year, today.month, today.day + 90),
      ),
      api.aiInterviews(org, limit: ai.length.clamp(25, 100)),
    ).wait;
    // Today's stay under Upcoming all day, unless done or cancelled.
    bool isPast(Interview i) => i.at == null || i.at!.isBefore(today) || (i.status != 'scheduled' && i.at!.isBefore(now));
    return () {
      upcoming = list.where((i) => !isPast(i)).toList();
      past = list.where(isPast).toList().reversed.toList();
      ai = results.items;
      moreAi = results.hasMore;
    };
  }

  Future<void> _more() async {
    if (view != 2 || !moreAi || loadingAi) return;
    loadingAi = true;
    final before = ai;
    try {
      final page = await api.aiInterviews(widget.company.id, offset: before.length);
      if (!mounted || !identical(before, ai)) return;
      setState(() {
        ai = [...before, ...page.items];
        moreAi = page.hasMore;
      });
    } catch (_) {
      // Scrolling again retries.
    } finally {
      loadingAi = false;
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        child: Text(t('Interviews'), style: tTitle),
      ),
      PickRow(
        children: [
          for (final (i, label) in [t('Upcoming'), t('Past'), t('AI results')].indexed)
            Pick(label: label, selected: view == i, onTap: () => setState(() => view = i)),
        ],
      ),
      const SizedBox(height: 6),
      Expanded(
        child: whenLoaded(
          () => RefreshIndicator(
            onRefresh: load,
            child: NotificationListener<ScrollNotification>(
              onNotification: (s) {
                if (s.metrics.axis == Axis.vertical && s.metrics.extentAfter < 400) _more();
                return false;
              },
              child: ListView(key: ValueKey(view), padding: const EdgeInsets.fromLTRB(16, 0, 16, 130), children: _rows()),
            ),
          ),
        ),
      ),
    ],
  );

  List<Widget> _rows() {
    if (view == 2) {
      if (ai.isEmpty) return [EmptyState(icon: Icons.smart_toy_outlined, title: t('No AI interviews yet'), body: t('Send AI interviews from the website. Results show here.'))];
      return [const SizedBox(height: 8), for (final r in ai) _AiRow(widget.company, r)];
    }
    final list = view == 0 ? upcoming : past;
    if (list.isEmpty) {
      return [
        EmptyState(
          icon: Icons.event_outlined,
          title: view == 0 ? t('No upcoming interviews') : t('No past interviews'),
          body: view == 0 && widget.company.canSchedule ? t('Open a candidate to schedule one.') : null,
        ),
      ];
    }
    final rows = <Widget>[];
    DateTime? day;
    for (final i in list) {
      final d = i.at == null ? null : dayOf(i.at!);
      if (d != null && d != day) rows.add(SectionTitle(dayLabel(d)));
      day = d;
      rows.add(InterviewCard(company: widget.company, interview: i));
    }
    return rows;
  }
}

/// One interview; opens its details (or the report, for an AI interview).
class InterviewCard extends StatelessWidget {
  const InterviewCard({super.key, required this.company, required this.interview, this.showCandidate = true});
  final EmployerCompany company;
  final Interview interview;

  /// False inside the candidate's own page.
  final bool showCandidate;

  @override
  Widget build(BuildContext context) {
    final i = interview;
    final time = i.at == null
        ? ''
        : showCandidate
        ? clock(i.at!)
        : dayTime(i.at!);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ECard(
        padding: const EdgeInsets.all(14),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => i.ai ? AiReportScreen(company: company, id: i.id) : InterviewScreen(company: company, interview: i, fromCandidate: !showCandidate),
          ),
        ),
        child: Row(
          children: [
            Icon(
              i.ai
                  ? Icons.smart_toy_outlined
                  : i.meetingUrl != null
                  ? Icons.videocam_outlined
                  : Icons.place_outlined,
              color: XC.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    i.ai
                        ? t('AI interview')
                        : showCandidate
                        ? i.candidate
                        : time,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  if (!i.ai)
                    Text(
                      showCandidate ? [time, i.job].join(' · ') : i.location ?? t('Online'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tSub,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            interviewTag(i.status),
          ],
        ),
      ),
    );
  }
}

Widget interviewTag(String status) => switch (status) {
  'completed' => Tag(t('Done'), fg: const Color(0xFF15803D), bg: const Color(0xFFE8F7EE)),
  'cancelled' => Tag(t('Cancelled'), fg: XC.ink2),
  'expired' => Tag(t('Expired'), fg: XC.ink2),
  'invited' => Tag(t('Invited'), fg: XC.orange, bg: XC.orangeSoft),
  'in_progress' => Tag(t('In progress'), fg: XC.orange, bg: XC.orangeSoft),
  _ => Tag(t('Scheduled'), fg: const Color(0xFF4338CA), bg: const Color(0xFFEEF2FF)),
};

class _AiRow extends StatelessWidget {
  const _AiRow(this.company, this.r);
  final EmployerCompany company;
  final AiResult r;
  @override
  Widget build(BuildContext context) {
    final p = r.percent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ECard(
        padding: const EdgeInsets.all(14),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AiReportScreen(company: company, id: r.id))),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.candidate, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  Text(r.job, maxLines: 1, overflow: TextOverflow.ellipsis, style: tSub),
                  const SizedBox(height: 6),
                  Row(
                    spacing: 8,
                    children: [
                      interviewTag(r.status),
                      if (r.decision != null) Flexible(child: Text(aiDecisionLabel(r.decision!), maxLines: 1, overflow: TextOverflow.ellipsis, style: tSmall)),
                    ],
                  ),
                ],
              ),
            ),
            if (p != null)
              Text(
                '$p%',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: scoreColors(p).$1),
              ),
          ],
        ),
      ),
    );
  }
}

/// One interview with people: join, find the place, give feedback, mark done or cancel.
class InterviewScreen extends StatefulWidget {
  const InterviewScreen({super.key, required this.company, required this.interview, this.fromCandidate = false});
  final EmployerCompany company;
  final Interview interview;
  final bool fromCandidate;
  @override
  State<InterviewScreen> createState() => _InterviewScreenState();
}

class _InterviewScreenState extends State<InterviewScreen> with EmployerData {
  late Interview interview = widget.interview;
  List<StaffMember> members = const [];
  bool busy = false;

  String get org => widget.company.id;
  String? get _me => context.read<AppState>().me?.id;

  @override
  Future<VoidCallback> fetch() async {
    // Feedback is only in the full application. A panel member from another department may not open it.
    Interview? full;
    try {
      full = (await api.application(org, interview.applicationId)).interviews.where((i) => i.id == interview.id).firstOrNull;
    } on Object catch (_) {}
    final people = await api.members(org);
    return () {
      interview = full ?? interview;
      members = people;
    };
  }

  Future<void> _do(Future<void> Function() f, String done) async {
    setState(() => busy = true);
    await change(f, done);
    if (mounted) setState(() => busy = false);
  }

  Future<void> _cancel() async {
    if (await confirm(context, t('Cancel this interview? Please tell the candidate yourself.'), t('Cancel interview')) != true || !mounted) return;
    await _do(() => api.setInterviewStatus(org, interview.id, 'cancelled'), t('Interview cancelled.'));
  }

  Future<void> _feedback() async {
    final mine = interview.feedback.where((f) => f.reviewerId == _me).firstOrNull;
    final f = await Navigator.of(context).push<({int rating, String recommendation, String comments})>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => FeedbackScreen(candidate: interview.candidate, mine: mine)),
    );
    if (f == null || !mounted) return;
    await _do(
      () => api.giveFeedback(org, interview.id, rating: f.rating, recommendation: f.recommendation, comments: f.comments),
      t('Feedback saved.'),
    );
  }

  String _name(String id) => members.where((m) => m.id == id).firstOrNull?.name ?? t('Team member');

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: plainBar(t('Interview')),
    body: whenLoaded(() {
      final i = interview;
      final mine = i.feedback.any((f) => f.reviewerId == _me);
      final panel = [for (final id in (i.j['panel'] as List? ?? const [])) _name('$id')];
      return RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            ECard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(i.candidate, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      ),
                      interviewTag(i.status),
                    ],
                  ),
                  Text(i.job, style: tSub),
                  const SizedBox(height: 14),
                  if (i.at != null) _Line(Icons.schedule_rounded, '${dayTime(i.at!)} · ${t('{n} min', {'n': i.minutes})}'),
                  if (i.location != null) _Line(Icons.place_outlined, i.location!),
                  if (i.meetingUrl != null) _Line(Icons.link_rounded, i.meetingUrl!),
                  if (panel.isNotEmpty) _Line(Icons.people_outline_rounded, panel.join(', ')),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (i.status == 'scheduled' && i.meetingUrl != null) ...[
              PrimaryButton(label: t('Join the meeting'), icon: Icons.videocam_outlined, onPressed: () => openUrl(context, i.meetingUrl!)),
              const SizedBox(height: 10),
            ],
            if (i.status == 'scheduled' && i.location != null) ...[
              _Wide(
                Icons.map_outlined,
                t('Open in Maps'),
                () => openUrl(context, Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': i.location!}).toString()),
              ),
              const SizedBox(height: 10),
            ],
            if (!widget.fromCandidate) ...[
              _Wide(
                Icons.person_outline_rounded,
                t('See the candidate'),
                () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ApplicantScreen(company: widget.company, id: i.applicationId)),
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (i.status != 'cancelled')
              _Wide(Icons.rate_review_outlined, mine ? t('Change my feedback') : t('Give feedback'), busy ? null : _feedback),
            if (i.status == 'scheduled' && widget.company.canSchedule) ...[
              const SizedBox(height: 10),
              Row(
                spacing: 10,
                children: [
                  Expanded(child: _Wide(Icons.close_rounded, t('Cancel interview'), busy ? null : _cancel, color: XC.red)),
                  Expanded(
                    child: _Wide(
                      Icons.check_rounded,
                      t('Mark as done'),
                      busy ? null : () => _do(() => api.setInterviewStatus(org, i.id, 'completed'), t('Marked as done.')),
                      color: XC.green,
                    ),
                  ),
                ],
              ),
            ],
            if (i.feedback.isNotEmpty) ...[
              SectionTitle(t('Feedback')),
              for (final f in i.feedback)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ECard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(_name(f.reviewerId), style: const TextStyle(fontWeight: FontWeight.w600))),
                            Stars(f.rating),
                          ],
                        ),
                        Text(recommendationLabel(f.recommendation), style: tSub),
                        if (f.comments != null) ...[const SizedBox(height: 6), Text(f.comments!, style: const TextStyle(height: 1.45))],
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      );
    }),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: XC.ink3),
        const SizedBox(width: 10),
        Expanded(child: SelectableText(text, style: const TextStyle(fontSize: 14))),
      ],
    ),
  );
}

class _Wide extends StatelessWidget {
  const _Wide(this.icon, this.label, this.onTap, {this.color = XC.ink});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 50,
    child: OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        backgroundColor: Colors.white,
        side: const BorderSide(color: XC.line),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 19),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    ),
  );
}

class Stars extends StatelessWidget {
  const Stars(this.value, {super.key, this.size = 18, this.onTap});
  final int value;
  final double size;
  final ValueChanged<int>? onTap;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var n = 1; n <= 5; n++)
        onTap == null
            ? Icon(n <= value ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: XC.gold)
            : IconButton(
                tooltip: '$n / 5',
                onPressed: () => onTap!(n),
                icon: Icon(n <= value ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: XC.gold),
              ),
    ],
  );
}

String recommendationLabel(String r) => switch (r) {
  'strong_yes' => t('Definitely hire'),
  'yes' => t('Hire'),
  'no' => t('Don’t hire'),
  _ => t('Definitely don’t hire'),
};

/// Rating, recommendation and comments. Pops with them; the caller saves.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key, required this.candidate, this.mine});
  final String candidate;

  /// What this person wrote before.
  final InterviewFeedback? mine;
  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  late int rating = widget.mine?.rating ?? 0;
  late String? recommendation = widget.mine?.recommendation;
  late final _comments = TextEditingController(text: widget.mine?.comments);

  @override
  void dispose() {
    _comments.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: plainBar(t('Feedback')),
    body: ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Text(t('How was {name}?', {'name': widget.candidate}), textAlign: TextAlign.center, style: tH2),
        const SizedBox(height: 10),
        Center(child: Stars(rating, size: 38, onTap: (n) => setState(() => rating = n))),
        SectionTitle(t('Your recommendation')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final r in const ['strong_yes', 'yes', 'no', 'strong_no'])
              Pick(label: recommendationLabel(r), selected: recommendation == r, onTap: () => setState(() => recommendation = r)),
          ],
        ),
        SectionTitle(t('Comments')),
        TextField(
          controller: _comments,
          minLines: 4,
          maxLines: 10,
          maxLength: 10000,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: t('What went well, what did not (optional)'), counterText: ''),
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: t('Save feedback'),
          onPressed: rating == 0 || recommendation == null
              ? null
              : () => Navigator.pop(context, (rating: rating, recommendation: recommendation!, comments: _comments.text.trim())),
        ),
      ],
    ),
  );
}
