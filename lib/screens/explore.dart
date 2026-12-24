import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../job_pager.dart';
import '../notifications.dart';
import '../theme.dart';
import '../widgets.dart';
import 'categories.dart';
import '../search_history.dart';
import 'companies.dart';
import '../location_filter.dart';
import 'job_list.dart';
import 'notifications.dart';
import 'scan.dart';
import 'search.dart';

/// Home tab: blue hero with search, companies to explore, a sponsored banner, all jobs.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, required this.goTab});
  final ValueChanged<int> goTab;
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  late final JobPager pager = JobPager(context.read<AppState>().api)
    ..location = context.read<AppState>().jobLocation
    ..addListener(_changed);
  late final AppState _st = context.read<AppState>();

  /// Follow the remembered city: reload when it changes anywhere in the app.
  void _locationChanged() {
    if (!mounted || pager.location == _st.jobLocation) return;
    pager.location = _st.jobLocation;
    pager.refresh();
  }

  List<Company>? companies;
  List<JobCategory> categories = const [];

  /// How far the page is pulled down past its top, for the blue behind the header.
  final _pull = ValueNotifier<double>(0);
  List<String> popular = const [];

  /// Categories with the most open jobs; [popular] puts this person's own most-searched terms before them.
  List<String> _busiest = const [];
  Ad? ad;
  final _search = TextEditingController();

  void _changed() => setState(() {});

  @override
  void initState() {
    super.initState();
    _st.addListener(_locationChanged);
    _load();
  }

  Future<void> _load() async {
    final api = context.read<AppState>().api;
    context.read<AppState>().refreshProfileDone();
    await Future.wait([
      pager.refresh(),
      api.companies().then((c) => companies = c).catchError((_) => companies ??= const []),
      api.categories().then((c) => categories = c).catchError((_) => categories),
      api.ads().then((a) => ad = a.isEmpty ? null : a.first),
      _loadPopular(api),
    ]);
    if (mounted) setState(() {});
  }

  Future<void> _loadPopular(Api api) async {
    try {
      final page = await api.jobs(pageSize: 50);
      final count = <String, int>{};
      for (final j in page.jobs) {
        for (final f in [j.category, j.jobFunction]) {
          if (f != null && f.isNotEmpty) count[f] = (count[f] ?? 0) + 1;
        }
      }
      _busiest = (count.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => e.key).toList();
    } catch (_) {}
    await _mergePopular();
  }

  /// Most searched by this person first, then the busiest categories; eight in all.
  Future<void> _mergePopular() async {
    final mine = await SearchHistory.top();
    final seen = <String>{};
    popular = [
      for (final p in [...mine, ..._busiest])
        if (seen.add(p.toLowerCase())) p,
    ].take(8).toList();
  }

  @override
  void dispose() {
    _st.removeListener(_locationChanged);
    pager.dispose();
    _pull.dispose();
    _search.dispose();
    super.dispose();
  }

  void _openSearch([String? q]) {
    FocusManager.instance.primaryFocus?.unfocus();
    final term = q ?? _search.text;
    if (term.trim().isNotEmpty) SearchHistory.add(term);
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => SearchScreen(initial: term, suggestions: popular)))
        // Back from searching: the most-searched order may have changed.
        .then((_) => _mergePopular())
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  Widget _popularTag(String p) => GestureDetector(
    onTap: () => _openSearch(p),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: XC.line),
      ),
      child: Text(p, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
    ),
  );

  void _sort(String s) {
    if (s == pager.sort) return;
    HapticFeedback.selectionClick();
    pager.sort = s;
    pager.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: RefreshIndicator(
        onRefresh: _load,
        edgeOffset: top,
        // Pulling down shows the header's blue above it, not the page's grey.
        child: Stack(
          children: [
            ValueListenableBuilder<double>(
              valueListenable: _pull,
              builder: (_, pull, _) => Positioned(top: 0, left: 0, right: 0, height: pull + 2, child: const ColoredBox(color: Color(0xFF2F5BEA))),
            ),
            NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.depth == 0 && n.metrics.axis == Axis.vertical) _pull.value = (-n.metrics.pixels).clamp(0.0, double.infinity);
                return false;
              },
              child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _hero(top)),
            SliverToBoxAdapter(child: CategoryCards(categories: categories)),
            SliverToBoxAdapter(child: _companies()),
            if (ad != null) SliverToBoxAdapter(child: _AdBanner(ad: ad!)),
            SliverToBoxAdapter(child: _allJobsHeader()),
            ...jobSlivers(context, pager),
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hero(double top) {
    final st = context.watch<AppState>();
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2F5BEA), Color(0xFF4C7DF6), Color(0xFFB9CCFB), XC.bg],
          stops: [0, 0.45, 0.82, 1],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _Sparkles())),
          Padding(
            padding: EdgeInsets.fromLTRB(16, top + 8, 16, 24),
            child: Column(
              children: [
                // Header: account photo left; search and notifications right.
                Row(
                  children: [
                    GestureDetector(onTap: () => widget.goTab(3), child: const ProfileProgressAvatar()),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t('Hello,'), style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 12.5)),
                          Text(
                            st.me?.displayName ?? t('Guest'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    LiquidGlassLayer(
                      settings: Glass.clearSettings(),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GlassIconButton(icon: Icons.search_rounded, tooltip: t('Search'), onTap: _openSearch),
                          const SizedBox(width: 10),
                          // Confirming a website sign-in needs an account on this phone.
                          if (st.me != null) ...[
                            GlassIconButton(
                              icon: Icons.qr_code_scanner_rounded,
                              tooltip: t('Scan QR code'),
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ScanScreen())),
                            ),
                            const SizedBox(width: 10),
                          ],
                          ValueListenableBuilder<int>(
                            valueListenable: unreadNotifications,
                            builder: (_, unread, _) => GlassIconButton(
                              icon: unread > 0 ? Icons.notifications_rounded : Icons.notifications_none_rounded,
                              tooltip: t('Notifications'),
                              badge: unread,
                              onTap: () {
                                final api = context.read<AppState>().api;
                                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())).then((_) => api.refreshUnread());
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Text(
                  t('Good jobs from verified employers'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    fontStyle: FontStyle.italic,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 2),
                const SizedBox(width: 170, height: 16, child: CustomPaint(painter: _Swoosh())),
                const SizedBox(height: 6),
                Text(
                  t('Explore companies hiring in Cambodia'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 14.5),
                ),
                const SizedBox(height: 18),
                _searchBar(),
                if (popular.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  // "Popular:" stays put; the tags beside it scroll sideways in one row.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text('${t('Popular')}:', style: const TextStyle(fontSize: 13, color: XC.ink2)),
                      const SizedBox(width: 6),
                      // The tags fade out at both edges instead of being cut off.
                      Expanded(
                        child: ShaderMask(
                          blendMode: BlendMode.dstIn,
                          shaderCallback: (r) => const LinearGradient(
                            colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
                            stops: [0, 0.06, 0.88, 1],
                          ).createShader(r),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Row(spacing: 6, children: [for (final p in popular) _popularTag(p)]),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchBar() => Container(
    height: 56,
    padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(28),
      boxShadow: [BoxShadow(color: const Color(0xFF1E3A8A).withValues(alpha: 0.18), blurRadius: 20, offset: const Offset(0, 8))],
    ),
    child: Row(
      children: [
        const Icon(Icons.search_rounded, color: XC.ink3),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _openSearch(),
            style: const TextStyle(fontSize: 15),
            decoration: InputDecoration(
              hintText: t('Search job title, skill or company'),
              hintStyle: const TextStyle(color: XC.ink3, fontSize: 15),
              filled: false,
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
        FilledButton(
          onPressed: _openSearch,
          style: FilledButton.styleFrom(
            backgroundColor: XC.primary,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            minimumSize: const Size(0, 44),
            shape: const StadiumBorder(),
            textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          child: Text(t('Search')),
        ),
      ],
    ),
  );

  /// Was "Registered companies" on the website: here it is "Explore companies".
  Widget _companies() {
    final all = companies;
    // Guests see only the first few here too.
    final list = all == null || context.read<AppState>().me != null ? all : all.take(kGuestCompanies).toList();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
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
              Text(t('Explore companies'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              if (all != null) Tag('${all.length}', fg: XC.ink2),
              const Spacer(),
              TextButton(
                onPressed: () => widget.goTab(1),
                child: Row(mainAxisSize: MainAxisSize.min, children: [Text(t('See all')), const Icon(Icons.chevron_right_rounded, size: 20)]),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 92,
            child: list == null
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2.4))
                : list.isEmpty
                ? Center(child: Text(t('No companies yet'), style: tSub))
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final c = list[i];
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => openCompany(context, c),
                        child: SizedBox(
                          width: 78,
                          child: Column(
                            children: [
                              CompanyLogo(company: c, size: 56, badge: false),
                              const SizedBox(height: 6),
                              Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _allJobsHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 10, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // Sort on the left, the place filter at the right end.
            _Segmented(value: pager.sort, options: [('new', t('Newest')), ('popular', t('Most viewed'))], onChanged: _sort),
            const SizedBox(width: 8),
            const Expanded(
              child: Align(alignment: Alignment.centerRight, child: LocationButton()),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Text(t('All jobs'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            if (pager.loaded)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: XC.line),
                  color: Colors.white,
                ),
                child: Text('${pager.total}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            const Spacer(),
            // An area is chosen: one tap shows every area again.
            if (context.select<AppState, bool>((s) => s.jobLocation != null))
              GestureDetector(
                onTap: () => context.read<AppState>().setJobLocation(null),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.close_rounded, size: 15, color: XC.primary),
                      const SizedBox(width: 3),
                      Text(t('Clear area'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: XC.primary)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

/// Two-option switch: "Newest | Most viewed".
class _Segmented extends StatelessWidget {
  const _Segmented({required this.value, required this.options, required this.onChanged});
  final String value;
  final List<(String, String)> options;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final i = options.indexWhere((o) => o.$1 == value).clamp(0, options.length - 1);
    return Container(
      // Same height as the area button beside it.
      height: kFilterHeight,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: const Color(0xFFE8EDF5), borderRadius: BorderRadius.circular(22)),
      // Options share one width, so the white pill can slide from one to the other.
      child: IntrinsicWidth(
        child: Stack(
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutBack,
              alignment: Alignment(options.length < 2 ? 0 : -1 + 2 * i / (options.length - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / options.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 6, offset: const Offset(0, 2))],
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final (key, label) in options)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(key),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 220),
                            style: TextStyle(fontSize: 13, fontWeight: key == value ? FontWeight.w600 : FontWeight.w500, color: key == value ? XC.ink : XC.ink2),
                            child: Text(label, maxLines: 1),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Sponsored banner, as on the website.
/// Sponsored banner. Counted as on the website: an impression after 1 s on screen, a view after 3 s.
class _AdBanner extends StatefulWidget {
  const _AdBanner({required this.ad});
  final Ad ad;
  @override
  State<_AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<_AdBanner> {
  final _timers = <Timer>[];

  Ad get ad => widget.ad;

  @override
  void initState() {
    super.initState();
    final api = context.read<AppState>().api;
    _timers
      ..add(Timer(const Duration(seconds: 1), () => api.reportAd(ad, 'impression')))
      ..add(Timer(const Duration(seconds: 3), () => api.reportAd(ad, 'view')));
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: GestureDetector(
      onTap: ad.linkUrl == null
          ? null
          : () {
              context.read<AppState>().api.reportAd(ad, 'click');
              openUrl(context, ad.linkUrl!);
            },
      child: Container(
        height: 76,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0xFF1F2937)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (ad.imageUrl != null)
              Opacity(
                opacity: 0.35,
                child: Image.network(ad.imageUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 48,
                      height: 48,
                      color: Colors.white,
                      child: (ad.logoUrl ?? ad.imageUrl) == null
                          ? const Icon(Icons.local_offer_rounded, color: XC.red)
                          : Image.network((ad.logoUrl ?? ad.imageUrl)!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.local_offer_rounded)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      ad.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: XC.red, borderRadius: BorderRadius.circular(10)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          (ad.cta ?? t('View offer')).toUpperCase(),
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.4),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.open_in_new_rounded, color: Colors.white, size: 15),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 8,
              top: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(4)),
                child: const Text(
                  'AD',
                  style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Little four-point stars over the hero.
class _Sparkles extends CustomPainter {
  const _Sparkles();
  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(7);
    final p = Paint()..color = Colors.white.withValues(alpha: 0.75);
    for (var i = 0; i < 14; i++) {
      final c = Offset(r.nextDouble() * size.width, r.nextDouble() * size.height * 0.6);
      final s = 2.0 + r.nextDouble() * 4.5;
      final path = Path()
        ..moveTo(c.dx, c.dy - s)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + s, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + s)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - s, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - s);
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Gold brush stroke under the hero title.
class _Swoosh extends CustomPainter {
  const _Swoosh();
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height * 0.75)
      ..quadraticBezierTo(size.width * 0.5, size.height * 0.05, size.width, size.height * 0.2)
      ..quadraticBezierTo(size.width * 0.55, size.height * 0.35, size.width * 0.06, size.height);
    canvas.drawPath(path, Paint()..shader = const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFFCD34D)]).createShader(Offset.zero & size));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
