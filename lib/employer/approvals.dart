import 'package:flutter/material.dart';

import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'applicant.dart';
import 'employer_api.dart';
import 'parts.dart';

/// Job requests and offers waiting for this person's decision.
class ApprovalsScreen extends StatefulWidget {
  const ApprovalsScreen({super.key, required this.company});
  final EmployerCompany company;
  @override
  State<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends State<ApprovalsScreen> with EmployerData {
  late Approvals list;

  /// Pending job requests with their reason and salary, by id.
  Map<String, Map<String, dynamic>> requests = const {};
  bool busy = false;

  String get org => widget.company.id;

  @override
  Future<VoidCallback> fetch() async {
    final a = await api.approvals(org);
    final full = a.requests.isEmpty ? const <Map<String, dynamic>>[] : await api.requisitions(org);
    return () {
      list = a;
      requests = {for (final r in full) '${r['id']}': r};
    };
  }

  Future<void> _decide(String kind, String id, bool approve, String what) async {
    final offer = kind == 'offers';
    final note = await askText(
      context,
      title: approve
          ? (offer ? t('Approve and email this offer to the candidate?') : t('Approve “{what}”?', {'what': what}))
          : t('Reject “{what}”?', {'what': what}),
      hint: t('Note (optional)'),
      action: approve ? t('Approve') : t('Reject'),
      optional: true,
      danger: !approve,
    );
    if (note == null || !mounted) return;
    setState(() => busy = true);
    await change(() => api.decide(org, kind, id, approve: approve, note: note), approve ? t('Approved.') : t('Rejected.'));
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: plainBar(t('Approvals')),
    body: whenLoaded(
      () => RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            if (list.count == 0)
              EmptyState(icon: Icons.fact_check_outlined, title: t('Nothing to approve'), body: t('Job requests and offers waiting for you will show here.')),
            if (list.offers.isNotEmpty) SectionTitle(t('Offers')),
            for (final o in list.offers)
              _card(
                '${o['candidateName']}',
                ['${o['positionTitle']}', money(o['salary'], o['currency'])],
                null,
                (ok) => _decide('offers', '${o['id']}', ok, '${o['candidateName']}'),
                onOpen: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ApplicantScreen(company: widget.company, id: '${o['applicationId']}')),
                ),
              ),
            if (list.requests.isNotEmpty) SectionTitle(t('Job requests')),
            for (final r in list.requests) _request(r, requests['${r['id']}'] ?? const {}),
          ],
        ),
      ),
    ),
  );

  Widget _request(Map<String, dynamic> r, Map<String, dynamic> full) {
    final pay = [for (final k in const ['salaryMin', 'salaryMax']) money(full[k], full['currency'])].where((x) => x.isNotEmpty).toSet().join(' – ');
    return _card(
      '${r['roleTitle']}',
      [t('People needed: {n}', {'n': r['headcount']}), '${full['departmentName'] ?? ''}', pay, '${full['requestedByName'] ?? ''}'],
      full['reason'] as String?,
      (ok) => _decide('requisitions', '${r['id']}', ok, '${r['roleTitle']}'),
    );
  }

  Widget _card(String title, List<String> facts, String? text, void Function(bool ok) decide, {VoidCallback? onOpen}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: ECard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              if (onOpen != null) const Icon(Icons.chevron_right_rounded, color: XC.ink3),
            ],
          ),
          Text(facts.where((x) => x.isNotEmpty).join(' · '), style: tSub),
          if (text != null && text.trim().isNotEmpty) ...[const SizedBox(height: 8), Text(text.trim(), style: const TextStyle(height: 1.45))],
          const SizedBox(height: 12),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: XC.red),
                  onPressed: busy ? null : () => decide(false),
                  child: Text(t('Reject')),
                ),
              ),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: XC.green),
                  onPressed: busy ? null : () => decide(true),
                  child: Text(t('Approve')),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
