import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../category_icon.dart';
import '../i18n.dart';
import '../job_pager.dart';
import '../theme.dart';
import '../widgets.dart';
import 'job_list.dart';

/// Job categories on Explore: an icon with its name each, in a row that scrolls sideways.
class CategoryCards extends StatelessWidget {
  const CategoryCards({super.key, required this.categories});
  final List<JobCategory> categories;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
    // All share one height, which grows with large text.
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [for (final c in categories) _Category(c)],
      ),
    ),
  );
}

/// Icon with the category name under it.
class _Category extends StatelessWidget {
  const _Category(this.category);
  final JobCategory category;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      // As wide as the name, which stays on one line.
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 72, maxWidth: 260),
        child: Material(
          color: Colors.transparent,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryScreen(category: category))),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
              child: Column(
                children: [
                  CategoryIcon(_icon(category.name)),
                  const SizedBox(height: 8),
                  Text(
                    _title(category.name),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, height: 1.3, letterSpacing: 0, fontWeight: FontWeight.w500, color: XC.ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Employers type these names, so some start in lower case.
/// Odd spaces (pasted non-breaking ones) become plain, so lines wrap between words.
String _title(String name) {
  final s = name.trim().replaceAll(RegExp(r'\s+'), ' ');
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

/// Icon picked from words in the name; anything unknown gets a briefcase.
CategoryArt _icon(String name) {
  final words = name.toLowerCase().split(RegExp(r'[^a-z]+'));
  bool has(List<String> starts) => words.any((w) => starts.any(w.startsWith));
  if (has(['mobile'])) return CategoryArt.mobile;
  if (has(['frontend', 'web', 'design'])) return CategoryArt.web;
  if (has(['backend', 'devops', 'data'])) return CategoryArt.backend;
  if (has(['secur'])) return CategoryArt.security;
  if (has(['software', 'develop', 'engineer', 'tech']) || words.contains('it')) {
    // "Business Development" is sales, not software.
    if (!has(['sale', 'business'])) return CategoryArt.code;
  }
  if (has(['sale', 'business'])) return CategoryArt.sales;
  if (has(['market'])) return CategoryArt.marketing;
  if (has(['financ', 'account', 'bank'])) return CategoryArt.finance;
  if (has(['human', 'recruit']) || words.contains('hr')) return CategoryArt.people;
  if (has(['operat', 'logist', 'admin'])) return CategoryArt.operations;
  if (has(['health', 'medic'])) return CategoryArt.health;
  if (has(['educat', 'teach'])) return CategoryArt.education;
  if (has(['customer', 'support'])) return CategoryArt.support;
  return CategoryArt.work;
}

/// The open jobs of one category.
class CategoryScreen extends StatefulWidget {
  const CategoryScreen({super.key, required this.category});
  final JobCategory category;
  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  late final JobPager pager = JobPager(context.read<AppState>().api, category: widget.category.name)..addListener(_update);

  void _update() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    pager.refresh();
  }

  @override
  void dispose() {
    // Not disposed: a page still loading would notify it.
    pager.removeListener(_update);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: XC.bg,
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: pager.refresh,
            edgeOffset: top + 60,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: SizedBox(height: top + 72)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Text(pager.loaded && pager.error == null ? t('Open jobs ({n})', {'n': pager.total}) : t('Open jobs'), style: tSub),
                  ),
                ),
                ...jobSlivers(context, pager),
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ),
          Positioned(
            left: 12,
            top: top + 8,
            right: 16,
            child: LiquidGlassLayer(
              settings: LiquidGlassSettings.ios27RegularLight(),
              child: Row(
                children: [
                  LightGlassButton(icon: Icons.arrow_back_ios_new_rounded, tooltip: t('Back'), onTap: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 12),
                  Expanded(child: Text(_title(widget.category.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: tH2)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
