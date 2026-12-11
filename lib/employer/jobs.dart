import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../i18n.dart';
import '../screens/my_profile.dart' show confirm;
import '../theme.dart';
import '../widgets.dart';
import 'applicants.dart';
import 'employer_api.dart';
import 'job_create.dart';
import 'parts.dart';

/// Jobs tab: the company's job posts.
class JobsTab extends StatefulWidget {
  const JobsTab({super.key, required this.company});
  final EmployerCompany company;
  @override
  State<JobsTab> createState() => _JobsTabState();
}

class _JobsTabState extends State<JobsTab> with EmployerData {
  List<EmployerJob> jobs = const [];
  String show = 'open';

  Future<void> _create() async {
    final status = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => CreateJobScreen(company: widget.company)));
    if (mounted && status != null) setState(() => show = status);
  }

  @override
  Future<VoidCallback> fetch() async {
    final list = await api.employerJobs(widget.company.id);
    return () => jobs = list;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        child: Row(
          children: [
            Expanded(child: Text(t('Jobs'), style: tTitle)),
            if (widget.company.canManageJobs)
              FilledButton.icon(
                icon: const Icon(Icons.add_rounded),
                label: Text(t('Create job')),
                onPressed: _create,
              ),
          ],
        ),
      ),
      PickRow(
        children: [
          for (final (id, label) in [('open', t('Open')), ('closed', t('Closed')), ('draft', t('Drafts')), ('', t('All'))])
            Pick(
              label: '$label (${jobs.where((j) => id.isEmpty || j.status == id).length})',
              selected: show == id,
              onTap: () => setState(() => show = id),
            ),
        ],
      ),
      const SizedBox(height: 12),
      Expanded(
        child: whenLoaded(() {
          final list = jobs.where((j) => show.isEmpty || j.status == show).toList();
          return RefreshIndicator(
            onRefresh: load,
            child: ListView(
              key: ValueKey(show),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 130),
              children: [
                if (list.isEmpty) EmptyState(icon: Icons.work_outline_rounded, title: t('No jobs here'), body: widget.company.canManageJobs ? t('Create a job to start receiving applications.') : null),
                for (final j in list) _JobRow(widget.company, j),
              ],
            ),
          );
        }),
      ),
    ],
  );
}

Widget _statusTag(EmployerJob j) => j.expired
    ? Tag(t('Expired'), fg: XC.red, bg: XC.redSoft)
    : switch (j.status) {
        'open' => Tag(t('Open'), fg: const Color(0xFF15803D), bg: const Color(0xFFE8F7EE)),
        'draft' => Tag(t('Draft'), fg: XC.orange, bg: XC.orangeSoft),
        'paused' => Tag(t('Paused'), fg: XC.orange, bg: XC.orangeSoft),
        _ => Tag(t('Closed'), fg: XC.ink2),
      };

class _JobRow extends StatelessWidget {
  const _JobRow(this.company, this.job);
  final EmployerCompany company;
  final EmployerJob job;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: ECard(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => JobScreen(company: company, job: job))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(job.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 8),
              _statusTag(job),
            ],
          ),
          if (job.location != null) Text(job.location!, maxLines: 1, overflow: TextOverflow.ellipsis, style: tSub),
          const SizedBox(height: 8),
          Text(
            [
              t('{n} applicants', {'n': job.applicants}),
              t('{n} views', {'n': job.views}),
              if (job.status == 'open' && !job.expired && job.closesAt != null) t('Closes {date}', {'date': shortDate(job.closesAt!)}),
            ].join(' · '),
            style: tSmall,
          ),
        ],
      ),
    ),
  );
}

/// One job post: how it is doing, its applicants, share, open or close.
class JobScreen extends StatefulWidget {
  const JobScreen({super.key, required this.company, required this.job});
  final EmployerCompany company;
  final EmployerJob job;
  @override
  State<JobScreen> createState() => _JobScreenState();
}

class _JobScreenState extends State<JobScreen> with EmployerData {
  late EmployerJob job = widget.job;
  bool busy = false;

  @override
  Future<VoidCallback> fetch() async {
    // Only the list has the applicant counts per step.
    final fresh = (await api.employerJobs(widget.company.id)).where((j) => j.id == job.id).firstOrNull;
    if (fresh == null) throw ApiException(t('This job is no longer available.'));
    return () => job = fresh;
  }

  Future<void> _setOpen(bool open) async {
    if (!open && await confirm(context, t('Close this job? It stops taking applications.'), t('Close job')) != true) return;
    if (!mounted) return;
    setState(() => busy = true);
    await change(() => api.setJobOpen(widget.company.id, job.id, open), open ? t('The job is open.') : t('The job is closed.'));
    if (mounted) setState(() => busy = false);
  }

  void _website() => openUrl(context, '$apiBase/dashboard/jobs/${job.id}/edit');

  void _share() {
    final box = context.findRenderObject() as RenderBox?;
    SharePlus.instance.share(
      ShareParams(text: '${job.title} – ${widget.company.name}\n$apiBase/jobs/${job.id}', sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: plainBar(
      t('Job'),
      actions: [if (job.status == 'open' && !job.expired) IconButton(tooltip: t('Share'), icon: const Icon(Icons.ios_share_rounded), onPressed: _share)],
    ),
    body: whenLoaded(
      () => RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            ECard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(job.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                  Text([?job.location, employmentLabel(job.employmentType)].where((x) => x.isNotEmpty).join(' · '), style: tSub),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _statusTag(job),
                      if (job.closesAt != null)
                        Text(
                          job.expired ? t('Ended {date}', {'date': shortDate(job.closesAt!)}) : t('Closes {date}', {'date': shortDate(job.closesAt!)}),
                          style: tSmall,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            SectionTitle(t('Applicants')),
            ECard(
              child: Column(
                children: [
                  for (final (label, n) in [
                    (t('All applicants'), job.applicants),
                    (t('In review'), job.count('received') + job.count('in_review')),
                    (t('Interview stage'), job.count('interview')),
                    (t('Offer'), job.count('offer')),
                    (t('Hired'), job.count('hired')),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(child: Text(label)),
                          Text('$n', style: const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: t('See applicants'),
              icon: Icons.people_outline_rounded,
              onPressed: job.applicants == 0
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ApplicantsScreen(company: widget.company, title: job.title, jobId: job.id),
                      ),
                    ),
            ),
            if (widget.company.canManageJobs) ...[
              const SizedBox(height: 10),
              if (job.expired) ...[
                Text(t('To take applications again, choose a new closing date on the website.'), textAlign: TextAlign.center, style: tSub),
                const SizedBox(height: 10),
              ],
              SizedBox(
                height: 50,
                child: job.status == 'open'
                    ? OutlinedButton(
                        style: OutlinedButton.styleFrom(foregroundColor: XC.red),
                        onPressed: busy ? null : () => _setOpen(false),
                        child: Text(t('Close job')),
                      )
                    : OutlinedButton(
                        onPressed: busy ? null : () => _setOpen(true),
                        child: Text(job.status == 'draft' ? t('Publish job') : t('Open again')),
                      ),
              ),
              TextButton(onPressed: _website, child: Text(t('Edit on the website'))),
            ],
          ],
        ),
      ),
    ),
  );
}
