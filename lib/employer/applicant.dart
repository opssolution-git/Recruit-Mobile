import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../candidate.dart' show CvFile;
import '../i18n.dart';
import '../screens/cv_viewer.dart';
import '../screens/my_profile.dart' show confirm;
import '../theme.dart';
import '../widgets.dart';
import 'employer_api.dart';
import 'interviews.dart';
import 'parts.dart';
import 'schedule.dart';

/// One application: the person, their CV, where they are in hiring, and what to do next.
/// Opening it marks the applicant as seen.
class ApplicantScreen extends StatefulWidget {
  const ApplicantScreen({super.key, required this.company, required this.id});
  final EmployerCompany company;
  final String id;
  @override
  State<ApplicantScreen> createState() => _ApplicantScreenState();
}

class _ApplicantScreenState extends State<ApplicantScreen> with EmployerData {
  late ApplicationDetail app;
  List<Stage> stages = const [];
  bool busy = false;

  String get org => widget.company.id;

  @override
  void initState() {
    super.initState();
    _appState = context.read<AppState>();
  }

  late final AppState _appState;

  @override
  void dispose() {
    // The lists behind still show the "not seen" dot: refresh them once this page is gone.
    if (loaded) WidgetsBinding.instance.addPostFrameCallback((_) => _appState.employerChanges.value++);
    super.dispose();
  }

  @override
  Future<VoidCallback> fetch() async {
    final (a, s) = await (api.application(org, widget.id), stages.isEmpty ? api.stages(org) : Future.value(stages)).wait;
    return () {
      app = a;
      stages = s;
    };
  }

  Stage? get stage => stages.where((s) => s.id == app.stageId).firstOrNull;

  Future<void> _do(Future<void> Function() f, String done) async {
    if (busy) return;
    setState(() => busy = true);
    await change(f, done);
    if (mounted) setState(() => busy = false);
  }

  Future<void> _move() async {
    final to = await showAppSheet<Stage>(
      context,
      builder: (c) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.65),
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(t('Move to'), textAlign: TextAlign.center, style: tH2),
            const SizedBox(height: 8),
            for (final s in stages)
              ListTile(
                leading: Icon(Icons.circle, size: 12, color: statusColors(s.status).$1),
                title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: s.id == app.stageId ? const Icon(Icons.check_rounded, color: XC.primary) : null,
                onTap: () => Navigator.pop(c, s),
              ),
          ],
        ),
      ),
    );
    if (to == null || to.id == app.stageId || !mounted) return;
    if (to.closes && !await _sure(to)) return;
    await _do(() => api.moveApplicant(org, app.id, to.id), t('Moved to {stage}.', {'stage': to.name}));
  }

  Future<bool> _sure(Stage to) async =>
      await confirm(context, t('Move {name} to {stage}? The candidate may be told.', {'name': app.name, 'stage': to.name}), to.name) == true && mounted;

  Future<void> _reject() async {
    final to = stages.where((s) => s.status == 'not_selected').firstOrNull;
    if (to == null || !await _sure(to)) return;
    await _do(() => api.moveApplicant(org, app.id, to.id), t('Moved to {stage}.', {'stage': to.name}));
  }

  Future<void> _review(bool ok) async {
    final note = await askText(
      context,
      title: ok ? t('OK for the next step?') : t('Not a fit?'),
      hint: t('Note for HR (optional)'),
      action: ok ? t('OK') : t('Not a fit'),
      optional: true,
      danger: !ok,
    );
    if (note == null || !mounted) return;
    await _do(() => api.reviewApplicant(org, app.id, ok: ok, note: note), t('Your review was sent to HR.'));
  }

  Future<void> _note() async {
    final body = await askText(context, title: t('Add a note'), hint: t('Only your team can see notes.'), action: t('Add'));
    if (body == null || !mounted) return;
    await _do(() => api.addNote(org, app.id, body), t('Note added.'));
  }

  Future<void> _deleteNote(StaffNote n) async {
    if (await confirm(context, t('Delete this note?'), t('Delete')) != true || !mounted) return;
    await _do(() => api.deleteNote(org, app.id, n.id), t('Note deleted.'));
  }

  void _cv() {
    final cv = app.cv!;
    CvViewer.open(context, CvFile.fromJson(cv), load: () => api.getBytes('/employers/$org/applications/${app.id}/cv'));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: plainBar(
      t('Candidate'),
      actions: [
        IconButton(
          tooltip: t('Open on the website'),
          icon: const Icon(Icons.public_rounded),
          onPressed: () => openUrl(context, '$apiBase/dashboard/candidates/${widget.id}'),
        ),
      ],
    ),
    body: whenLoaded(
      () => RefreshIndicator(
        onRefresh: load,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: _content()),
      ),
    ),
    bottomNavigationBar: loaded && app.canManage ? _actions() : null,
  );

  Widget _actions() => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: XC.line)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          spacing: 10,
          children: [
            if (stage?.closes != true)
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: XC.red,
                      side: const BorderSide(color: XC.line),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: busy ? null : _reject,
                    child: Text(t('Reject'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
            Expanded(
              flex: 2,
              child: PrimaryButton(label: t('Move to…'), busy: busy, onPressed: _move),
            ),
          ],
        ),
      ),
    ),
  );

  List<Widget> _content() {
    final s = stage;
    final photo = app.photoUrl;
    return [
      ECard(
        child: Column(
          children: [
            photo == null
                ? Avatar(
                    me: Me(id: '', email: app.name.isEmpty ? '?' : app.name, name: app.name),
                    size: 76,
                  )
                : CircleAvatar(radius: 38, backgroundImage: MemoryImage(base64Decode(photo.substring(photo.indexOf(',') + 1)))),
            const SizedBox(height: 10),
            Text(
              app.name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            if (app.headline != null) Text(app.headline!, textAlign: TextAlign.center, style: tSub),
            const SizedBox(height: 6),
            Text(
              [app.jobTitle, if (app.appliedAt != null) t('Applied {date}', {'date': dayLabel(app.appliedAt!)})].join(' · '),
              textAlign: TextAlign.center,
              style: tSmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                if (s != null) Tag(s.name, fg: statusColors(s.status).$1, bg: statusColors(s.status).$2),
                if (app.doNotHire) Tag(t('Do not hire'), fg: XC.red, bg: XC.redSoft),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              spacing: 8,
              children: [
                _Quick(
                  Icons.call_outlined,
                  t('Call'),
                  app.phone == null ? null : () => openUrl(context, Uri(scheme: 'tel', path: app.phone!.replaceAll(RegExp(r'[^\d+]'), '')).toString()),
                ),
                _Quick(Icons.mail_outline_rounded, t('Email'), app.email == null ? null : () => openUrl(context, Uri(scheme: 'mailto', path: app.email).toString())),
                _Quick(Icons.description_outlined, t('CV'), app.cv == null ? null : _cv),
                if (app.canSchedule)
                  _Quick(
                    Icons.event_outlined,
                    t('Interview'),
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ScheduleScreen(company: widget.company, app: app))),
                  ),
              ],
            ),
          ],
        ),
      ),
      ..._reviewCard(),
      ..._match(),
      if (app.interviews.isNotEmpty) ...[
        SectionTitle(t('Interviews')),
        for (final i in app.interviews) InterviewCard(company: widget.company, interview: i, showCandidate: false),
      ],
      if (app.offers.isNotEmpty) ...[SectionTitle(t('Offers')), for (final o in app.offers) _offer(o)],
      if (app.canNote) ..._notes(),
      ..._profile(),
    ];
  }

  List<Widget> _reviewCard() {
    final r = app.review;
    if (!r.required && r.decision == null) return const [];
    final mayReview = widget.company.canReview;
    return [
      SectionTitle(t('Manager review')),
      ECard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (r.decision == null)
              Text(mayReview ? t('HR asks: is this person OK for the next step?') : t('Waiting for the hiring manager.'), style: tSub)
            else ...[
              Row(
                children: [
                  Icon(
                    r.decision == 'approved' ? Icons.thumb_up_alt_rounded : Icons.thumb_down_alt_rounded,
                    size: 18,
                    color: r.decision == 'approved' ? XC.green : XC.red,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      [r.decision == 'approved' ? t('OK') : t('Not a fit'), ?r.by].join(' · '),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              if (r.note != null) ...[const SizedBox(height: 6), Text(r.note!, style: tSub)],
            ],
            if (mayReview) ...[
              const SizedBox(height: 12),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : () => _review(false),
                      icon: const Icon(Icons.thumb_down_alt_outlined, size: 18),
                      label: Text(t('Not a fit')),
                      style: OutlinedButton.styleFrom(foregroundColor: XC.red),
                    ),
                  ),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: busy ? null : () => _review(true),
                      icon: const Icon(Icons.thumb_up_alt_outlined, size: 18),
                      label: Text(t('OK')),
                      style: FilledButton.styleFrom(backgroundColor: XC.green),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ];
  }

  List<Widget> _match() {
    final m = app.aiMatch;
    if (m == null) return const [];
    final total = (m['total'] as num?)?.round() ?? 0;
    final (fg, bg) = scoreColors(total);
    Widget points(String title, Object? list, IconData icon, Color color) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in (list as List? ?? const []))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 17, color: color, semanticLabel: title),
                const SizedBox(width: 8),
                Expanded(child: Text('$p', style: const TextStyle(fontSize: 13.5, height: 1.4))),
              ],
            ),
          ),
      ],
    );
    return [
      SectionTitle(t('AI match')),
      ECard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    '$total%',
                    style: TextStyle(color: fg, fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text('${m['summary'] ?? ''}', style: tSub)),
              ],
            ),
            const SizedBox(height: 4),
            points(t('Strengths'), m['strengths'], Icons.add_circle_outline_rounded, XC.green),
            points(t('Gaps'), m['gaps'], Icons.remove_circle_outline_rounded, XC.orange),
            const SizedBox(height: 10),
            Text(t('AI advice only. A person always decides.'), style: tSmall),
          ],
        ),
      ),
    ];
  }

  Widget _offer(Offer o) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: ECard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(o.position, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text([if (o.salary.isNotEmpty) o.salary, ?o.startDate].join(' · '), style: tSub),
              ],
            ),
          ),
          Tag(switch (o.status) {
            'pending_approval' => t('Waiting for approval'),
            'approved' => t('Approved'),
            'rejected' => t('Rejected'),
            'sent' => t('Sent'),
            'accepted' => t('Accepted'),
            'declined' => t('Declined'),
            'draft' => t('Draft'),
            _ => t('Withdrawn'),
          }),
        ],
      ),
    ),
  );

  List<Widget> _notes() => [
    SectionTitle(t('Team notes'), action: t('Add'), onAction: busy ? null : _note),
    if (app.notes.isEmpty)
      ECard(child: Text(t('Only your team can see notes.'), style: tSub))
    else
      for (final n in app.notes)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ECard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(n.body, style: const TextStyle(fontSize: 14, height: 1.45)),
                      const SizedBox(height: 6),
                      Text([n.author, if (n.createdAt != null) dayTime(n.createdAt!)].join(' · '), style: tSmall),
                    ],
                  ),
                ),
                if (n.canEdit)
                  IconButton(
                    tooltip: t('Delete'),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.delete_outline_rounded, size: 20, color: XC.ink3),
                    onPressed: busy ? null : () => _deleteNote(n),
                  ),
              ],
            ),
          ),
        ),
  ];

  List<Widget> _profile() {
    String years(Map<String, dynamic> e) {
      String short(Object? d) => d is String && d.length >= 7 ? '${tMonth(int.parse(d.substring(5, 7)))} ${d.substring(0, 4)}' : '';
      final from = short(e['startDate']), to = e['isCurrent'] == true ? t('Now') : short(e['endDate']);
      return [from, to].where((x) => x.isNotEmpty).join(' – ');
    }

    Widget entry(String title, List<Object?> lines, [String? text]) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
          Text(lines.where((x) => x != null && '$x'.isNotEmpty).join(' · '), style: tSmall),
          if (text != null && text.trim().isNotEmpty) ...[const SizedBox(height: 4), Text(text.trim(), style: tSub)],
        ],
      ),
    );

    final facts = [
      (Icons.mail_outline_rounded, app.email),
      (Icons.call_outlined, app.phone),
      (Icons.place_outlined, app.location),
      (Icons.payments_outlined, app.expectedSalary == null ? null : t('Expects {salary}', {'salary': app.expectedSalary})),
      (Icons.schedule_rounded, app.noticeDays == null ? null : t('Notice period: {n} days', {'n': app.noticeDays})),
    ].where((f) => f.$2 != null);

    return [
      SectionTitle(t('Profile')),
      ECard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (icon, text) in facts)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Icon(icon, size: 18, color: XC.ink3),
                    const SizedBox(width: 10),
                    Expanded(child: SelectableText(text!, style: const TextStyle(fontSize: 14))),
                  ],
                ),
              ),
            if (app.summary != null) ...[const SizedBox(height: 4), Text(app.summary!, style: tSub)],
            if (app.skills.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final s in app.skills) SkillChip(s, small: true)]),
            ],
          ],
        ),
      ),
      if (app.answers.isNotEmpty) ...[
        SectionTitle(t('Their answers')),
        ECard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (:question, :answer) in app.answers)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(question, style: tSmall),
                      Text(answer, style: const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
      if (app.experiences.isNotEmpty) ...[
        SectionTitle(t('Experience')),
        ECard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final e in app.experiences) entry('${e['title'] ?? ''}', [e['company'], years(e)], e['description'] as String?)],
          ),
        ),
      ],
      if (app.educations.isNotEmpty) ...[
        SectionTitle(t('Education')),
        ECard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final e in app.educations) entry('${e['school'] ?? ''}', [e['degree'], e['fieldOfStudy'], years(e)]),
            ],
          ),
        ),
      ],
    ];
  }
}

/// Round shortcut under the name; greyed out when [onTap] is null.
class _Quick extends StatelessWidget {
  const _Quick(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      button: true,
      enabled: onTap != null,
      child: Opacity(
        opacity: onTap == null ? 0.35 : 1,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: const BoxDecoration(color: XC.primarySoft, shape: BoxShape.circle),
                  child: Icon(icon, size: 21, color: XC.primary),
                ),
                const SizedBox(height: 4),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
