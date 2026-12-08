import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../job_pager.dart';
import '../theme.dart';
import '../widgets.dart';
import 'job_list.dart';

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
                  Text(t('Companies'), style: tTitle),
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
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              sliver: SliverList.separated(
                itemCount: kGuestCompanies + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) => i < kGuestCompanies
                    ? _CompanyRow(company: list[i])
                    : GuestLockCard(
                        title: t('See all {n} companies', {'n': list.length}),
                        body: t('Sign in or create a free account to see every job and company.'),
                      ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              sliver: SliverList.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) => _CompanyRow(company: list[i]),
              ),
            ),
        ],
      ),
    );
  }
}

class _CompanyRow extends StatelessWidget {
  const _CompanyRow({required this.company});
  final Company company;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => openCompany(context, company),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: XC.line),
        ),
        child: Row(
          children: [
            CompanyLogo(company: company, size: 50),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          company.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (company.verified) ...[const SizedBox(width: 4), const Icon(Icons.verified_rounded, size: 16, color: XC.primary)],
                    ],
                  ),
                  if (company.industry != null) Text(company.industry!, maxLines: 1, overflow: TextOverflow.ellipsis, style: tSmall),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Tag(
              company.openJobs == 1 ? t('1 job') : t('{n} jobs', {'n': company.openJobs}),
              fg: company.openJobs > 0 ? XC.primary : XC.ink2,
              bg: company.openJobs > 0 ? XC.primarySoft : const Color(0xFFF1F5F9),
            ),
          ],
        ),
      ),
    ),
  );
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

  @override
  void initState() {
    super.initState();
    pager.refresh();
  }

  @override
  void dispose() {
    pager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.company;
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
                  LightGlassButton(
                    icon: Icons.open_in_new_rounded,
                    tooltip: t('Open on the website'),
                    onTap: () => openUrl(context, '$apiBase/companies/${c.slug}'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: pager.refresh,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                child: Row(
                  children: [
                    CompanyLogo(company: c, size: 64),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.name, style: tTitle),
                          if (c.industry != null) Text(c.industry!, style: tSub),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
