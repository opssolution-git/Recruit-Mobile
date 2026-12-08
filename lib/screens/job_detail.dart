import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'companies.dart';
import 'job_list.dart';

/// One job: facts, skills and description, with Save and Apply.
class JobDetailScreen extends StatefulWidget {
  const JobDetailScreen({super.key, required this.job});
  final Job job;
  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  late Job job = widget.job;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    context.read<AppState>().api.job(job.id).then((j) {
      if (mounted) setState(() => job = j);
    }).catchError((_) {}).whenComplete(() {
      if (mounted) setState(() => loading = false);
    });
  }

  String get _url => '$apiBase/jobs/${job.id}';

  @override
  Widget build(BuildContext context) {
    final saved = context.watch<AppState>().isSaved(job.id);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: XC.bg,
        surfaceTintColor: Colors.transparent,
        title: Text(t('Job details'), style: tH2),
        actions: [
          IconButton(
            tooltip: t('Share'),
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: () => SharePlus.instance.share(ShareParams(text: '${job.title} · ${job.company.name}\n$_url')),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 120), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: XC.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CompanyLogo(company: job.company, size: 54),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => openCompany(context, job.company),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(job.company.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: XC.primary)),
                    if (job.company.verified)
                      Row(children: [
                        const Icon(Icons.verified_rounded, size: 15, color: XC.primary),
                        const SizedBox(width: 4),
                        Text(t('Verified employer'), style: tSmall),
                      ]),
                  ]),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            if (job.urgent) ...[Tag(t('URGENT HIRING'), fg: XC.red, bg: XC.redSoft), const SizedBox(height: 8)],
            Text(job.title, style: tTitle),
            const SizedBox(height: 14),
            _fact(Icons.payments_outlined, t('Salary'), job.salary?.label ?? t('Negotiable')),
            _fact(Icons.place_outlined, t('Location'), job.location ?? '—'),
            _fact(Icons.work_outline_rounded, t('Job type'), employmentLabel(job.employmentType)),
            if (job.closesAt != null) _fact(Icons.event_available_rounded, t('Apply by'), shortDate(job.closesAt!)),
            if (job.publishedAt != null) _fact(Icons.schedule_rounded, t('Posted'), shortDate(job.publishedAt!)),
          ]),
        ),
        if (job.skills.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(t('Skills'), style: tH2),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final s in job.skills) Tag(s, bg: Colors.white, border: XC.line)]),
        ],
        const SizedBox(height: 18),
        Text(t('About the job'), style: tH2),
        const SizedBox(height: 10),
        if (loading && job.description == null)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)))
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: XC.line)),
            child: SelectableText(job.description?.trim().isNotEmpty == true ? job.description!.trim() : t('No description yet.'),
                style: const TextStyle(fontSize: 14.5, height: 1.6, color: XC.ink)),
          ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: XC.line))),
          child: Row(children: [
            SizedBox(
              width: 54,
              height: 54,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
                onPressed: () => toggleSave(context, job.id),
                child: Icon(saved ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: saved ? XC.red : XC.ink2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: PrimaryButton(label: t('Apply now'), icon: Icons.send_rounded, onPressed: () => openUrl(context, _url))),
          ]),
        ),
      ),
    );
  }

  Widget _fact(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: XC.primarySoft, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: XC.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: tSmall),
              Text(value, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
      );
}
