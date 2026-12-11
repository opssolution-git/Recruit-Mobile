import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;

import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'applicant.dart';
import 'employer_api.dart';
import 'parts.dart';

/// Applicants on their own page: new ones, or one job's.
class ApplicantsScreen extends StatelessWidget {
  const ApplicantsScreen({super.key, required this.company, required this.title, this.jobId, this.onlyNew = false});
  final EmployerCompany company;
  final String title;
  final String? jobId;
  final bool onlyNew;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: plainBar(title),
    body: ApplicantList(company: company, jobId: jobId, onlyNew: onlyNew, page: true),
  );
}

/// Applicants with search, pipeline steps and sorting. The Candidates tab, or inside [ApplicantsScreen].
class ApplicantList extends StatefulWidget {
  const ApplicantList({super.key, required this.company, this.jobId, this.onlyNew = false, this.page = false});
  final EmployerCompany company;
  final String? jobId;
  final bool onlyNew, page;
  @override
  State<ApplicantList> createState() => _ApplicantListState();
}

class _ApplicantListState extends State<ApplicantList> with EmployerData {
  final _search = TextEditingController();
  Timer? _typing;
  List<Applicant> items = const [];
  List<Stage> stages = const [];
  bool more = false, loadingMore = false;
  bool busy = false;

  late bool onlyNew = widget.onlyNew;
  String? stageKey;
  String sort = 'newest';

  Future<({List<Applicant> items, bool hasMore, int? total})> _page(int offset, int limit) => api.applicants(
    widget.company.id,
    q: _search.text,
    stageKey: stageKey,
    jobId: widget.jobId,
    onlyNew: onlyNew,
    sort: sort,
    offset: offset,
    limit: limit,
  );

  @override
  Future<VoidCallback> fetch() async {
    final (page, s) = await (
      // A reload after a change keeps as many rows as were already on screen.
      _page(0, items.length.clamp(30, 100)),
      stages.isEmpty ? api.stages(widget.company.id) : Future.value(stages),
    ).wait;
    return () {
      items = page.items;
      more = page.hasMore;
      stages = s;
    };
  }

  /// Another filter: start from the first page.
  Future<void> _filter(VoidCallback f) async {
    setState(() {
      f();
      items = const [];
      busy = true;
    });
    await load();
    if (mounted) setState(() => busy = false);
  }

  Future<void> _more() async {
    if (!more || loadingMore || busy) return;
    loadingMore = true;
    final before = items;
    try {
      final page = await _page(before.length, 30);
      // A new search or reload replaced the list meanwhile: drop this page.
      if (!mounted || !identical(before, items)) return;
      final known = {for (final a in before) a.id};
      setState(() {
        items = [...before, ...page.items.where((a) => !known.contains(a.id))];
        more = page.hasMore && page.items.isNotEmpty;
      });
    } catch (_) {
      // Scrolling again retries.
    } finally {
      loadingMore = false;
    }
  }

  void _typed(String _) {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _filter(() {});
    });
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!widget.page)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
          child: Text(t('Candidates'), style: tTitle),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: _typed,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(hintText: t('Name, email or skill'), prefixIcon: const Icon(Icons.search_rounded, color: XC.ink3)),
              ),
            ),
            const SizedBox(width: 10),
            PopupMenuButton<String>(
              tooltip: t('Sort'),
              onSelected: (s) => _filter(() => sort = s),
              itemBuilder: (_) => [
                for (final (id, label) in [('newest', t('Newest first')), ('oldest', t('Oldest first')), ('best_match', t('Best match first'))])
                  CheckedPopupMenuItem(value: id, checked: sort == id, child: Text(label)),
              ],
              child: GlassPress(
                scale: 1.1,
                child: SizedBox.square(
                  dimension: 46,
                  child: Glass(
                    shape: BoxShape.circle,
                    strength: 2.4,
                    child: GlassTouchLight(
                      child: Center(child: Icon(CupertinoIcons.arrow_up_arrow_down, size: 21, color: sort == 'newest' ? kSky : XC.primaryDark)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      PickRow(
        children: [
          Pick(
            label: t('All'),
            selected: !onlyNew && stageKey == null,
            onTap: () => _filter(() {
              onlyNew = false;
              stageKey = null;
            }),
          ),
          Pick(
            label: t('Not seen yet'),
            selected: onlyNew,
            onTap: () => _filter(() {
              onlyNew = true;
              stageKey = null;
            }),
          ),
          for (final s in stages)
            Pick(
              label: s.name,
              selected: stageKey == s.key,
              onTap: () => _filter(() {
                stageKey = s.key;
                onlyNew = false;
              }),
            ),
        ],
      ),
      const SizedBox(height: 10),
      Expanded(child: busy ? const Center(child: CircularProgressIndicator()) : whenLoaded(_list)),
    ],
  );

  Widget _list() => RefreshIndicator(
    onRefresh: load,
    child: items.isEmpty
        ? ListView(
            children: [
              EmptyState(
                icon: Icons.people_outline_rounded,
                title: t('No candidates here'),
                body: _search.text.trim().isEmpty ? t('People who apply will show here.') : t('Try another name or skill.'),
              ),
            ],
          )
        : NotificationListener<ScrollNotification>(
            onNotification: (s) {
              if (s.metrics.axis == Axis.vertical && s.metrics.extentAfter < 400) _more();
              return false;
            },
            child: ListView.builder(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(16, 0, 16, widget.page ? 40 : 130),
              itemCount: items.length + (more ? 1 : 0),
              itemBuilder: (_, i) => i == items.length
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
                    )
                  : ApplicantCard(key: ValueKey(items[i].id), company: widget.company, applicant: items[i], showJob: widget.jobId == null),
            ),
          ),
  );
}

/// One applicant in a list; opens the full application.
class ApplicantCard extends StatelessWidget {
  const ApplicantCard({super.key, required this.company, required this.applicant, this.showJob = true});
  final EmployerCompany company;
  final Applicant applicant;
  final bool showJob;

  @override
  Widget build(BuildContext context) {
    final a = applicant;
    final line = showJob ? a.jobTitle : a.headline ?? a.location ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ECard(
        padding: const EdgeInsets.all(14),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ApplicantScreen(company: company, id: a.id))),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ApplicantAvatar(company: company, applicationId: a.id, name: a.name, hasPhoto: a.hasPhoto),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          a.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15.5, fontWeight: a.viewed ? FontWeight.w600 : FontWeight.w800),
                        ),
                      ),
                      if (!a.viewed)
                        Container(
                          width: 9,
                          height: 9,
                          margin: const EdgeInsets.only(left: 8),
                          decoration: const BoxDecoration(color: XC.primary, shape: BoxShape.circle),
                        ),
                    ],
                  ),
                  if (line.isNotEmpty) Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: tSub),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Tag(a.stageName, fg: XC.primaryDark, bg: XC.primarySoft),
                      if (a.aiMatch case final m?) Tag(t('AI match {n}%', {'n': m}), fg: scoreColors(m).$1, bg: scoreColors(m).$2),
                      if (a.review.pending) Tag(t('Needs manager review'), fg: XC.orange, bg: XC.orangeSoft),
                      if (a.doNotHire) Tag(t('Do not hire'), fg: XC.red, bg: XC.redSoft),
                    ],
                  ),
                  if (a.appliedAt != null) ...[const SizedBox(height: 6), Text(t('Applied {date}', {'date': dayLabel(a.appliedAt!)}), style: tSmall)],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
