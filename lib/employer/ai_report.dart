import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'applicant.dart';
import 'employer_api.dart';
import 'interviews.dart' show interviewTag;
import 'parts.dart';

String aiDecisionLabel(String d) => switch (d) {
  'advance' => t('Move forward'),
  'hold' => t('Keep on hold'),
  _ => t('Not moving forward'),
};

/// An AI interview: score, summary, answers, and the person's decision.
class AiReportScreen extends StatefulWidget {
  const AiReportScreen({super.key, required this.company, required this.id});
  final EmployerCompany company;
  final String id;
  @override
  State<AiReportScreen> createState() => _AiReportScreenState();
}

class _AiReportScreenState extends State<AiReportScreen> with EmployerData {
  late AiReport report;
  bool busy = false;

  @override
  Future<VoidCallback> fetch() async {
    final r = await api.aiReport(widget.company.id, widget.id);
    return () => report = r;
  }

  Future<void> _decide(String decision) async {
    final note = await askText(
      context,
      title: aiDecisionLabel(decision),
      hint: t('Why? (optional)'),
      action: t('Confirm'),
      optional: true,
      danger: decision == 'not_moving_forward',
    );
    if (note == null || !mounted) return;
    setState(() => busy = true);
    await change(() => api.decideAiInterview(widget.company.id, widget.id, decision, note.isEmpty ? null : note), t('Decision saved.'));
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: plainBar(t('AI interview')),
    body: whenLoaded(
      () => RefreshIndicator(
        onRefresh: load,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: _content()),
      ),
    ),
  );

  List<Widget> _content() {
    final r = report, p = r.percent;
    return [
      ECard(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ApplicantScreen(company: widget.company, id: r.applicationId)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.candidate, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  Text(r.job, style: tSub),
                  const SizedBox(height: 8),
                  interviewTag(r.status),
                  if (r.completedAt != null) ...[const SizedBox(height: 4), Text(dayTime(r.completedAt!), style: tSmall)],
                ],
              ),
            ),
            if (p != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: scoreColors(p).$2, borderRadius: BorderRadius.circular(16)),
                child: Text(
                  '$p%',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: scoreColors(p).$1),
                ),
              ),
          ],
        ),
      ),
      if (r.status == 'completed') ...[
        SectionTitle(t('Your decision')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in const ['advance', 'hold', 'not_moving_forward'])
              Pick(label: aiDecisionLabel(d), selected: r.decision == d, onTap: () => busy ? null : _decide(d)),
          ],
        ),
        if (r.decisionNote != null) Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 0), child: Text(r.decisionNote!, style: tSub)),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(t('This records your decision. Move the candidate to another step on their page.'), style: tSmall),
        ),
      ],
      if (r.summary != null) ...[
        SectionTitle(t('AI summary')),
        ECard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.summary!, style: const TextStyle(height: 1.5)),
              const SizedBox(height: 8),
              Text(t('AI advice only. A person always decides.'), style: tSmall),
            ],
          ),
        ),
      ],
      if (r.status == 'completed' && r.leftWindow > 0)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: ECard(
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded, color: XC.orange, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(t('Left the interview window {n} times', {'n': r.leftWindow}), style: tSub)),
              ],
            ),
          ),
        ),
      if (r.scores.any((s) => (s['humanScore'] ?? s['aiScore']) != null)) ...[
        SectionTitle(t('Scores')),
        ECard(child: Column(children: [for (final s in r.scores) _score(s)])),
      ],
      if (r.turns.isNotEmpty) ...[
        SectionTitle(t('Questions and answers')),
        for (final turn in r.turns) _turn(turn),
      ],
      const SizedBox(height: 14),
      OutlinedButton.icon(
        onPressed: () => openUrl(context, '$apiBase/dashboard/interviews/ai/${widget.id}'),
        icon: const Icon(Icons.play_circle_outline_rounded, size: 19),
        label: Text(t('Watch the recording on the website')),
      ),
    ];
  }

  Widget _score(Map<String, dynamic> s) {
    final value = num.tryParse('${s['humanScore'] ?? s['aiScore'] ?? ''}'), p = percentOf(value, s['maxScore']);
    final evidence = '${s['evidence'] ?? ''}'.trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('${s['name']}', style: const TextStyle(fontWeight: FontWeight.w600))),
              Text(value == null ? '–' : '${value.round()}/${s['maxScore']}', style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (p ?? 0) / 100,
              minHeight: 6,
              color: p == null ? XC.line : scoreColors(p).$1,
              backgroundColor: const Color(0xFFEDF1F7),
            ),
          ),
          if (evidence.isNotEmpty) ...[const SizedBox(height: 6), Text(evidence, style: tSmall)],
        ],
      ),
    );
  }

  Widget _turn(Map<String, dynamic> turn) {
    final ai = turn['speaker'] == 'ai';
    final text = '${turn['text'] ?? ''}'.trim();
    return Align(
      alignment: ai ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: EdgeInsets.only(bottom: 10, left: ai ? 0 : 36, right: ai ? 36 : 0),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: ai ? Colors.white : XC.primarySoft,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: ai ? XC.line : const Color(0xFFD6E4FF)),
        ),
        child: Text(
          text.isNotEmpty ? text : t('(no text for this answer)'),
          style: TextStyle(height: 1.45, color: text.isEmpty ? XC.ink3 : XC.ink),
        ),
      ),
    );
  }
}
