import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'job_list.dart';

/// Saved tab: jobs the user hearted.
class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});
  @override
  State<SavedScreen> createState() => SavedScreenState();
}

class SavedScreenState extends State<SavedScreen> {
  List<Job>? jobs;
  String? error;
  Set<String> _loadedFor = {};
  bool _requested = false;

  Future<void> load() async {
    final st = context.read<AppState>();
    if (st.me == null) return;
    try {
      final j = await st.api.savedJobCards();
      _loadedFor = {...st.saved};
      if (mounted) {
        setState(() {
          jobs = j;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('Saved jobs'), style: tTitle),
          const SizedBox(height: 4),
          Text(t('Jobs you tapped the heart on.'), style: tSub),
        ],
      ),
    );
    if (st.me == null) {
      return ListView(
        children: [
          header,
          EmptyState(
            icon: Icons.favorite_border_rounded,
            title: t('Sign in to save jobs'),
            body: t('Keep the jobs you like in one place, on every device.'),
            action: GlassPillButton(label: t('Sign in'), icon: Icons.login_rounded, onTap: st.leaveGuest),
          ),
        ],
      );
    }
    // Hearts changed elsewhere: reload the list.
    if (!_requested || (jobs != null && !_sameSet(_loadedFor, st.saved))) {
      _requested = true;
      _loadedFor = {...st.saved};
      WidgetsBinding.instance.addPostFrameCallback((_) => load());
    }
    final list = jobs?.where((j) => st.isSaved(j.id)).toList();
    return RefreshIndicator(
      onRefresh: load,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: header),
          if (list == null)
            SliverToBoxAdapter(
              child: error != null
                  ? EmptyState(
                      icon: Icons.wifi_off_rounded,
                      title: t('Couldn’t load saved jobs'),
                      body: error,
                      action: OutlinedButton(onPressed: load, child: Text(t('Try again'))),
                    )
                  : const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
                    ),
            )
          else if (list.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(icon: Icons.favorite_border_rounded, title: t('No saved jobs yet'), body: t('Tap the heart on a job to keep it here.')),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              sliver: SliverList.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) => JobTile(job: list[i]),
              ),
            ),
        ],
      ),
    );
  }

  static bool _sameSet(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);
}
