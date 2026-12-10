import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../job_pager.dart';
import '../theme.dart';
import '../widgets.dart';
import 'job_list.dart';
import 'company_news.dart';

void openCompany(BuildContext context, Company c) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CompanyScreen(company: c)));

/// Companies tab: every verified employer, with a filter box.
class CompaniesScreen extends StatefulWidget {
  const CompaniesScreen({super.key});
  @override
  State<CompaniesScreen> createState() => _CompaniesScreenState();
}

class _CompaniesScreenState extends State<CompaniesScreen> {
  List<Company>? all;
  String? error;
  String filter = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await context.read<AppState>().api.companies();
      c.sort((a, b) => b.openJobs.compareTo(a.openJobs));
      setState(() {
        all = c;
        error = null;
      });
    } catch (e) {
      setState(() => error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = filter.toLowerCase();
    final guest = context.watch<AppState>().me == null;
    final list = all?.where((c) => q.isEmpty || c.name.toLowerCase().contains(q) || (c.industry ?? '').toLowerCase().contains(q)).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(t('Companies'), style: tTitle)),
                      TextButton.icon(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CompanyNewsScreen())),
                        icon: const Icon(Icons.campaign_outlined, size: 20),
                        label: Text(t('Company news')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(t('Explore companies hiring in Cambodia'), style: tSub),
                  const SizedBox(height: 14),
                  TextField(
                    onChanged: (v) => setState(() => filter = v.trim()),
                    decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: t('Search companies')),
                  ),
                ],
              ),
            ),
          ),
          if (list == null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: error != null
                  ? EmptyState(
                      icon: Icons.wifi_off_rounded,
                      title: t('Couldn’t load companies'),
                      body: error,
                      action: OutlinedButton(onPressed: _load, child: Text(t('Try again'))),
                    )
                  : const Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
            )
          else if (list.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(icon: Icons.apartment_rounded, title: t('No companies found')),
            )
          else if (guest && list.length > kGuestCompanies)
            // Guests see a few companies, then a card asking them to sign in.
            SliverPadding(
              padding: const EdgeInsets.only(bottom: 120),
              sliver: SliverList.separated(
                itemCount: kGuestCompanies + 1,
                separatorBuilder: (_, i) => i < kGuestCompanies - 1 ? const _Line() : const SizedBox(height: 12),
                itemBuilder: (context, i) => i < kGuestCompanies - 1
                    ? _CompanyRow(company: list[i])
                    : i == kGuestCompanies - 1
                    ? GuestFade(child: _CompanyRow(company: list[i]))
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: GuestLockCard(title: t('{n} more companies', {'n': list.length - kGuestCompanies})),
                      ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.only(bottom: 120),
              sliver: SliverList.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const _Line(),
                itemBuilder: (context, i) => _CompanyRow(company: list[i]),
              ),
            ),
        ],
      ),
    );
  }
}

/// One company: logo, name, industry, and whether it is hiring.
class _CompanyRow extends StatelessWidget {
  const _CompanyRow({required this.company});
  final Company company;

  @override
  Widget build(BuildContext context) {
    final c = company;
    final hiring = c.openJobs > 0;
    final industry = c.industry?.trim() ?? '';
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: () => openCompany(context, c),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
          child: Row(
            children: [
              // The tick beside the name already says "verified".
              CompanyLogo(company: c, size: 60, badge: false),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.3, color: XC.ink),
                          ),
                        ),
                        if (c.verified) ...[const SizedBox(width: 4), const Icon(Icons.verified_rounded, size: 17, color: XC.primary)],
                      ],
                    ),
                    if (industry.isNotEmpty)
                      Text(
                        industry,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: XC.ink2),
                      ),
                    const SizedBox(height: 7),
                    _Hiring(jobs: c.openJobs),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: hiring ? XC.primarySoft : XC.bg, shape: BoxShape.circle),
                child: Icon(Icons.chevron_right_rounded, size: 22, color: hiring ? XC.primary : XC.ink3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thin line between two companies.
class _Line extends StatelessWidget {
  const _Line();
  @override
  Widget build(BuildContext context) => const Divider(height: 1, thickness: 1, color: XC.line);
}

/// "Hiring · 3 jobs" in green, or a quiet "No open jobs".
class _Hiring extends StatelessWidget {
  const _Hiring({required this.jobs});
  final int jobs;

  @override
  Widget build(BuildContext context) {
    final hiring = jobs > 0;
    final count = jobs == 1 ? t('1 job') : t('{n} jobs', {'n': jobs});
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: hiring ? XC.green.withValues(alpha: 0.1) : const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: hiring ? XC.green : XC.ink3, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              hiring ? '${t('Hiring')} · $count' : t('No open jobs'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: hiring ? const Color(0xFF15803D) : XC.ink2),
            ),
          ),
        ],
      ),
    );
  }
}

/// One company and its open jobs.
class CompanyScreen extends StatefulWidget {
  const CompanyScreen({super.key, required this.company});
  final Company company;
  @override
  State<CompanyScreen> createState() => _CompanyScreenState();
}

class _CompanyScreenState extends State<CompanyScreen> {
  late final JobPager pager = JobPager(context.read<AppState>().api, company: widget.company.slug)..addListener(() => setState(() {}));

  /// Full details (about, website, cover), once loaded.
  Company? details;
  List<ActivityPost> news = const [];
  bool moreNews = false, aboutOpen = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final api = context.read<AppState>().api;
    await Future.wait([
      pager.refresh(),
      api.company(widget.company.slug).then((c) => details = c).catchError((_) => details ?? widget.company),
      api.companyPosts(widget.company.slug, limit: 2).then((r) {
        news = r.posts;
        moreNews = r.hasMore;
      }).catchError((_) {}),
    ]);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    pager.dispose();
    super.dispose();
  }

  /// Cover photo with the logo overlapping its bottom edge, then the name. Without a cover,
  /// just the logo and name in a row.
  Widget _header(Company c) {
    const logo = 72.0;
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(c.name, style: tTitle),
        if (c.industry != null) Text(c.industry!, style: tSub),
      ],
    );
    if (c.coverUrl == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
        child: Row(
          children: [
            CompanyLogo(company: c, size: 64),
            const SizedBox(width: 14),
            Expanded(child: name),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: AspectRatio(
                  aspectRatio: 3,
                  child: Image.network(c.coverUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const ColoredBox(color: XC.primarySoft)),
                ),
              ),
              // Half over the cover: just the logo, no tile behind it.
              Positioned(
                left: 19,
                bottom: -logo / 2,
                child: CompanyLogo(company: c, size: logo, plain: true),
              ),
            ],
          ),
          // Name beside the overlapping logo, then room below it.
          Padding(
            padding: const EdgeInsets.only(left: 16 + logo + 6 + 14, top: 8),
            child: ConstrainedBox(constraints: const BoxConstraints(minHeight: logo / 2 + 6), child: name),
          ),
        ],
      ),
    );
  }

  List<Widget> _detailSlivers(Company c) => [
    if (c.description != null || c.website != null)
      SliverToBoxAdapter(
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: XC.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: XC.line)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('About'), style: tH2),
              if (c.description != null) ...[
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () => setState(() => aboutOpen = !aboutOpen),
                  child: Text(
                    c.description!.trim(),
                    maxLines: aboutOpen ? null : 4,
                    overflow: aboutOpen ? null : TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14.5, height: 1.5),
                  ),
                ),
                if (!aboutOpen && c.description!.length > 200)
                  GestureDetector(
                    onTap: () => setState(() => aboutOpen = true),
                    child: Text(t('Show more'), style: const TextStyle(color: XC.primary, fontWeight: FontWeight.w600)),
                  ),
              ],
              if (c.website != null) ...[
                const SizedBox(height: 10),
                InkWell(
                  onTap: () => openUrl(context, c.website!.startsWith('http') ? c.website! : 'https://${c.website}'),
                  child: Row(
                    children: [
                      const Icon(Icons.language_rounded, size: 18, color: XC.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          c.website!.replaceFirst(RegExp(r'^https?://'), ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: XC.primary, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    if (news.isNotEmpty) ...[
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 6),
          child: Row(
            children: [
              Expanded(child: Text(t('News'), style: tH2)),
              if (moreNews)
                TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CompanyNewsScreen(company: c))),
                  child: Text(t('See all')),
                ),
            ],
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        sliver: SliverList.separated(
          itemCount: news.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) => PostCard(post: news[i]),
        ),
      ),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final c = details ?? widget.company;
    return Scaffold(
      // Glass back / open buttons, as on the job page.
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(64),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 16, 6),
            child: LiquidGlassLayer(
              settings: LiquidGlassSettings.ios27RegularLight(),
              child: Row(
                children: [
                  LightGlassButton(icon: Icons.arrow_back_ios_new_rounded, tooltip: t('Back'), onTap: () => Navigator.of(context).maybePop()),
                  const Spacer(),
                  Builder(
                    builder: (b) => LightGlassButton(
                      icon: Icons.ios_share_rounded,
                      tooltip: t('Share'),
                      onTap: () {
                        // iPad needs the button's position for the share popover.
                        final box = b.findRenderObject() as RenderBox?;
                        SharePlus.instance.share(
                          ShareParams(
                            text: '${c.name}\n$apiBase/companies/${c.slug}',
                            sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _header(c)),
            ..._detailSlivers(c),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(pager.loaded ? t('Open jobs ({n})', {'n': pager.total}) : t('Open jobs'), style: tH2),
              ),
            ),
            ...jobSlivers(context, pager),
            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }
}
