import 'package:flutter/foundation.dart';

import 'api.dart';

/// Loads a job list page by page (explore, search, a company's jobs).
class JobPager extends ChangeNotifier {
  JobPager(this.api, {this.q, this.company, this.sort = 'new'});
  final Api api;
  String? q;
  final String? company;
  String sort;

  List<Job> jobs = [];
  int total = 0;
  int _page = 0;
  bool loading = false;
  bool loaded = false;
  String? error;

  bool get hasMore => jobs.length < total;

  Future<void> refresh() async {
    _page = 0;
    jobs = [];
    total = 0;
    loaded = false;
    error = null;
    await more();
  }

  Future<void> more() async {
    if (loading || (loaded && !hasMore)) return;
    loading = true;
    notifyListeners();
    try {
      final p = await api.jobs(q: q, company: company, sort: sort, page: _page + 1);
      _page = p.page;
      final seen = {for (final j in jobs) j.id};
      jobs = [...jobs, ...p.jobs.where((j) => !seen.contains(j.id))];
      total = p.jobs.isEmpty ? jobs.length : p.total;
      error = null;
    } catch (e) {
      error = '$e';
    }
    loading = false;
    loaded = true;
    notifyListeners();
  }
}
