import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../widgets.dart';
import 'ai_report.dart';
import 'applicant.dart';
import 'approvals.dart';
import 'employer_api.dart';
import 'jobs.dart';

/// Opens a notification's website link (/dashboard/...) as a screen of the app.
///
/// Notifications do not say which company they are about, so someone in several companies
/// gets the first one that has the record, starting with the company on screen.
Future<void> openEmployerLink(BuildContext context, String link) async {
  final st = context.read<AppState>();
  final nav = Navigator.of(context);
  final current = st.company;
  if (current == null) return;
  final companies = [current, ...?st.companies?.where((c) => c.id != current.id)];

  Future<void> open(EmployerCompany company, Widget page) async {
    await st.switchCompany(company);
    if (nav.mounted) nav.push(MaterialPageRoute<void>(builder: (_) => page));
  }

  /// The company where [find] works; an unknown record is 403 or 404 in the others.
  Future<EmployerCompany> owner(Future<void> Function(String org) find) async {
    if (companies.length == 1) return current;
    for (final c in companies) {
      try {
        await find(c.id);
        return c;
      } on ApiException catch (e) {
        if (e.status != 403 && e.status != 404) rethrow;
      }
    }
    return current;
  }

  String? idIn(String pattern) => RegExp(pattern).firstMatch(link)?.group(1);
  final application = idIn(r'^/dashboard/(?:candidates|review)/([\w-]+)');
  final ai = idIn(r'^/dashboard/interviews/ai/([\w-]+)');
  final job = idIn(r'^/dashboard/jobs/([\w-]+)');

  await guard(context, () async {
    if (application != null) {
      final c = await owner((org) => st.api.application(org, application));
      await open(c, ApplicantScreen(company: c, id: application));
    } else if (ai != null) {
      final c = await owner((org) => st.api.aiReport(org, ai));
      await open(c, AiReportScreen(company: c, id: ai));
    } else if (job != null) {
      for (final c in companies) {
        final found = (await st.api.employerJobs(c.id)).where((j) => j.id == job).firstOrNull;
        if (found != null) return open(c, JobScreen(company: c, job: found));
      }
    } else if (link.startsWith('/dashboard/approvals')) {
      for (final c in companies.where((c) => c.canApprove)) {
        if ((await st.api.approvals(c.id)).count > 0) return open(c, ApprovalsScreen(company: c));
      }
      if (current.canApprove) await open(current, ApprovalsScreen(company: current));
    } else if (context.mounted) {
      await openUrl(context, '$apiBase$link');
    }
  });
}
