import 'dart:async';

import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../job_pager.dart';
import '../theme.dart';
import '../widgets.dart';
import '../location_filter.dart';
import 'job_list.dart';
import '../api.dart';
import '../search_history.dart';

/// Job search: glass search bar on top, results update smoothly as you type.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initial = '', this.suggestions = const []});
  final String initial;

  /// Popular searches, shown as chips while the box is empty.
  final List<String> suggestions;
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _text = TextEditingController(text: widget.initial);
  final _focus = FocusNode();
  late final JobPager pager = JobPager(context.read<AppState>().api, q: widget.initial)
    ..location = context.read<AppState>().jobLocation
    ..addListener(_update);
  late final AppState _st = context.read<AppState>();

  /// Follow the remembered city: reload when it changes anywhere in the app.
  void _locationChanged() {
    if (!mounted || pager.location == _st.jobLocation) return;
    pager.location = _st.jobLocation;
    pager.search(_text.text);
  }

  Timer? _debounce;

  void _update() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _st.addListener(_locationChanged);
    pager.refresh();
    _text.addListener(_update);
    if (widget.initial.isEmpty) {
      // Open the keyboard after the page has slid in, so the slide stays smooth.
      Future.delayed(const Duration(milliseconds: 320), () {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _st.removeListener(_locationChanged);
    _debounce?.cancel();
    _text.dispose();
    _focus.dispose();
    pager.dispose();
    super.dispose();
  }

  /// Filter choices from the live jobs, loaded the first time a filter opens.
  ({List<String> categories, List<String> locations, List<String> industries})? _filters;
  List<Company>? _companies;

  int get _active => [pager.category, pager.location, pager.industry, pager.company].where((v) => v != null).length;

  /// Pick a value for one filter (null = any), then search again with the same text.
  Future<void> _filter(String which) async {
    // The area is remembered for every job list; the listener reloads.
    if (which == 'location') return pickJobLocation(context);
    final api = context.read<AppState>().api;
    try {
      _filters ??= await api.jobFilters();
      if (which == 'company') _companies ??= await api.companies();
    } catch (e) {
      if (mounted) toast(context, '$e');
      return;
    }
    if (!mounted) return;
    final f = _filters!;
    final options = switch (which) {
      'category' => [for (final c in f.categories) (c, c)],
      'location' => [for (final l in f.locations) (l, l)],
      'industry' => [for (final i in f.industries) (i, i)],
      _ => [for (final c in _companies!) (c.slug, c.name)],
    };
    final current = switch (which) {
      'category' => pager.category,
      'location' => pager.location,
      'industry' => pager.industry,
      _ => pager.company,
    };
    final picked = await showAppSheet<(String?,)>(
      context,
      builder: (_) => OptionSheet(title: _filterLabel(which), options: options, current: current),
    );
    if (picked == null) return;
    switch (which) {
      case 'category':
        pager.category = picked.$1;
      case 'location':
        // The city is remembered for every job list; the listener reloads.
        await _st.setJobLocation(picked.$1);
        return;
      case 'industry':
        pager.industry = picked.$1;
      default:
        pager.company = picked.$1;
    }
    pager.search(_text.text);
  }

  void _clearFilters() {
    pager
      ..category = null
      ..location = null
      ..industry = null
      ..company = null;
    _st.setJobLocation(null);
    pager.search(_text.text);
  }

  String _filterLabel(String which) => t(switch (which) {
    'category' => 'Category',
    'location' => 'Area',
    'industry' => 'Industry',
    _ => 'Company',
  });

  Widget _filterBar() {
    String? shown(String which) => switch (which) {
      'category' => pager.category,
      'location' => areasLabel(pager.location),
      'industry' => pager.industry,
      _ => _companies?.where((c) => c.slug == pager.company).firstOrNull?.name ?? pager.company,
    };
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.only(left: 16, right: _active > 0 ? 8 : 16),
              children: [
                for (final which in const ['category', 'location', 'industry', 'company'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _FilterPill(
                      icon: switch (which) {
                        'category' => Icons.category_outlined,
                        'location' => Icons.place_outlined,
                        'industry' => Icons.business_center_outlined,
                        _ => Icons.apartment_rounded,
                      },
                      label: shown(which) ?? _filterLabel(which),
                      on: shown(which) != null,
                      onTap: () => _filter(which),
                    ),
                  ),
              ],
            ),
          ),
          // Stays in view while the chips scroll under it.
          if (_active > 0)
            Container(
              padding: const EdgeInsets.only(left: 4, right: 8),
              decoration: BoxDecoration(
                color: XC.bg,
                boxShadow: [BoxShadow(color: XC.bg, blurRadius: 12, offset: const Offset(-10, 0))],
              ),
              child: TextButton(onPressed: _clearFilters, child: Text(t('Clear'))),
            ),
        ],
      ),
    );
  }

  void _changed(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () => pager.search(v));
  }

  void _pick(String q) {
    _text.text = q;
    _text.selection = TextSelection.collapsed(offset: q.length);
    _debounce?.cancel();
    pager.search(q);
    SearchHistory.add(q);
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final showChips = _text.text.isEmpty && widget.suggestions.isNotEmpty;
    return Scaffold(
      backgroundColor: XC.bg,
      body: Stack(
        children: [
          // Results scroll under the glass header.
          GestureDetector(
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            behavior: HitTestBehavior.translucent,
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(child: SizedBox(height: top + 78)),
                SliverToBoxAdapter(child: _filterBar()),
                SliverToBoxAdapter(
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    child: showChips
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t('Popular'),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: XC.ink2),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [for (final s in widget.suggestions) _Chip(label: s, onTap: () => _pick(s))],
                                ),
                              ],
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: SizedBox(
                      height: 20,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Text(
                          key: ValueKey('${pager.loaded}-${pager.searching}-${pager.total}'),
                          !pager.loaded
                              ? ''
                              : pager.searching
                              ? t('Searching…')
                              : t('{n} jobs', {'n': pager.total}),
                          style: tSub,
                        ),
                      ),
                    ),
                  ),
                ),
                // Old results dim a little while new ones load, then fade back.
                SliverAnimatedOpacity(
                  opacity: pager.searching ? 0.45 : 1,
                  duration: const Duration(milliseconds: 180),
                  sliver: SliverMainAxisGroup(slivers: jobSlivers(context, pager)),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ),
          // Fade under the header so cards don't cut hard under the glass.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: top + 70,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [XC.bg, XC.bg.withValues(alpha: 0.85), XC.bg.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 16,
            top: top + 8,
            child: LiquidGlassLayer(
              settings: LiquidGlassSettings.ios27RegularLight(),
              child: Row(
                children: [
                  LightGlassButton(icon: Icons.arrow_back_ios_new_rounded, tooltip: t('Back'), onTap: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 10),
                  Expanded(child: _searchBar()),
                ],
              ),
            ),
          ),
          // Thin progress line under the bar while a search runs.
          Positioned(
            left: 72,
            right: 32,
            top: top + 58,
            child: AnimatedOpacity(
              opacity: pager.searching ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: const ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(2)),
                child: LinearProgressIndicator(minHeight: 2.5, color: kSky, backgroundColor: Colors.transparent),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchBar() => SizedBox(
    height: 50,
    child: LiquidGlass(
      shape: const LiquidRoundedSuperellipse(borderRadius: 25),
      appearance: const LiquidGlassAppearance.ios27RegularLight(tint: Color(0x14229CEB)),
      shadows: const [BoxShadow(color: Color(0x1F0F172A), blurRadius: 14, offset: Offset(0, 4))],
      child: Row(
        children: [
          const SizedBox(width: 16),
          const Icon(Icons.search_rounded, color: XC.ink2, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _text,
              focusNode: _focus,
              textInputAction: TextInputAction.search,
              onChanged: _changed,
              onSubmitted: (v) {
                _debounce?.cancel();
                pager.search(v);
                SearchHistory.add(v);
              },
              cursorColor: kSky,
              style: const TextStyle(fontSize: 16.5, color: XC.ink),
              decoration: InputDecoration(
                hintText: t('Search job title, skill or company'),
                hintStyle: const TextStyle(fontSize: 16, color: XC.ink3),
                filled: false,
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: _text.text.isEmpty
                ? const SizedBox(width: 14)
                : GestureDetector(
                    key: const ValueKey('clear'),
                    onTap: () {
                      _text.clear();
                      _debounce?.cancel();
                      pager.search('');
                    },
                    child: Container(
                      width: 26,
                      height: 26,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: const BoxDecoration(color: Color(0x1F0F172A), shape: BoxShape.circle),
                      child: const Icon(Icons.close_rounded, size: 16, color: XC.ink2),
                    ),
                  ),
          ),
        ],
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: const StadiumBorder(side: BorderSide(color: XC.line)),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.trending_up_rounded, size: 16, color: kSky),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 14, color: XC.ink)),
          ],
        ),
      ),
    ),
  );
}

/// One filter in the search bar: white pill with a soft shadow, blue gradient once set.
class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.icon, required this.label, required this.on, required this.onTap});
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: on ? null : Colors.white,
          gradient: on ? const LinearGradient(colors: [kSky, XC.primary]) : null,
          border: Border.all(color: on ? Colors.transparent : const Color(0x14000000)),
          boxShadow: [BoxShadow(color: on ? XC.primary.withValues(alpha: 0.28) : const Color(0x0F1B2559), blurRadius: on ? 12 : 8, offset: const Offset(0, 3))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: on ? Colors.white : XC.primary),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: on ? Colors.white : XC.ink),
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: on ? Colors.white : XC.ink2),
          ],
        ),
      ),
    ),
  );
}
