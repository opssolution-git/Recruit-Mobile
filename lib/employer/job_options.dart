import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';

import '../api.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'employer_api.dart';
import 'job_select.dart';
import 'job_choices.dart';
import 'job_chip.dart';
import 'job_question_draft.dart';
export 'job_question_draft.dart';

/// Controllers live with the create screen, including when sections are closed.
class JobCreateOptions {
  final departmentName = TextEditingController(), industry = TextEditingController(), map = TextEditingController();
  final questions = <InterviewQuestionDraft>[];
  final _removedQuestions = <InterviewQuestionDraft>[];
  final recruiters = <String>{}, openTo = <String>{};
  final labels = <String>{'onsite'};
  String? departmentId;
  String flow = 'review', interviewMode = 'video';
  bool showMap = true, managerReview = false;
  int perCandidate = 5;
  bool customInterviewSettings = false;
  List<InterviewQuestionDraft> get chosenQuestions => questions.where((q) => q.selected && q.complete).toList();
  DateTime? startsAt;

  void toggleLabel(String value) {
    if (labels.remove(value)) return;
    if (['onsite', 'remote', 'hybrid'].contains(value)) labels.removeWhere((label) => ['onsite', 'remote', 'hybrid'].contains(label));
    labels.add(value);
  }

  void removeInterview(InterviewQuestionDraft q) {
    questions.remove(q);
    _removedQuestions.add(q);
  }

  String? validate(DateTime? closes, bool publish, {bool detailsOnly = false}) {
    if (map.text.trim().isNotEmpty && !isJobMapUrl(map.text)) return t('Enter a valid HTTPS Google Maps link.');
    if (startsAt != null && startsAt!.isBefore(DateUtils.dateOnly(DateTime.now().toUtc().add(const Duration(hours: 7))))) return t('Choose a posting date today or later.');
    if (recruiters.length > 20) return t('Select up to 20 team members.');
    if (startsAt != null && closes != null && closes.isBefore(startsAt!)) return t('Closing date must be on or after the posting date.');
    if (detailsOnly) return null;
    final keys = chosenQuestions.map((q) => questionKey(q.en.text)).toSet();
    if (keys.length != chosenQuestions.length) return t('Interview questions must be different.');
    if ((customInterviewSettings || questions.isNotEmpty) && chosenQuestions.length < perCandidate) {
      return t('Add at least {n} interview questions or lower the question count.', {'n': perCandidate});
    }
    if (publish && flow == 'ai_interview' && chosenQuestions.length < perCandidate) return t('Add at least {n} interview questions before publishing.', {'n': perCandidate});
    return null;
  }

  Map<String, dynamic> toJson() => {
    'departmentId': departmentId,
    if (departmentId == null && departmentName.text.trim().isNotEmpty) 'departmentName': departmentName.text.trim(),
    'industry': industry.text.trim(),
    'mapUrl': map.text.trim().isEmpty ? null : map.text.trim(),
    'showLocation': true,
    'showMap': showMap,
    'managerReview': managerReview,
    'recruiterIds': recruiters.toList(),
    'openTo': openTo.toList(),
    'labels': labels.toList(),
    'hiringFlow': flow,
    'aiInterviewMode': interviewMode,
    if (startsAt != null) 'startsAt': jobDate(startsAt!),
    'screeningQuestions': <Object>[],
  };

  void dispose() {
    for (final c in [departmentName, industry, map]) {
      c.dispose();
    }
    for (final q in [...questions, ..._removedQuestions]) {
      q.dispose();
    }
  }
}

String jobDate(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Mirrors the API's Google Maps URL allowlist.
bool isJobMapUrl(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null || uri.scheme != 'https') return false;
  if (uri.host == 'maps.app.goo.gl') return true;
  if (uri.host == 'goo.gl') return uri.path.startsWith('/maps');
  const tld = r'(?:com|[a-z]{2}|co\.[a-z]{2}|com\.[a-z]{2})';
  return RegExp('^maps\\.google\\.$tld\$').hasMatch(uri.host) || (RegExp('^(?:www\\.)?google\\.$tld\$').hasMatch(uri.host) && uri.path.startsWith('/maps'));
}

class JobOptionsFields extends StatefulWidget {
  const JobOptionsFields({
    super.key,
    required this.options,
    required this.step,
    required this.api,
    required this.company,
    required this.onChanged,
    required this.positionField,
    required this.employmentField,
    required this.locationField,
    required this.skillsField,
    required this.salaryFields,
    required this.closingField,
    required this.interviewFields,
  });
  final Widget interviewFields;
  final Widget positionField, employmentField, locationField, skillsField, salaryFields, closingField;
  final JobCreateOptions options;
  final int step;
  final Api api;
  final EmployerCompany company;
  final VoidCallback onChanged;
  @override
  State<JobOptionsFields> createState() => _JobOptionsFieldsState();
}

class _JobOptionsFieldsState extends State<JobOptionsFields> {
  JobCreateOptions get o => widget.options;
  List<Map<String, dynamic>> departments = [];
  List<StaffMember> members = [];
  bool loading = true, failed = false, _industryTouched = false, _autoAssigned = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      failed = false;
    });
    final org = widget.company.id;
    // Preserve the fields that loaded successfully if another optional list fails.
    Future<void> read(Future<void> Function() f) async {
      try {
        await f();
      } catch (_) {
        if (mounted) failed = true;
      }
    }

    await Future.wait([
      read(() async {
        final profile = await widget.api.send('GET', '/employers/$org');
        final data = profile is Map ? profile['data'] : null;
        final industry = data is Map ? data['industry'] : null;
        if (mounted && !_industryTouched && o.industry.text.isEmpty && industry is String) o.industry.text = industry;
      }),
      read(() async {
        final rows = await widget.api.jobDepartments(org);
        if (mounted) departments = rows;
      }),
      read(() async {
        final rows = await widget.api.members(org);
        final seen = <String>{};
        if (mounted) {
          members = rows.where((m) => m.active && ['employer_admin', 'recruiter', 'hiring_manager'].contains(m.j['role']) && seen.add(m.id)).toList();
          if (!_autoAssigned) {
            _autoAssigned = true;
            final id = context.read<AppState>().me?.id;
            if (o.recruiters.isEmpty && members.any((m) => m.id == id)) o.recruiters.add(id!);
          }
        }
      }),
    ]);
    if (mounted) setState(() => loading = false);
  }

  void change(VoidCallback f) {
    setState(f);
    widget.onChanged();
  }

  String? requiredText(String? v) => v == null || v.trim().isEmpty ? t('This field is required.') : null;

  Widget field(TextEditingController c, String label, {int max = 120, int lines = 1, bool required = false, Key? key, String? Function(String?)? validate}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      key: key,
      controller: c,
      decoration: InputDecoration(labelText: label, alignLabelWithHint: lines > 1),
      minLines: lines,
      maxLines: lines,
      maxLength: max,
      validator: validate ?? (required ? requiredText : null),
    ),
  );

  Widget toggle(String label, bool value, ValueChanged<bool> set) =>
      SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(label), value: value, onChanged: (v) => change(() => set(v)));

  Widget section(String title, IconData icon, List<Widget> children) => Card(
    margin: const EdgeInsets.only(top: 14),
    elevation: 0,
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: XC.line),
    ),
    child: ExpansionTile(
      maintainState: true,
      initiallyExpanded: true,
      shape: const Border(),
      collapsedShape: const Border(),
      leading: Icon(icon, color: XC.primary),
      title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
      childrenPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: children,
    ),
  );

  Future<void> postingDate() async {
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    final today = DateTime(now.year, now.month, now.day);
    final selected = await showDatePicker(
      context: context,
      initialDate: o.startsAt != null && !o.startsAt!.isBefore(today) ? o.startsAt! : today,
      firstDate: today,
      lastDate: DateTime(today.year + 5, 12, 31),
    );
    if (selected != null && mounted) change(() => o.startsAt = selected);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 16),

      if (widget.step == 0 && loading) const LinearProgressIndicator(),
      if (widget.step == 0 && failed) ...[
        Text(t('Some company options could not load. You can retry or continue without them.'), style: tSub),
        TextButton(onPressed: loading ? null : _load, child: Text(t('Try again'))),
      ],
      if (widget.step == 0) ...[
        section(t('How do you want to screen applicants?'), Icons.fact_check_outlined, [
          for (final (value, label, hint) in [
            ('review', t('HR review'), t('Apply → HR review → Interview → Offer')),
            ('ai_interview', t('AI interview'), t('Apply → AI interview → Review AI report → Offer')),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: o.flow == value ? XC.primary : XC.line),
                  backgroundColor: o.flow == value ? XC.primarySoft : Colors.white,
                  padding: const EdgeInsets.all(14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => change(() => o.flow = value),
                child: Row(
                  children: [
                    Icon(o.flow == value ? Icons.radio_button_checked : Icons.radio_button_off, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: const TextStyle(fontWeight: FontWeight.w600, color: XC.ink),
                          ),
                          const SizedBox(height: 4),
                          Text(hint, style: const TextStyle(fontSize: 11, color: XC.ink2)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ]),
        const SizedBox(height: 16),
        widget.positionField,
        JobSelectField(
          label: t('Department'),
          value: o.departmentId ?? (o.departmentName.text.isEmpty ? '' : 'name:${o.departmentName.text}'),
          choices: [
            JobChoice('', t('None')),
            for (final d in departments) JobChoice('${d['id']}', '${d['name']}'),
            for (final name in jobDepartments.where((name) => !departments.any((d) => '${d['name']}'.trim().toLowerCase() == name.toLowerCase())))
              JobChoice('name:$name', t(name), keywords: name),
          ],
          enabled: !loading,
          onChanged: (value) => change(() {
            o.departmentId = value.isEmpty || value.startsWith('name:') ? null : value;
            o.departmentName.text = value.startsWith('name:') ? value.substring(5) : '';
          }),
        ),
        const SizedBox(height: 14),
        JobSelectField(
          label: t('Industry'),
          value: o.industry.text,
          choices: [
            JobChoice('', t('None')),
            if (o.industry.text.isNotEmpty && !jobIndustries.contains(o.industry.text)) JobChoice(o.industry.text, o.industry.text),
            for (final industry in jobIndustries) JobChoice(industry, t(industry), keywords: industry),
          ],
          onChanged: (value) => change(() {
            _industryTouched = true;
            o.industry.text = value;
          }),
        ),
        const SizedBox(height: 14),
        widget.employmentField,
        section(t('Location'), Icons.place_outlined, [
          widget.locationField,
          const SizedBox(height: 16),
          field(o.map, t('Google Maps link'), max: 500, validate: (v) => v == null || v.trim().isEmpty || isJobMapUrl(v) ? null : t('Enter a valid HTTPS Google Maps link.')),
          toggle(t('Show map publicly'), o.showMap, (v) => o.showMap = v),
        ]),
        section(t('Skills'), Icons.sell_outlined, [widget.skillsField]),
        section(t('Job labels'), Icons.label_outline, [
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final (id, label, icon, openTo) in [
                  ('urgent', t('Urgent hiring'), Icons.local_fire_department_outlined, false),
                  ('onsite', t('On-site'), Icons.business_outlined, false),
                  ('remote', t('Remote'), Icons.home_outlined, false),
                  ('hybrid', t('Hybrid'), Icons.shuffle_rounded, false),
                  ('fresh_graduate', t('Fresh graduates welcome'), Icons.school_outlined, false),
                  ('repatriate', t('Repatriate'), Icons.public_rounded, true),
                  ('expatriate', t('Expat OK'), Icons.public_rounded, true),
                ])
                  JobToggleChip(
                    label: label,
                    icon: icon,
                    urgent: id == 'urgent',
                    selected: (openTo ? o.openTo : o.labels).contains(id),
                    onChanged: (_) => change(() {
                      if (openTo) {
                        if (!o.openTo.remove(id)) o.openTo.add(id);
                      } else {
                        o.toggleLabel(id);
                      }
                    }),
                  ),
              ],
            ),
          ),
        ]),
        if (loading || members.isNotEmpty)
          section(t('Notify when someone applies'), Icons.groups_outlined, [
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final m in members)
                    JobToggleChip(
                      label: '${m.name} · ${m.roleLabel}',
                      icon: Icons.person_add_alt_1_outlined,
                      selected: o.recruiters.contains(m.id),
                      onChanged: (_) => change(() {
                        if (!o.recruiters.remove(m.id)) o.recruiters.add(m.id);
                      }),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: XC.line),
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: CheckboxListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(t('Hiring manager reviews new applicants'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                subtitle: Text(t('New applicants go to Auto-Screen and wait for an OK or No with a note. HR can still move them at any time.'), style: tSmall),
                value: o.managerReview,
                onChanged: (v) => change(() => o.managerReview = v!),
              ),
            ),
          ]),
        section(t('Salary'), Icons.payments_outlined, [widget.salaryFields]),
        section(t('Posting dates'), Icons.calendar_month_outlined, [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t('Start date')),
            subtitle: Text(o.startsAt == null ? t('Immediately when published') : shortDate(o.startsAt!)),
            onTap: postingDate,
            trailing: o.startsAt == null
                ? const Icon(Icons.chevron_right_rounded)
                : IconButton(tooltip: t('Clear'), icon: const Icon(Icons.close_rounded), onPressed: () => change(() => o.startsAt = null)),
          ),
          widget.closingField,
          Text(t('Posting dates use Cambodia time.'), style: tSmall),
        ]),
      ],
      if (widget.step == 2)
        section(t('AI interview questions'), Icons.video_camera_front_outlined, [
          if (o.flow == 'ai_interview') ...[
            JobSelectField(
              value: o.interviewMode,
              label: t('Interview mode'),
              clearable: false,
              choices: [JobChoice('video', t('Video')), JobChoice('voice', t('Voice'))],
              onChanged: (v) => change(() => o.interviewMode = v),
            ),
            const SizedBox(height: 14),
          ],
          widget.interviewFields,
        ]),
    ],
  );
}
