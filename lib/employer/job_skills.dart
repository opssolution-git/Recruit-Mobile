import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../skill_logo.dart';
import '../theme.dart';
import 'employer_api.dart';

class JobSkillsField extends StatelessWidget {
  const JobSkillsField({
    super.key,
    required this.api,
    required this.companyId,
    required this.skills,
    required this.position,
    required this.industry,
    required this.title,
    required this.onChanged,
  });
  final Api api;
  final String companyId, position, industry, title;
  final List<String> skills;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: Text('${skills.length}/15', style: tSmall),
      ),
      const SizedBox(height: 8),
      if (skills.isNotEmpty)
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final skill in skills)
              InputChip(
                avatar: SkillLogo(skill, fallback: const Icon(Icons.sell_outlined, size: 16)),
                label: Text(skill),
                backgroundColor: XC.primarySoft,
                labelStyle: const TextStyle(color: XC.primaryDark, fontSize: 12),
                onDeleted: () => onChanged(skills.where((s) => s != skill).toList()),
                deleteButtonTooltipMessage: t('Remove skill {skill}', {'skill': skill}),
              ),
          ],
        ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        icon: const Icon(Icons.add_rounded),
        label: Text(t('Select skills')),
        onPressed: () {
          FocusManager.instance.primaryFocus?.unfocus();
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            shape: const RoundedRectangleBorder(),
            builder: (_) => _SkillsSheet(api: api, companyId: companyId, initial: skills, position: position, industry: industry, title: title, onChanged: onChanged),
          );
        },
      ),
    ],
  );
}

class _SkillsSheet extends StatefulWidget {
  const _SkillsSheet({
    required this.api,
    required this.companyId,
    required this.initial,
    required this.position,
    required this.industry,
    required this.title,
    required this.onChanged,
  });
  final Api api;
  final String companyId, position, industry, title;
  final List<String> initial;
  final ValueChanged<List<String>> onChanged;
  @override
  State<_SkillsSheet> createState() => _SkillsSheetState();
}

class _SkillsSheetState extends State<_SkillsSheet> {
  final _search = TextEditingController();
  late List<String> selected = [...widget.initial];
  List<String> suggestions = [];
  final _cache = <String, List<String>>{};
  Timer? _timer;
  int _sequence = 0;
  bool loading = false;
  String? error;

  void search(String value) {
    _timer?.cancel();
    final sequence = ++_sequence;
    final query = value.trim();
    setState(() {
      suggestions = [];
      error = null;
      loading = query.isNotEmpty && selected.length < 15;
    });
    if (!loading) return;
    final key = '${query.toLowerCase()}|${selected.map((s) => s.toLowerCase()).join(',')}';
    if (_cache.containsKey(key)) {
      setState(() {
        suggestions = _cache[key]!;
        loading = false;
      });
      return;
    }
    _timer = Timer(const Duration(milliseconds: 300), () async {
      try {
        final result = await widget.api.recommendJobSkills(widget.companyId, {
          'query': query,
          'selected': [...selected],
          'jobFunction': widget.position.isEmpty ? null : widget.position,
          'industry': widget.industry.isEmpty ? null : widget.industry,
          'title': widget.title.isEmpty ? null : widget.title,
        });
        if (!mounted || sequence != _sequence) return;
        _cache[key] = result;
        setState(() {
          suggestions = result;
          loading = false;
        });
      } catch (_) {
        if (!mounted || sequence != _sequence) return;
        setState(() {
          loading = false;
          error = t('Suggestions could not load. Retry or add your own skill.');
        });
      }
    });
  }

  void add(String value) {
    final skill = value.trim();
    if (selected.length >= 15 || skill.isEmpty || skill.length > 40 || selected.any((s) => s.toLowerCase() == skill.toLowerCase())) return;
    _timer?.cancel();
    _sequence++;
    setState(() {
      selected.add(skill);
      _search.clear();
      suggestions = [];
      loading = false;
      error = null;
    });
    widget.onChanged([...selected]);
  }

  void remove(String value) {
    setState(() => selected.remove(value));
    widget.onChanged([...selected]);
    search(_search.text);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim();
    final matches = suggestions.where((s) => !selected.any((v) => v.toLowerCase() == s.toLowerCase())).toList();
    final custom =
        query.isNotEmpty && selected.length < 15 && !selected.any((s) => s.toLowerCase() == query.toLowerCase()) && !matches.any((s) => s.toLowerCase() == query.toLowerCase());
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: double.infinity,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(t('Skills'), style: tH2)),
                  Text('${selected.length}/15', style: tSmall),
                  TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Done'))),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _search,
                maxLength: 40,
                enabled: selected.length < 15,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(labelText: t('Search skills'), prefixIcon: const Icon(Icons.search_rounded)),
                onChanged: search,
                onSubmitted: add,
              ),
              if (selected.length >= 15) Text(t('You can select up to 15 skills. Remove one to add another.'), style: tSmall),
              if (loading) const LinearProgressIndicator(),
              if (error != null)
                Row(
                  children: [
                    Expanded(child: Text(error!, style: tSmall)),
                    TextButton(onPressed: () => search(_search.text), child: Text(t('Try again'))),
                  ],
                ),
              Expanded(
                child: ListView(
                  children: [
                    if (selected.isNotEmpty) ...[
                      Text(t('Selected skills'), style: tH2),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final skill in selected)
                            InputChip(
                              avatar: SkillLogo(skill, fallback: const Icon(Icons.sell_outlined, size: 16)),
                              label: Text(skill),
                              backgroundColor: XC.primarySoft,
                              onDeleted: () => remove(skill),
                              deleteButtonTooltipMessage: t('Remove skill {skill}', {'skill': skill}),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (matches.isNotEmpty) Text(t('Recommended'), style: tH2),
                    for (final skill in matches)
                      ListTile(
                        leading: SkillLogo(skill, size: 22, fallback: const Icon(Icons.sell_outlined, size: 22)),
                        title: Text(skill),
                        trailing: const Icon(Icons.add_rounded),
                        onTap: selected.length >= 15 ? null : () => add(skill),
                      ),
                    if (custom) ListTile(leading: const Icon(Icons.add_rounded), title: Text(t('Use “{name}”', {'name': query})), onTap: () => add(query)),
                    if (query.isEmpty && selected.length < 15) Text(t('Type a skill to see recommendations.'), style: tSub),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
