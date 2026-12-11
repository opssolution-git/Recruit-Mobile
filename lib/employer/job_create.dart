import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../screens/my_profile.dart' show confirm;
import '../theme.dart';
import '../widgets.dart';
import 'employer_api.dart';
import 'parts.dart';
import 'job_options.dart';
import 'job_location.dart';
import 'job_select.dart';
import 'job_questions.dart';

/// Create a draft, then optionally publish it. Keep its id if publishing fails
/// so retrying never creates a second job.
class CreateJobScreen extends StatefulWidget {
  const CreateJobScreen({super.key, required this.company});
  final EmployerCompany company;

  @override
  State<CreateJobScreen> createState() => _CreateJobScreenState();
}

class _CreateJobScreenState extends State<CreateJobScreen> {
  final _form = GlobalKey<FormState>();
  int _step = 0;
  final _scroll = ScrollController();
  final _title = TextEditingController();
  final _position = TextEditingController();
  final _location = TextEditingController();
  final _description = TextEditingController();
  final _skills = TextEditingController();
  final _min = TextEditingController();
  final _max = TextEditingController();
  final _options = JobCreateOptions();
  final _address = JobAddressDraft();
  final _aiNotes = TextEditingController();
  bool _drafting = false, _generatingQuestions = false;
  bool _questionsSaved = false, _questionWriteUncertain = false;
  late final Lang _language = lang.lang;
  String _type = 'full_time', _currency = 'USD';
  bool _showSalary = false, _busy = false, _dirty = false, _leaving = false, _uncertain = false;
  DateTime? _closes;
  String? _savedId, _error;

  @override
  void dispose() {
    _options.dispose();
    _address.dispose();
    _aiNotes.dispose();
    _scroll.dispose();
    for (final c in [_title, _position, _location, _description, _skills, _min, _max]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) => value == null || value.trim().isEmpty ? t('This field is required.') : null;

  String? _money(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final n = num.tryParse(value.trim());
    return n == null || !n.isFinite || n < 0 || n > 999999999999 ? t('Enter a valid salary amount.') : null;
  }

  Future<void> _draftDescription() async {
    if (_drafting || _busy) return;
    if (_title.text.trim().isEmpty) {
      setState(() => _error = t('Enter a job title before using AI draft.'));
      return;
    }
    setState(() {
      _drafting = true;
      _error = null;
    });
    try {
      if (_description.text.trim().isNotEmpty && await confirm(context, t('Replace the current description with an AI draft?'), t('Replace')) != true) return;
      if (!mounted) return;
      final draft = await context.read<AppState>().api.draftJobDescription(
        widget.company.id,
        title: _title.text.trim(),
        notes: _aiNotes.text.trim(),
        language: _language.name,
        location: _location.text.trim(),
        employmentType: _type,
      );
      if (mounted) {
        _description.text = draft;
        setState(() => _dirty = true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : t('Something went wrong. Please try again.'));
    } finally {
      if (mounted) setState(() => _drafting = false);
    }
  }

  Widget _aiDraftCard() => Container(
    margin: const EdgeInsets.only(bottom: 18),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: XC.primarySoft,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: XC.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.auto_awesome_outlined, size: 18, color: XC.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                t('AI Draft'),
                style: const TextStyle(fontWeight: FontWeight.w600, color: XC.primaryDark),
              ),
            ),
            Flexible(
              child: FilledButton(
                onPressed: _drafting ? null : _draftDescription,
                child: _drafting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(t('Draft with AI')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _aiNotes,
          maxLength: 4000,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(labelText: t('Skills, duties, hours…')),
          onChanged: (_) => setState(() => _dirty = true),
        ),
      ],
    ),
  );

  Future<void> _chooseDate() async {
    // The API interprets calendar dates in Cambodia, regardless of device zone.
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    final today = DateTime(now.year, now.month, now.day);
    final selected = await showDatePicker(
      context: context,
      initialDate: _closes != null && !_closes!.isBefore(today) ? _closes! : today,
      firstDate: today,
      lastDate: DateTime(today.year + 5, 12, 31),
    );
    if (selected != null && mounted) {
      setState(() {
        _closes = selected;
        _dirty = true;
      });
    }
  }

  Future<void> _leave() async {
    if (_busy || _drafting || _generatingQuestions || _leaving) return;
    if (_uncertain) {
      _checkDrafts();
      return;
    }
    if (_dirty && _savedId == null && await confirm(context, t('Discard this job draft?'), t('Discard')) != true) {
      return;
    }
    if (!mounted) return;
    setState(() => _leaving = true);
    // Let PopScope rebuild before attempting to pop.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _checkDrafts() {
    context.read<AppState>().employerChanges.value++;
    setState(() {
      _dirty = false;
      _leaving = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop('draft');
    });
  }

  void _goStep(int step) {
    if (_generatingQuestions) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _step = step;
      _error = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _next() {
    if (_drafting || _generatingQuestions) return;
    if (!_form.currentState!.validate()) return;
    if (_step == 0) {
      final issue = _detailsIssue();
      if (issue != null) {
        setState(() => _error = issue);
        return;
      }
    }
    _goStep(_step + 1);
  }

  String? _detailsIssue() {
    if (_position.text.trim().isEmpty || _address.province.text.trim().isEmpty) return t('This field is required.');
    if (_address.location.length > 200) return t('Keep the complete address within 200 characters.');
    final salaryError = _money(_min.text) ?? _money(_max.text);
    if (salaryError != null) return salaryError;
    final min = num.tryParse(_min.text.trim()), max = num.tryParse(_max.text.trim());
    if (min != null && max != null && max < min) return t('Maximum salary must be at least the minimum.');
    final skills = _skills.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toSet();
    if (skills.length > 15 || skills.any((s) => s.length > 40)) return t('Add up to 15 skills, each 40 characters or fewer.');
    final today = DateUtils.dateOnly(DateTime.now().toUtc().add(const Duration(hours: 7)));
    if (_closes != null && _closes!.isBefore(today)) return t('Choose a closing date today or later.');
    return _options.validate(_closes, false, detailsOnly: true);
  }

  Future<void> _save(bool publish) async {
    if (_busy || _drafting || _generatingQuestions || _uncertain || !widget.company.canManageJobs) return;
    if (_savedId != null && !publish) {
      _finish(false);
      return;
    }
    if (_savedId == null) {
      final issue = _detailsIssue();
      if (issue != null) {
        _goStep(0);
        setState(() => _error = issue);
        return;
      }
    }
    if (_savedId == null && _title.text.trim().isEmpty) {
      _goStep(1);
      setState(() => _error = t('Enter a job title before saving the draft.'));
      return;
    }
    if (_savedId == null && (_position.text.trim().isEmpty || _location.text.trim().isEmpty)) {
      _goStep(0);
      setState(() => _error = t('This field is required.'));
      return;
    }
    if (_savedId == null && !_form.currentState!.validate()) return;
    final optionsError = _options.validate(_closes, publish);
    if (optionsError != null) {
      setState(() => _error = optionsError);
      return;
    }
    if (publish && _questionWriteUncertain) {
      setState(() => _error = t('Your draft is saved. Check interview questions on the website before publishing.'));
      return;
    }
    final min = num.tryParse(_min.text.trim()), max = num.tryParse(_max.text.trim());
    if (_savedId == null && min != null && max != null && max < min) {
      setState(() => _error = t('Maximum salary must be at least the minimum.'));
      return;
    }
    final skills = _skills.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toSet().toList();
    if (_savedId == null && (skills.length > 15 || skills.any((s) => s.length > 40))) {
      setState(() => _error = t('Add up to 15 skills, each 40 characters or fewer.'));
      return;
    }
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    if (_savedId == null && _closes != null && _closes!.isBefore(DateTime(now.year, now.month, now.day))) {
      setState(() => _error = t('Choose a closing date today or later.'));
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final st = context.read<AppState>();
    try {
      if (_savedId == null) {
        _savedId = await st.api.createJob(widget.company.id, {
          'translations': [
            {'language': _language.name, 'title': _title.text.trim(), 'description': _description.text.trim()},
          ],
          'jobFunction': _position.text.trim(),
          'location': _location.text.trim(),
          'employmentType': _type,
          'salaryMin': min,
          'salaryMax': max,
          'currency': _currency,
          'showSalary': _showSalary,
          'skills': skills,
          ..._options.toJson(),
          if (_closes != null) 'closesAt': '${_closes!.year}-${_closes!.month.toString().padLeft(2, '0')}-${_closes!.day.toString().padLeft(2, '0')}',
        });
        st.employerChanges.value++;
      }
      if (!_questionsSaved && _options.chosenQuestions.isNotEmpty && !_questionWriteUncertain) {
        int count;
        try {
          count = await st.api.addJobInterviewQuestions(widget.company.id, _savedId!, _options.chosenQuestions.map((q) => q.toJson()).toList());
          _questionsSaved = true;
        } catch (_) {
          // An append may have committed even if its response was lost.
          _questionWriteUncertain = true;
          rethrow;
        }
        if (count < _options.perCandidate) {
          if (count == 0) {
            _questionWriteUncertain = true;
            throw ApiException(t('Your draft is saved. Check interview questions on the website before publishing.'));
          }
          _options.perCandidate = count;
          throw ApiException(t('Duplicate questions were skipped. The question count is now {n}. Retry to confirm.', {'n': count}), status: 409);
        }
      }
      if (_questionsSaved && _options.chosenQuestions.length >= _options.perCandidate) {
        await st.api.setJobInterviewCount(widget.company.id, _savedId!, _options.perCandidate);
      }
      if (publish) {
        await st.api.setJobOpen(widget.company.id, _savedId!, true);
        st.employerChanges.value++;
      }
      if (mounted) _finish(publish);
    } catch (e) {
      if (!mounted) return;
      final reason = e is ApiException ? e.message : t('Something went wrong. Please try again.');
      setState(() {
        _busy = false;
        // A lost response may follow a committed create. Check the server's
        // drafts before allowing the user to start another post.
        _uncertain = _savedId == null && (e is! ApiException || e.status == null || e.status! < 400 || e.status! >= 500);
        _error = _uncertain
            ? t('The connection was interrupted. Check drafts before creating this job again.')
            : _savedId == null
            ? reason
            : _questionWriteUncertain
            ? t('Your draft is saved. Check interview questions on the website before publishing.')
            : t('Your draft was saved, but publishing failed: {reason}', {'reason': reason});
      });
    }
  }

  void _finish(bool published) {
    setState(() {
      _busy = false;
      _dirty = false;
      _leaving = true;
    });
    toast(context, published ? t('Job published.') : t('Job saved as a draft.'));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(published ? 'open' : 'draft');
    });
  }

  Widget _text(
    TextEditingController controller,
    String label, {
    bool required = false,
    int? limit,
    int lines = 1,
    String? hint,
    String? Function(String?)? validator,
    bool money = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      key: ObjectKey(controller),
      controller: controller,
      decoration: InputDecoration(labelText: label, hintText: hint, alignLabelWithHint: lines > 1),
      maxLength: limit,
      minLines: lines,
      maxLines: lines > 1 ? lines + 4 : 1,
      keyboardType: money ? const TextInputType.numberWithOptions(decimal: true) : (lines > 1 ? TextInputType.multiline : TextInputType.text),
      textCapitalization: money ? TextCapitalization.none : TextCapitalization.sentences,
      validator: validator ?? (required ? _required : null),
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _leaving || (!_busy && !_drafting && !_generatingQuestions && !_dirty),
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _leave();
    },
    child: Scaffold(
      appBar: plainBar(t('Create job')),
      bottomNavigationBar: widget.company.canManageJobs
          ? SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(_error!, style: const TextStyle(color: XC.red)),
                        ),
                      ),
                    const SizedBox(height: 4),
                    if (_step < 2) PrimaryButton(label: t('Next'), onPressed: _busy || _drafting || _generatingQuestions ? null : _next),
                    if (_step > 0 && _savedId == null) TextButton(onPressed: _busy || _drafting || _generatingQuestions ? null : () => _goStep(_step - 1), child: Text(t('Back'))),
                    if (_step == 2)
                      PrimaryButton(label: t('Publish job'), icon: Icons.publish_rounded, busy: _busy, onPressed: _uncertain || _generatingQuestions ? null : () => _save(true)),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy || _drafting || _generatingQuestions
                          ? null
                          : _uncertain
                          ? _checkDrafts
                          : () => _save(false),
                      child: Text(
                        _uncertain
                            ? t('Check drafts')
                            : _savedId == null
                            ? t('Save draft')
                            : t('Keep as draft'),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
      body: !widget.company.canManageJobs
          ? Center(child: Text(t('You don’t have permission to do this.')))
          : SafeArea(
              child: Form(
                key: _form,
                onChanged: () {
                  if (!_dirty) setState(() => _dirty = true);
                },
                child: ListView(
                  controller: _scroll,
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  children: [
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (final (i, label) in [(0, t('Details')), (1, t('Description')), (2, t('Interview questions'))])
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              child: Column(
                                children: [
                                  CircleAvatar(
                                    radius: 15,
                                    backgroundColor: i <= _step ? XC.primary : XC.line,
                                    child: Text('${i + 1}', style: TextStyle(color: i <= _step ? Colors.white : XC.ink2, fontSize: 13)),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    label,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 11, color: i == _step ? XC.primary : XC.ink2, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    AbsorbPointer(
                      absorbing: _busy || _drafting || _generatingQuestions || _savedId != null || _uncertain,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_step == 1) ...[
                            _text(_title, t('Job title'), required: true, limit: 200),
                            _aiDraftCard(),
                            _text(
                              _description,
                              t('Job description'),
                              required: false,
                              lines: 6,
                              limit: 50000,
                              hint: t('Describe the responsibilities, requirements and benefits.'),
                            ),
                          ],
                          JobOptionsFields(
                            key: const ValueKey('job-options'),
                            positionField: _text(_position, t('Position'), required: true, limit: 120),
                            employmentField: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                JobSelectField(
                                  value: _type,
                                  label: t('Employment type'),
                                  clearable: false,
                                  choices: [
                                    for (final type in ['full_time', 'part_time', 'contract', 'internship', 'temporary']) JobChoice(type, employmentLabel(type)),
                                  ],
                                  onChanged: (v) => setState(() {
                                    _type = v;
                                    _dirty = true;
                                  }),
                                ),
                                const SizedBox(height: 14),
                              ],
                            ),
                            locationField: JobLocationFields(draft: _address, controller: _location, onChanged: () => setState(() => _dirty = true)),
                            skillsField: _text(_skills, t('Skills'), hint: t('Separate skills with commas')),
                            salaryFields: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: _text(_min, t('Salary from'), validator: _money, money: true)),
                                    const SizedBox(width: 10),
                                    Expanded(child: _text(_max, t('Salary to'), validator: _money, money: true)),
                                  ],
                                ),
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(t('Show salary on the job post')),
                                  value: _showSalary,
                                  onChanged: (v) => setState(() {
                                    _showSalary = v;
                                    _dirty = true;
                                  }),
                                ),
                                const SizedBox(height: 10),
                                JobSelectField(
                                  value: _currency,
                                  label: t('Currency'),
                                  clearable: false,
                                  choices: [
                                    for (final c in ['USD', 'KHR']) JobChoice(c, c),
                                  ],
                                  onChanged: (v) => setState(() {
                                    _currency = v;
                                    _dirty = true;
                                  }),
                                ),
                                const SizedBox(height: 14),
                              ],
                            ),
                            closingField: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.event_outlined),
                              title: Text(t('Closing date')),
                              subtitle: Text(_closes == null ? t('No closing date') : shortDate(_closes!)),
                              onTap: _chooseDate,
                              trailing: _closes == null
                                  ? const Icon(Icons.chevron_right_rounded)
                                  : IconButton(
                                      tooltip: t('Clear'),
                                      icon: const Icon(Icons.close_rounded),
                                      onPressed: () => setState(() {
                                        _closes = null;
                                        _dirty = true;
                                      }),
                                    ),
                            ),
                            interviewFields: JobQuestionEditor(
                              key: const ValueKey('job-questions'),
                              api: context.read<AppState>().api,
                              companyId: widget.company.id,
                              questions: _options.questions,
                              title: _title.text.trim(),
                              description: _description.text,
                              skills: _skills.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList(),
                              position: _position.text.trim(),
                              industry: _options.industry.text,
                              employmentType: _type,
                              flow: _options.flow,
                              perCandidate: _options.perCandidate,
                              onCount: (n) => setState(() {
                                _options.perCandidate = n;
                                _options.customInterviewSettings = true;
                                _dirty = true;
                              }),
                              onChanged: () => setState(() {
                                _dirty = true;
                                if (_options.questions.isNotEmpty) _options.customInterviewSettings = true;
                              }),
                              onRemove: (q) => setState(() {
                                _options.removeInterview(q);
                                _dirty = true;
                              }),
                              onClear: () => setState(() {
                                for (final q in _options.questions.toList()) {
                                  _options.removeInterview(q);
                                }
                                _options.perCandidate = 5;
                                _options.customInterviewSettings = false;
                                _dirty = true;
                              }),
                              onBusyChanged: (busy) => setState(() => _generatingQuestions = busy),
                            ),
                            options: _options,
                            step: _step,
                            api: context.read<AppState>().api,
                            company: widget.company,
                            onChanged: () => setState(() => _dirty = true),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    ),
  );
}
