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
          itemBuilder: (context, i) {
            final shown = kGuestJobs.clamp(0, pager.jobs.length);
            if (i < shown) {
              final tile = JobTile(job: pager.jobs[i]);
              return i == shown - 1 ? GuestFade(child: tile) : tile;
            }
            return GuestLockCard(title: t('{n} more jobs', {'n': pager.total - shown}));
          },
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
      onSave: () => toggleSave(context, job),
    );
  }
}

/// Heart: needs an account; guests are asked to sign in.
void toggleSave(BuildContext context, Job job) {
  final st = context.read<AppState>();
  if (st.me == null) {
    askToSignIn(context, t('Sign in to save jobs and see them on any device.'), returnTo: (job: job, action: 'save'));
    return;
  }
  guard(context, () => st.toggleSaved(job.id));
}

Future<void> askToSignIn(BuildContext context, String why, {({Job job, String action})? returnTo}) => showModalBottomSheet(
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
          GlassPillButton(
            label: t('Sign in'),
            icon: Icons.login_rounded,
            expand: true,
            onTap: () {
              Navigator.pop(c);
              Navigator.of(context).popUntil((r) => r.isFirst);
              context.read<AppState>()
                ..returnTo = returnTo
                ..leaveGuest();
            },
          ),
        ],
      ),
    ),
  ),
);

/// How much a guest (not signed in) can see.
const kGuestJobs = 3, kGuestCompanies = 4;

/// The last preview item for a guest, fading out toward the sign-in row.
class GuestFade extends StatelessWidget {
  const GuestFade({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.black, Color(0x14000000)],
        stops: [0.15, 1],
      ).createShader(r),
      child: child,
    ),
  );
}

/// After the guest preview: "24 more jobs · Sign in to see them all" and a glass Sign in button.
class GuestLockCard extends StatelessWidget {
  const GuestLockCard({super.key, required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 0, 2, 8),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: XC.ink),
              ),
              const SizedBox(height: 2),
              Text(t('Sign in to see them all'), style: tSub),
            ],
          ),
        ),
        const SizedBox(width: 12),
        GlassPillButton(
          label: t('Sign in'),
          height: 46,
          onTap: () {
            Navigator.of(context).popUntil((r) => r.isFirst);
            context.read<AppState>().leaveGuest();
          },
        ),
      ],
    ),
  );
}
