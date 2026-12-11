import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../theme.dart';
import 'employer_api.dart';
import 'job_chip.dart';
import 'job_question_draft.dart';

/// Question drafts remain local until the job is saved.
class JobQuestionEditor extends StatefulWidget {
  const JobQuestionEditor({
    super.key,
    required this.api,
    required this.companyId,
    required this.questions,
    required this.title,
    required this.description,
    required this.skills,
    required this.position,
    required this.industry,
    required this.employmentType,
    required this.flow,
    required this.perCandidate,
    required this.onCount,
    required this.onChanged,
    required this.onRemove,
    required this.onClear,
    required this.onBusyChanged,
  });
  final Api api;
  final String companyId, title, description, position, industry, employmentType, flow;
  final List<String> skills;
  final List<InterviewQuestionDraft> questions;
  final int perCandidate;
  final ValueChanged<int> onCount;
  final VoidCallback onChanged, onClear;
  final ValueChanged<InterviewQuestionDraft> onRemove;
  final ValueChanged<bool> onBusyChanged;
  @override
  State<JobQuestionEditor> createState() => _JobQuestionEditorState();
}

class _JobQuestionEditorState extends State<JobQuestionEditor> {
  final _focus = TextEditingController();
  int _batch = 10;
  bool _custom = false;
  bool _generating = false;
  String? _error, _summary;
  int get _room => 50 - widget.questions.where((q) => q.source == 'ai' || q.complete).length;

  void change(VoidCallback f) {
    setState(f);
    widget.onChanged();
  }

  Future<void> chooseCount() async {
    final form = GlobalKey<FormState>();
    var input = '$_batch';
    final count = await showDialog<int>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(t('Custom question count')),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: input,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: t('Number of questions'), helperText: t('Choose from 1 to {n}.', {'n': _room})),
            onChanged: (value) => input = value,
            validator: (value) {
              final n = int.tryParse(value?.trim() ?? '');
              return n == null || n < 1 || n > _room ? t('Enter a whole number from 1 to {n}.', {'n': _room}) : null;
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: Text(t('Cancel'))),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(dialog, int.parse(input.trim()));
            },
            child: Text(t('Done')),
          ),
        ],
      ),
    );
    if (mounted && count != null) {
      setState(() {
        _batch = count;
        _custom = true;
      });
    }
  }

  Future<void> generate() async {
    if (_generating || widget.title.trim().isEmpty || _batch > _room) return;
    setState(() {
      _generating = true;
      _error = null;
      _summary = null;
    });
    widget.onBusyChanged(true);
    try {
      final result = await widget.api.generateJobInterviewQuestions(widget.companyId, {
        // The API accepts fixed batch sizes. Keep exactly the requested number
        // of unique drafts from the smallest supported batch that covers it.
        'count': [10, 20, 30, 50].firstWhere((n) => n >= _batch),
        'title': widget.title.trim(),
        'description': widget.description.length > 8000 ? widget.description.substring(0, 8000) : widget.description,
        'skills': widget.skills.take(30).toList(),
        'jobFunction': widget.position.trim().isEmpty ? null : widget.position.trim(),
        'industry': widget.industry.trim().isEmpty ? null : widget.industry.trim(),
        'employmentType': widget.employmentType,
        'hint': _focus.text.trim().isEmpty ? null : _focus.text.trim(),
      });
      if (!mounted) return;
      // Like the website, discard an unfinished manual placeholder when an AI
      // batch arrives, and keep previous complete questions and selections.
      for (final q in widget.questions.where((q) => q.source == 'manual' && !q.complete).toList()) {
        widget.onRemove(q);
      }
      final seen = widget.questions.map((q) => questionKey(q.en.text)).toSet();
      var added = 0, skipped = 0;
      for (final draft in result.questions) {
        if (added >= _batch) break;
        final key = questionKey('${draft['textEn']}');
        if (key.isEmpty || !seen.add(key) || widget.questions.length >= 50) {
          skipped++;
          continue;
        }
        widget.questions.add(
          InterviewQuestionDraft()
            ..en.text = '${draft['textEn']}'
            ..category = draft['category'] as String?
            ..source = 'ai'
            ..aiModel = result.model
            ..expanded = false,
        );
        added++;
      }
      widget.onChanged();
      setState(
        () => _summary =
            t('Added {n} questions; skipped {skipped} duplicates or excess questions.', {'n': added, 'skipped': skipped}) +
            (result.questions.length < _batch ? ' ${t('The AI returned {n} of {requested} requested questions.', {'n': result.questions.length, 'requested': _batch})}' : ''),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : t('Something went wrong. Please try again.'));
    } finally {
      if (mounted) {
        setState(() => _generating = false);
        widget.onBusyChanged(false);
      }
    }
  }

  Widget card(Widget child, {Color color = Colors.white, Color border = XC.line}) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color,
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(16),
    ),
    child: child,
  );

  Widget question(InterviewQuestionDraft q) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (q.complete)
              Checkbox(value: q.selected, onChanged: (v) => change(() => q.selected = v!))
            else
              const Padding(
                padding: EdgeInsets.all(12),
                child: Icon(Icons.check_box_outline_blank, color: XC.ink3, size: 20),
              ),
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    t(interviewCategories[q.category] ?? 'General'),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: XC.primaryDark),
                  ),
                  Text(
                    q.source == 'ai'
                        ? q.edited
                              ? t('AI edited')
                              : t('AI generated')
                        : t('Written by you'),
                    style: tSmall,
                  ),
                  if (!q.complete) Text(t('Write the question'), style: const TextStyle(fontSize: 11, color: XC.red)),
                ],
              ),
            ),
            IconButton(tooltip: t('Edit question'), icon: Icon(q.expanded ? Icons.expand_less : Icons.expand_more), onPressed: () => change(() => q.expanded = !q.expanded)),
            IconButton(tooltip: t('Remove question'), icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => widget.onRemove(q)),
          ],
        ),
        if (!q.expanded) Text(q.en.text, style: const TextStyle(fontSize: 14, height: 1.5)),
        if (q.expanded) ...[
          const SizedBox(height: 10),
          TextFormField(
            key: ObjectKey(q.en),
            controller: q.en,
            minLines: 3,
            maxLines: 7,
            maxLength: 1000,
            decoration: InputDecoration(
              labelText: t('Interview question in English'),
              alignLabelWithHint: true,
              errorText: q.touched && !q.complete ? t('Write the question') : null,
            ),
            onChanged: (_) => change(() {
              if (q.source == 'ai') q.edited = true;
            }),
          ),
          const SizedBox(height: 12),
          Text(t('Type of question'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final entry in interviewCategories.entries)
                JobToggleChip(
                  label: t(entry.value),
                  icon: Icons.chat_bubble_outline_rounded,
                  selected: (q.category ?? 'other') == entry.key,
                  onChanged: (_) => change(() => q.category = entry.key),
                ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              icon: const Icon(Icons.check_rounded, size: 16),
              label: Text(t('Done')),
              onPressed: () => change(() {
                q.touched = true;
                if (q.complete) {
                  q.expanded = false;
                  FocusManager.instance.primaryFocus?.unfocus();
                }
              }),
            ),
          ),
        ],
      ],
    ),
  );

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chosen = widget.questions.where((q) => q.selected && q.complete).length;
    final tooSmall = chosen < widget.perCandidate;
    final small = chosen < widget.perCandidate * 3;
    final color = tooSmall
        ? XC.red
        : small
        ? XC.orange
        : XC.green;
    final allSelected = widget.questions.isNotEmpty && widget.questions.every((q) => q.selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.flow == 'ai_interview'
              ? t('Applying starts an AI interview. Each candidate gets a random set of questions in English.')
              : t('Used when your team sends a candidate an AI interview. Each gets a random set, in English.'),
          style: tSub,
        ),
        const SizedBox(height: 16),
        card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(t('Questions per candidate'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  IconButton(
                    tooltip: t('Fewer questions'),
                    onPressed: widget.perCandidate <= 1 ? null : () => widget.onCount(widget.perCandidate - 1),
                    icon: const Icon(Icons.remove_rounded, size: 18),
                  ),
                  Text('${widget.perCandidate}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  IconButton(
                    tooltip: t('More questions'),
                    onPressed: widget.perCandidate >= 20 ? null : () => widget.onCount(widget.perCandidate + 1),
                    icon: const Icon(Icons.add_rounded, size: 18),
                  ),
                ],
              ),
              Semantics(
                liveRegion: true,
                child: Text(
                  tooSmall
                      ? t('Not enough: {n} ready — add {missing} more.', {'n': chosen, 'missing': widget.perCandidate - chosen})
                      : small
                      ? t('Small pool: {n} ready. Aim for {recommended} questions.', {'n': chosen, 'recommended': widget.perCandidate * 3})
                      : t('Good pool: {n} questions ready.', {'n': chosen}),
                  style: TextStyle(fontSize: 12, color: color),
                ),
              ),
            ],
          ),
          color: color.withValues(alpha: 0.06),
          border: color.withValues(alpha: 0.25),
        ),
        card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t('Generate questions with AI'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              const SizedBox(height: 12),
              TextField(
                controller: _focus,
                maxLength: 500,
                decoration: InputDecoration(labelText: t('Focus (optional), e.g. Excel skills, night shifts')),
              ),
              Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final n in [10, 20, 30, 50])
                    ChoiceChip(
                      label: Text('$n'),
                      selected: !_custom && n == _batch,
                      onSelected: _generating || n > _room
                          ? null
                          : (_) => setState(() {
                              _batch = n;
                              _custom = false;
                            }),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.tune_rounded, size: 16),
                    label: Text(_custom ? t('Custom: {n}', {'n': _batch}) : t('Custom')),
                    backgroundColor: _custom ? XC.primarySoft : Colors.white,
                    onPressed: _generating || _room < 1 ? null : chooseCount,
                  ),
                  FilledButton.icon(
                    icon: const Icon(Icons.auto_awesome, size: 18),
                    label: Text(t('Generate')),
                    onPressed: _generating || widget.title.trim().isEmpty || _batch > _room ? null : generate,
                  ),
                ],
              ),
              if (_batch > _room) Text(t('Choose a smaller batch or remove questions. Up to 50 draft questions can be kept.'), style: tSmall),
              if (_generating) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
                Text(t('Generating {n} questions…', {'n': _batch}), style: tSmall),
              ],
              if (_error != null) Text(_error!, style: const TextStyle(color: XC.red)),
              if (_summary != null) Text(_summary!, style: tSmall),
            ],
          ),
          color: const Color(0xFFF6F3FF),
        ),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(t('Questions to add'), style: tH2),
            Text(t('{n} of {total} chosen', {'n': widget.questions.where((q) => q.selected).length, 'total': widget.questions.length}), style: tSmall),
            if (widget.questions.isNotEmpty) ...[
              TextButton(
                onPressed: () => change(() {
                  for (final q in widget.questions) {
                    q.selected = !allSelected;
                  }
                }),
                child: Text(allSelected ? t('Clear selection') : t('Select all')),
              ),
              TextButton(
                onPressed: _generating
                    ? null
                    : () {
                        setState(() {
                          _summary = null;
                          _error = null;
                        });
                        widget.onClear();
                      },
                child: Text(t('Clear all')),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        for (final q in widget.questions)
          KeyedSubtree(
            key: ObjectKey(q),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(height: 1, thickness: 1, color: XC.line),
                question(q),
              ],
            ),
          ),
        if (widget.questions.isNotEmpty) ...[const Divider(height: 1, thickness: 1, color: XC.line), const SizedBox(height: 12)],
        OutlinedButton.icon(
          onPressed: widget.questions.length >= 50 ? null : () => change(() => widget.questions.add(InterviewQuestionDraft())),
          icon: const Icon(Icons.add_rounded),
          label: Text(t('Add interview question')),
        ),
        if (chosen > 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(t('{n} selected questions will be saved with this job.', {'n': chosen}), style: tSmall),
          ),
      ],
    );
  }
}
