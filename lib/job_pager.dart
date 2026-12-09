import 'package:flutter/foundation.dart';

import 'api.dart';

/// Loads a job list page by page (explore, search, a company's jobs).
class JobPager extends ChangeNotifier {
  JobPager(this.api, {this.q, this.company, this.category, this.location, this.industry, this.sort = 'new'});
  final Api api;
  String? q;
  /// Filters; change them, then [search] or [refresh].
  String? company, category, location, industry;
  String sort;

  List<Job> jobs = [];
  int total = 0;
  int _page = 0;
  bool loading = false;
  bool loaded = false;
  String? error;

  /// A new search is on its way; [jobs] still shows the last results.
  bool searching = false;

  /// Bumped by every refresh, so a slow old answer can't replace a newer one.
  int _run = 0;

  bool get hasMore => jobs.length < total;

  Future<void> refresh() async {
    _page = 0;
    jobs = [];
    total = 0;
    loaded = false;
    error = null;
    _run++;
    loading = false;
    await more();
  }

  /// Search for [query] while keeping the current results on screen until the
  /// new ones arrive (no flash of empty cards on every key press).
  Future<void> search(String query) async {
    q = query;
    final run = ++_run;
    searching = true;
    notifyListeners();
    try {
      final p = await api.jobs(q: q, company: company, category: category, location: location, industry: industry, sort: sort, page: 1);
      if (run != _run) return;
      _page = p.page;
      jobs = p.jobs;
      total = p.jobs.isEmpty ? 0 : p.total;
      error = null;
    } catch (e) {
      if (run != _run) return;
      error = '$e';
      jobs = [];
      total = 0;
    }
    searching = false;
    loading = false;
    loaded = true;
    notifyListeners();
  }

  Future<void> more() async {
    if (loading || searching || (loaded && !hasMore)) return;
    final run = _run;
    loading = true;
    notifyListeners();
    try {
      final p = await api.jobs(q: q, company: company, category: category, location: location, industry: industry, sort: sort, page: _page + 1);
      if (run != _run) return;
      _page = p.page;
      final seen = {for (final j in jobs) j.id};
      jobs = [...jobs, ...p.jobs.where((j) => !seen.contains(j.id))];
      total = p.jobs.isEmpty ? jobs.length : p.total;
      error = null;
    } catch (e) {
      if (run != _run) return;
      error = '$e';
    }
    loading = false;
    loaded = true;
    notifyListeners();
  }
}
