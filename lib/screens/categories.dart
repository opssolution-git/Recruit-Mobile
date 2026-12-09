import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../app_state.dart';
import '../category_icon.dart';
import '../i18n.dart';
import '../job_pager.dart';
import '../theme.dart';
import '../widgets.dart';
import '../location_filter.dart';
import 'job_list.dart';

/// Categories employers pick (same values as the website), most wanted first, with the short name shown here.
const kCategories = <(String, String)>[
  ('IT & Software', 'Technology'),
  ('Accounting & Finance', 'Accounting'),
  ('Marketing & Communications', 'Marketing'),
  ('Construction & Architecture', 'Architecture'),
  ('Design & Creative', 'Design'),
  ('Sales & Business Development', 'Sales'),
  ('Engineering', 'Engineering'),
  ('Banking & Insurance', 'Banking'),
  ('Human Resources', 'HR'),
  ('Customer Service', 'Customer Service'),
  ('Administration & Office Support', 'Admin'),
  ('Hospitality & Tourism', 'Hospitality'),
  ('Education & Training', 'Education'),
  ('Healthcare & Medical', 'Healthcare'),
  ('Logistics & Supply Chain', 'Logistics'),
  ('Management', 'Management'),
  ('Operations', 'Operations'),
  ('Manufacturing & Production', 'Manufacturing'),
  ('Legal', 'Legal'),
  ('Security', 'Security'),
  ('Cashier / Store Assistant', 'Cashier'),
  ('Bubble Tea / Coffee Staff', 'Coffee & Tea'),
  ('Waiter / Waitress', 'Waiter'),
  ('Chef / Cook', 'Chef'),
  ('Catering / Restaurant', 'Restaurant'),
  ('Delivery', 'Delivery'),
  ('Driver', 'Driver'),
  ('Warehouse', 'Warehouse'),
  ('Cleaner / Housekeeping', 'Cleaner'),
  ('Security Guard', 'Security Guard'),
  ('Beauty & Salon', 'Beauty'),
  ('Translator / Interpreter', 'Translator'),
  ('Chinese-speaking Jobs', 'Chinese Jobs'),
  ('Call Center / Telesales', 'Call Center'),
  ('Real Estate', 'Real Estate'),
  ('Assistant / Secretary', 'Secretary'),
  ('Receptionist', 'Receptionist'),
  ('Resort / Casino', 'Casino'),
  ('Travel Agent / Ticket Sales', 'Travel'),
  ('Technician', 'Technician'),
  ('Quality Control', 'Quality Control'),
  ('Telecommunication', 'Telecom'),
  ('Media & Advertising', 'Media'),
  ('Merchandising / Purchasing', 'Purchasing'),
  ('Audit & Taxation', 'Audit & Tax'),
  ('Consultancy', 'Consulting'),
  ('Project Management', 'Project Manager'),
  ('No Experience', 'No Experience'),
  ('Part-Time Jobs', 'Part-Time'),
  ('Night Shift', 'Night Shift'),
  ('Internship', 'Internship'),
  ('Other', 'Other'),
];

/// Short, translated name of a category; names employers typed themselves are shown as typed.
String categoryLabel(String name) {
  final key = name.trim().toLowerCase();
  for (final (value, short) in kCategories) {
    if (value.toLowerCase() == key) return t(short);
  }
  return _title(name);
}

/// Every category in display order, with its open jobs: the list above first, then categories employers
/// typed themselves (only those with jobs).
List<JobCategory> allCategories(List<JobCategory> withJobs) {
  final counts = {for (final c in withJobs) c.name.trim().toLowerCase(): c};
  final known = {for (final (value, _) in kCategories) value.toLowerCase()};
  return [
    for (final (value, _) in kCategories)
      JobCategory(
        counts[value.toLowerCase()]?.name ?? value,
        counts[value.toLowerCase()]?.jobs ?? 0,
      ),
    for (final c in withJobs)
      if (!known.contains(c.name.trim().toLowerCase())) c,
  ];
}

/// Job categories on Explore: two rows of four, the last tile opens every category.
class CategoryCards extends StatelessWidget {
  const CategoryCards({super.key, required this.categories});

  /// Categories that have open jobs (for the counts).
  final List<JobCategory> categories;

  @override
  Widget build(BuildContext context) {
    final all = allCategories(categories);
    final tiles = <Widget>[
      for (final c in all.take(7)) _Category(c),
      _Tile(
        art: CategoryArt.more,
        label: t('More'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AllCategoriesScreen(categories: all),
          ),
        ),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
      child: Column(
        spacing: 4,
        children: [
          for (var row = 0; row < tiles.length; row += 4)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final tile in tiles.skip(row).take(4))
                    Expanded(child: tile),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Icon with the category name under it.
class _Category extends StatelessWidget {
  const _Category(this.category, {this.showCount = false, this.card = false});
  final JobCategory category;
  final bool showCount;

  /// Drawn on a white card (the three-column view).
  final bool card;

  @override
  Widget build(BuildContext context) => _Tile(
    art: categoryIconFor(category.name),
    label: categoryLabel(category.name),
    count: showCount ? category.jobs : null,
    card: card,
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CategoryScreen(category: category)),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.art,
    required this.label,
    required this.onTap,
    this.count,
    this.card = false,
  });
  final bool card;
  final CategoryArt art;
  final String label;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: card ? Colors.white : Colors.transparent,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: card ? const EdgeInsets.fromLTRB(6, 14, 6, 12) : const EdgeInsets.fromLTRB(4, 8, 4, 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CategoryIcon(art, size: card ? 56 : 52),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.25,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w500,
                  color: XC.ink,
                ),
              ),
              if (count != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    t('{n} jobs', {'n': count}),
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.2,
                      color: XC.ink3,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Every category: four to a row, or three to a row on cards. The choice is kept.
class AllCategoriesScreen extends StatefulWidget {
  const AllCategoriesScreen({super.key, required this.categories});
  final List<JobCategory> categories;

  @override
  State<AllCategoriesScreen> createState() => _AllCategoriesScreenState();
}

class _AllCategoriesScreenState extends State<AllCategoriesScreen> {
  static const _cardsKey = 'categories_cards';
  bool cards = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => cards = p.getBool(_cardsKey) ?? false);
    }).catchError((_) {});
  }

  void _toggle() {
    setState(() => cards = !cards);
    SharedPreferences.getInstance().then((p) => p.setBool(_cardsKey, cards)).catchError((_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final categories = widget.categories;
    final per = cards ? 3 : 4;
    return Scaffold(
      backgroundColor: XC.bg,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(cards ? 16 : 10, top + 72, cards ? 16 : 10, 40),
            children: [
              for (var row = 0; row < categories.length; row += per)
                Padding(
                  padding: EdgeInsets.only(bottom: cards ? 10 : 0),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: cards ? 10 : 0,
                      children: [
                        for (var i = row; i < row + per; i++)
                          Expanded(
                            child: i < categories.length
                                ? _Category(categories[i], showCount: true, card: cards)
                                : const SizedBox(),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          Positioned(
            left: 12,
            top: top + 8,
            right: 16,
            child: LiquidGlassLayer(
              settings: LiquidGlassSettings.ios27RegularLight(),
              child: Row(
                children: [
                  LightGlassButton(
                    icon: Icons.arrow_back_ios_new_rounded,
                    tooltip: t('Back'),
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      t('All categories'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tH2,
                    ),
                  ),
                  // Switch between the plain four-column grid and three-column cards.
                  LightGlassButton(
                    icon: cards ? Icons.apps_rounded : Icons.grid_view_rounded,
                    tooltip: cards ? t('Show as grid') : t('Show as cards'),
                    onTap: _toggle,
                  ),
                ],
              ),
            ),
          ),
        ],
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

/// Icon picked from words in the name (English, as employers pick it); anything unknown gets a briefcase.
/// Order matters: "Travel Agent / Ticket Sales" is travel, "Business Development" is sales, not software.
CategoryArt categoryIconFor(String name) {
  final words = name
      .toLowerCase()
      .split(RegExp(r'[^a-z]+'))
      .where((w) => w.isNotEmpty)
      .toList();
  bool has(List<String> starts) => words.any((w) => starts.any(w.startsWith));
  bool word(List<String> exact) => words.any(exact.contains);
  if (has(['mobile'])) {
    return CategoryArt.mobile;
  }
  if (has(['frontend', 'web'])) {
    return CategoryArt.web;
  }
  if (has(['backend', 'devops', 'data'])) {
    return CategoryArt.backend;
  }
  if (has(['design', 'creative', 'graphic'])) {
    return CategoryArt.design;
  }
  if (has(['media', 'advertis', 'video', 'film', 'photograph'])) {
    return CategoryArt.media;
  }
  if (has(['chinese', 'mandarin'])) {
    return CategoryArt.chinese;
  }
  if (has(['translat', 'interpret', 'language'])) {
    return CategoryArt.translate;
  }
  if (word(['call']) || has(['telesal', 'telemarket'])) {
    return CategoryArt.headset;
  }
  if (has(['telecom'])) {
    return CategoryArt.telecom;
  }
  if (has(['cashier', 'store', 'shop', 'retail'])) {
    return CategoryArt.cashier;
  }
  if (has(['bubble', 'coffee', 'barista', 'cafe', 'drink']) || word(['tea'])) {
    return CategoryArt.coffee;
  }
  if (has(['chef', 'cook', 'kitchen'])) {
    return CategoryArt.chef;
  }
  if (has(['waiter', 'waitress', 'restaurant', 'catering', 'food'])) {
    return CategoryArt.food;
  }
  if (has(['clean', 'maid', 'housekeep', 'janitor'])) {
    return CategoryArt.cleaning;
  }
  if (has(['casino', 'resort'])) {
    return CategoryArt.casino;
  }
  if (has(['reception', 'front'])) {
    return CategoryArt.bell;
  }
  if (has(['hotel', 'hospitality'])) {
    return CategoryArt.hotel;
  }
  if (has(['travel', 'ticket', 'tour', 'airline'])) {
    return CategoryArt.travel;
  }
  if (has(['deliver', 'freight', 'shipping', 'courier', 'logist', 'supply'])) {
    return CategoryArt.delivery;
  }
  if (has(['warehouse', 'inventor', 'stock'])) {
    return CategoryArt.warehouse;
  }
  if (has(['secur', 'guard'])) {
    return CategoryArt.security;
  }
  if (has(['driver', 'transport', 'taxi', 'vehicle'])) {
    return CategoryArt.car;
  }
  if (has(['beauty', 'salon', 'spa', 'hair', 'nail', 'makeup', 'massage'])) {
    return CategoryArt.beauty;
  }
  if (has(['estate', 'property'])) {
    return CategoryArt.house;
  }
  if (has(['technician', 'mechanic', 'maintenance', 'repair', 'electric'])) {
    return CategoryArt.wrench;
  }
  if (has(['quality', 'inspect']) || word(['qc', 'qa'])) {
    return CategoryArt.quality;
  }
  if (has(['software', 'develop', 'program', 'technology', 'information']) ||
      word(['it', 'tech'])) {
    if (!has(['sale', 'business'])) {
      return CategoryArt.code;
    }
  }
  if (has(['construct', 'architect', 'civil', 'engineer'])) {
    return CategoryArt.helmet;
  }
  if (has(['manufactur', 'factory', 'production', 'garment'])) {
    return CategoryArt.factory;
  }
  if (has(['legal', 'lawyer', 'law'])) {
    return CategoryArt.legal;
  }
  if (has(['purchas', 'merchandis', 'procure', 'buyer'])) {
    return CategoryArt.cart;
  }
  if (has(['audit', 'tax'])) {
    return CategoryArt.calculator;
  }
  if (has(['consult', 'advis'])) {
    return CategoryArt.idea;
  }
  if (has(['project'])) {
    return CategoryArt.project;
  }
  if (has(['bank', 'insurance', 'microfinance'])) {
    return CategoryArt.bank;
  }
  if (has(['financ', 'account'])) {
    return CategoryArt.finance;
  }
  if (has(['sale', 'business'])) {
    return CategoryArt.sales;
  }
  if (has(['market'])) {
    return CategoryArt.marketing;
  }
  if (has(['human', 'recruit']) || word(['hr'])) {
    return CategoryArt.people;
  }
  if (has(['secretar', 'assistant', 'admin', 'office', 'clerk'])) {
    return CategoryArt.admin;
  }
  if (has(['operat'])) {
    return CategoryArt.operations;
  }
  if (has(['internship']) || word(['intern', 'trainee'])) {
    return CategoryArt.badge;
  }
  if (has(['experience', 'fresh', 'graduate', 'entry'])) {
    return CategoryArt.sprout;
  }
  if (word(['part', 'parttime'])) {
    return CategoryArt.clock;
  }
  if (has(['night', 'shift'])) {
    return CategoryArt.night;
  }
  if (has(['health', 'medic', 'nurs', 'doctor', 'pharma', 'clinic'])) {
    return CategoryArt.health;
  }
  if (has(['educat', 'teach', 'training', 'tutor'])) {
    return CategoryArt.education;
  }
  if (has(['customer', 'support', 'service'])) {
    return CategoryArt.support;
  }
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
  late final JobPager pager =
      JobPager(context.read<AppState>().api, category: widget.category.name)
        ..location = context.read<AppState>().jobLocation
        ..addListener(_update);
  late final AppState _st = context.read<AppState>();

  /// Follow the remembered city: reload when it changes anywhere in the app.
  void _locationChanged() {
    if (!mounted || pager.location == _st.jobLocation) return;
    pager.location = _st.jobLocation;
    pager.refresh();
  }

  void _update() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _st.addListener(_locationChanged);
    pager.refresh();
  }

  @override
  void dispose() {
    _st.removeListener(_locationChanged);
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
                    padding: const EdgeInsets.fromLTRB(20, 0, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            pager.loaded && pager.error == null
                                ? t('Open jobs ({n})', {'n': pager.total})
                                : t('Open jobs'),
                            style: tSub,
                          ),
                        ),
                        const LocationButton(),
                      ],
                    ),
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
                  LightGlassButton(
                    icon: Icons.arrow_back_ios_new_rounded,
                    tooltip: t('Back'),
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      categoryLabel(widget.category.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tH2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
