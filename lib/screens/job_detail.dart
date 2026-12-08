import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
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
    context
        .read<AppState>()
        .api
        .job(job.id)
        .then((j) {
          if (mounted) setState(() => job = j);
        })
        .catchError((_) {})
        .whenComplete(() {
          if (mounted) setState(() => loading = false);
        });
  }

  String get _url => '$apiBase/jobs/${job.id}';

  @override
  Widget build(BuildContext context) {
    final saved = context.watch<AppState>().isSaved(job.id);
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: XC.bg,
      extendBody: true,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(16, top + 70, 16, 140),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: XC.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CompanyLogo(company: job.company, size: 54),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => openCompany(context, job.company),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  job.company.name,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: XC.primary),
                                ),
                                if (job.company.verified)
                                  Row(
                                    children: [
                                      const Icon(Icons.verified_rounded, size: 15, color: XC.primary),
                                      const SizedBox(width: 4),
                                      Text(t('Verified employer'), style: tSmall),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (job.urgent) ...[Tag(t('URGENT HIRING'), fg: XC.red, bg: XC.redSoft), const SizedBox(height: 8)],
                    Text(job.title, style: tTitle),
                    const SizedBox(height: 14),
                    _fact(Icons.payments_outlined, t('Salary'), job.salary?.label ?? t('Negotiable')),
                    _fact(Icons.place_outlined, t('Location'), job.location ?? '—'),
                    _fact(Icons.work_outline_rounded, t('Job type'), employmentLabel(job.employmentType)),
                    if (job.closesAt != null) _fact(Icons.event_available_rounded, t('Apply by'), shortDate(job.closesAt!)),
                    if (job.publishedAt != null) _fact(Icons.schedule_rounded, t('Posted'), shortDate(job.publishedAt!)),
                  ],
                ),
              ),
              if (job.skills.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(t('Skills'), style: tH2),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final s in job.skills) Tag(s, bg: Colors.white, border: XC.line)],
                ),
              ],
              const SizedBox(height: 18),
              Text(t('About the job'), style: tH2),
              const SizedBox(height: 10),
              if (loading && job.description == null)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
                )
              else
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: XC.line),
                  ),
                  child: SelectableText(
                    job.description?.trim().isNotEmpty == true ? job.description!.trim() : t('No description yet.'),
                    style: const TextStyle(fontSize: 14.5, height: 1.6, color: XC.ink),
                  ),
                ),
            ],
          ),
          // Soft fade under the glass header.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: top + 64,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [XC.bg, XC.bg.withValues(alpha: 0.8), XC.bg.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
          // Floating glass header: back, title, share.
          Positioned(
            left: 12,
            right: 12,
            top: top + 6,
            child: LiquidGlassLayer(
              settings: LiquidGlassSettings.ios27RegularLight(),
              child: Row(
                children: [
                  LightGlassButton(icon: Icons.arrow_back_ios_new_rounded, tooltip: t('Back'), onTap: () => Navigator.of(context).maybePop()),
                  Expanded(
                    child: Text(t('Job details'), textAlign: TextAlign.center, style: tH2),
                  ),
                  LightGlassButton(
                    icon: Icons.ios_share_rounded,
                    tooltip: t('Share'),
                    onTap: () => SharePlus.instance.share(ShareParams(text: '${job.title} · ${job.company.name}\n$_url')),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      // Floating bar: glass heart and Apply, over a soft fade.
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [XC.bg.withValues(alpha: 0), XC.bg.withValues(alpha: 0.9), XC.bg],
            stops: const [0, 0.35, 1],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
            child: LiquidGlassLayer(
              settings: LiquidGlassSettings.ios27RegularLight(),
              child: Row(
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                    child: LightGlassButton(
                      key: ValueKey(saved),
                      size: 56,
                      icon: saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: saved ? XC.red : XC.ink2,
                      tooltip: t('Save'),
                      onTap: () => toggleSave(context, job.id),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PrimaryButton(label: t('Apply now'), icon: Icons.send_rounded, onPressed: () => openUrl(context, _url)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fact(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: XC.primarySoft, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 18, color: XC.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: tSmall),
              Text(value, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    ),
  );
}
