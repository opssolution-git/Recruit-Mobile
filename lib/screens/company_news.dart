import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'companies.dart' show openCompany;

/// Company news: one company's posts, or (with no [company]) posts from every company.
class CompanyNewsScreen extends StatefulWidget {
  const CompanyNewsScreen({super.key, this.company});
  final Company? company;
  @override
  State<CompanyNewsScreen> createState() => _CompanyNewsScreenState();
}

class _CompanyNewsScreenState extends State<CompanyNewsScreen> {
  final posts = <ActivityPost>[];
  bool loading = false, done = false;
  String? error, _cursor;

  /// Keeps the shuffled all-companies order steady while paging.
  final _seed = List.generate(16, (_) => Random().nextInt(256).toRadixString(16).padLeft(2, '0')).join();

  Api get api => context.read<AppState>().api;

  @override
  void initState() {
    super.initState();
    _more();
  }

  Future<void> _refresh() async {
    setState(() {
      posts.clear();
      done = false;
      _cursor = null;
      error = null;
    });
    await _more();
  }

  Future<void> _more() async {
    if (loading || done) return;
    setState(() => loading = true);
    try {
      final c = widget.company;
      if (c != null) {
        final r = await api.companyPosts(c.slug, offset: posts.length);
        posts.addAll(r.posts);
        done = !r.hasMore;
      } else {
        final r = await api.activityFeed(_seed, cursor: _cursor);
        posts.addAll(r.posts);
        _cursor = r.next;
        done = r.next == null;
      }
      error = null;
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: XC.bg,
    appBar: AppBar(
      backgroundColor: XC.bg,
      surfaceTintColor: Colors.transparent,
      title: Text(widget.company == null ? t('Company news') : t('News from {name}', {'name': widget.company!.name}), style: tH2),
    ),
    body: RefreshIndicator(
      onRefresh: _refresh,
      child: posts.isEmpty
          ? ListView(
              children: [
                if (loading)
                  const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)))
                else if (error != null)
                  EmptyState(
                    icon: Icons.wifi_off_rounded,
                    title: t('Couldn’t load news'),
                    body: error,
                    action: OutlinedButton(onPressed: _refresh, child: Text(t('Try again'))),
                  )
                else
                  EmptyState(icon: Icons.campaign_outlined, title: t('No news yet'), body: t('Companies share updates and photos here.')),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
              itemCount: posts.length + (done ? 0 : 1),
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                if (i >= posts.length) {
                  // Load the next page after this frame, and only once per failure (tap to retry).
                  if (error == null && !loading) WidgetsBinding.instance.addPostFrameCallback((_) => _more());
                  return error != null
                      ? Center(child: TextButton(onPressed: _more, child: Text(t('Try again'))))
                      : const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)));
                }
                return PostCard(post: posts[i], showCompany: widget.company == null);
              },
            ),
    ),
  );
}

/// One news post: company (in the all-companies feed), text, photos and date.
class PostCard extends StatefulWidget {
  const PostCard({super.key, required this.post, this.showCompany = false});
  final ActivityPost post;
  final bool showCompany;
  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool expanded = false;

  void _openPhoto(int start) => Navigator.of(context).push(
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => _Photos(urls: widget.post.photos, start: start)),
  );

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final c = p.company;
    final long = p.body.length > 240 || '\n'.allMatches(p.body).length > 4;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: XC.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: XC.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showCompany && c != null) ...[
            GestureDetector(
              onTap: () => openCompany(context, c),
              child: Row(
                children: [
                  CompanyLogo(company: c, size: 36, badge: false),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  if (p.createdAt != null) Text(shortDate(p.createdAt!), style: tSmall),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ] else if (p.createdAt != null) ...[
            Text(shortDate(p.createdAt!), style: tSmall),
            const SizedBox(height: 6),
          ],
          if (p.body.trim().isNotEmpty)
            GestureDetector(
              onTap: long ? () => setState(() => expanded = !expanded) : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.body.trim(),
                    maxLines: expanded ? null : 5,
                    overflow: expanded ? null : TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14.5, height: 1.5),
                  ),
                  if (long)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(expanded ? t('Show less') : t('Show more'), style: const TextStyle(color: XC.primary, fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
            ),
          if (p.photos.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: p.photos.length == 1 ? 200 : 150,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: p.photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => _openPhoto(i),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.network(
                      p.photos[i],
                      fit: BoxFit.cover,
                      width: p.photos.length == 1 ? MediaQuery.sizeOf(context).width - 60 : 200,
                      errorBuilder: (_, _, _) => Container(width: 150, color: XC.bg, child: const Icon(Icons.broken_image_outlined, color: XC.ink3)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Full-screen photos: swipe between them, pinch to zoom.
class _Photos extends StatelessWidget {
  const _Photos({required this.urls, required this.start});
  final List<String> urls;
  final int start;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
    body: PageView.builder(
      controller: PageController(initialPage: start),
      itemCount: urls.length,
      itemBuilder: (_, i) => InteractiveViewer(child: Center(child: Image.network(urls[i], fit: BoxFit.contain))),
    ),
  );
}
