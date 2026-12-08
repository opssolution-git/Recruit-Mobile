import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../job_pager.dart';
import '../theme.dart';
import '../widgets.dart';
import 'job_detail.dart';

/// Job cards of a [JobPager] as slivers, with skeletons, empty and error states.
/// Loads the next page when the last card comes into view.
List<Widget> jobSlivers(BuildContext context, JobPager pager, {EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 16)}) {
  if (!pager.loaded && pager.jobs.isEmpty) {
    return [
      SliverPadding(
        padding: padding,
        sliver: SliverList.separated(itemCount: 3, separatorBuilder: (_, _) => const SizedBox(height: 12), itemBuilder: (_, _) => const JobCardSkeleton()),
      ),
    ];
  }
  if (pager.jobs.isEmpty) {
    return [
      SliverToBoxAdapter(
        child: pager.error != null
            ? EmptyState(
                icon: Icons.wifi_off_rounded,
                title: t('Couldn’t load jobs'),
                body: pager.error,
                action: OutlinedButton(onPressed: pager.refresh, child: Text(t('Try again'))),
              )
            : EmptyState(icon: Icons.search_off_rounded, title: t('No jobs found'), body: t('Try another word or clear the search.')),
      ),
    ];
  }
  // Guests see a short preview, then a card asking them to sign in.
  if (context.read<AppState>().me == null && (pager.jobs.length > kGuestJobs || pager.hasMore)) {
    return [
      SliverPadding(
        padding: padding,
        sliver: SliverList.separated(
          itemCount: kGuestJobs.clamp(0, pager.jobs.length) + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, i) => i < kGuestJobs && i < pager.jobs.length
              ? JobTile(job: pager.jobs[i])
              : GuestLockCard(title: t('See all {n} jobs', {'n': pager.total}), body: t('Sign in or create a free account to see every job and company.')),
        ),
      ),
    ];
  }
  return [
    SliverPadding(
      padding: padding,
      sliver: SliverList.separated(
        itemCount: pager.jobs.length + (pager.hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          if (i >= pager.jobs.length) {
            pager.more();
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
            );
          }
          return JobTile(job: pager.jobs[i]);
        },
      ),
    ),
  ];
}

/// [JobCard] wired to the saved hearts and the job page.
class JobTile extends StatelessWidget {
  const JobTile({super.key, required this.job});
  final Job job;
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return JobCard(
      job: job,
      saved: st.isSaved(job.id),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => JobDetailScreen(job: job))),
      onSave: () => toggleSave(context, job.id),
    );
  }
}

/// Heart: needs an account; guests are asked to sign in.
void toggleSave(BuildContext context, String jobId) {
  final st = context.read<AppState>();
  if (st.me == null) {
    askToSignIn(context, t('Sign in to save jobs and see them on any device.'));
    return;
  }
  guard(context, () => st.toggleSaved(jobId));
}

Future<void> askToSignIn(BuildContext context, String why) => showModalBottomSheet(
  context: context,
  backgroundColor: Colors.white,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
  builder: (c) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: XC.line, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 20),
          const Icon(Icons.lock_person_rounded, size: 44, color: XC.primary),
          const SizedBox(height: 12),
          Text(t('Sign in to continue'), textAlign: TextAlign.center, style: tH2),
          const SizedBox(height: 6),
          Text(why, textAlign: TextAlign.center, style: tSub),
          const SizedBox(height: 20),
          PrimaryButton(
            label: t('Sign in'),
            onPressed: () {
              Navigator.pop(c);
              Navigator.of(context).popUntil((r) => r.isFirst);
              context.read<AppState>().leaveGuest();
            },
          ),
        ],
      ),
    ),
  ),
);

/// How much a guest (not signed in) can see.
const kGuestJobs = 3, kGuestCompanies = 4;

/// "Sign in to see all": shown after the guest preview of jobs or companies.
class GuestLockCard extends StatelessWidget {
  const GuestLockCard({super.key, required this.title, required this.body});
  final String title, body;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE3F1FD), Color(0xFFC9E3F9)]),
      border: Border.all(color: Colors.white, width: 1.5),
      boxShadow: [BoxShadow(color: kSky.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 6))],
    ),
    child: Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: const Icon(Icons.lock_open_rounded, color: kSky, size: 28),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: XC.ink),
        ),
        const SizedBox(height: 4),
        Text(body, textAlign: TextAlign.center, style: tSub),
        const SizedBox(height: 16),
        PrimaryButton(
          label: t('Sign in'),
          icon: Icons.login_rounded,
          onPressed: () {
            Navigator.of(context).popUntil((r) => r.isFirst);
            context.read<AppState>().leaveGuest();
          },
        ),
      ],
    ),
  );
}
