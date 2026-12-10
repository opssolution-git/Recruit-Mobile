import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../candidate.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'my_profile.dart' show spokenLanguages;

const _basicFields = ['headline', 'summary', 'phone', 'country', 'location', 'linkedinUrl'];
const _lists = ['experiences', 'educations', 'skills', 'languages'];

String _key(Object? v) => '${v ?? ''}'.trim().toLowerCase();

/// Same entry, so it is not added twice (as on the website).
String _identity(String list, Object? item) {
  final m = item is Map ? item : const {};
  return switch (list) {
    'skills' => _key(item),
    'languages' => '${m['language']}',
    'experiences' => '${_key(m['title'])}|${_key(m['company'])}',
    _ => '${_key(m['school'])}|${_key(m['degree'])}',
  };
}

/// The fields each section accepts. The server refuses any other field (such as the
/// `id` the profile comes back with), so entries are trimmed to these before saving.
const _sectionFields = {
  'experiences': ['title', 'company', 'location', 'startDate', 'endDate', 'description'],
  'educations': ['school', 'degree', 'fieldOfStudy', 'startDate', 'endDate'],
  'languages': ['language', 'proficiency'],
};

Object _clean(String list, Object item) {
  final fields = _sectionFields[list];
  if (fields == null || item is! Map) return item is String ? item : '$item';
  return {
    for (final f in fields)
      if (item.containsKey(f)) f: item[f],
  };
}

/// Existing entries first, then what the CV adds: nothing the person wrote is lost.
List<Object> mergeCvList(String list, List<Object?> current, List<Object?> found) {
  final seen = {for (final c in current) _identity(list, c)};
  return [
    for (final c in current) ?(c == null ? null : _clean(list, c)),
    for (final f in found)
      if (f != null && seen.add(_identity(list, f))) _clean(list, f),
  ];
}

/// Read a CV with AI and let the person tick what to add to the profile.
/// Fields that already have a value start unticked, so nothing typed by hand is replaced by accident.
/// Returns true when the profile changed.
Future<bool> fillProfileFromCv(BuildContext context, CandidateProfile profile, CvFile file) async =>
    await showAppSheet<bool>(context, builder: (_) => _CvAutofillSheet(profile: profile, file: file)) ?? false;

class _CvAutofillSheet extends StatefulWidget {
  const _CvAutofillSheet({required this.profile, required this.file});
  final CandidateProfile profile;
  final CvFile file;
  @override
  State<_CvAutofillSheet> createState() => _CvAutofillSheetState();
}

class _CvAutofillSheetState extends State<_CvAutofillSheet> {
  Map<String, dynamic>? found;
  String? error;
  bool busy = false;
  final picked = <String, bool>{};

  /// For each list section, which of the CV's entries are ticked (by index). All start ticked.
  final pickedItems = <String, Set<int>>{};

  bool get _anything => picked.values.any((v) => v) || pickedItems.values.any((s) => s.isNotEmpty);

  /// Estimated reading progress, 0–1. The server sends no progress, so it eases toward 90%
  /// over about 40 seconds and jumps to 100% when the answer arrives.
  double progress = 0;

  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String get _step => t(switch (progress) {
    < 0.15 => 'Opening your CV…',
    < 0.40 => 'Reading the text…',
    < 0.65 => 'Finding your experience and education…',
    < 0.95 => 'Finding your skills and languages…',
    _ => 'Done',
  });

  Api get api => context.read<AppState>().api;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    setState(() {
      error = null;
      progress = 0;
    });
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (mounted) setState(() => progress += (0.9 - progress) * 0.012);
    });
    try {
      final f = await api.readCv(widget.file.id);
      _tick?.cancel();
      if (!mounted) return;
      setState(() => progress = 1);
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      final p = widget.profile.j;
      setState(() {
        found = f;
        for (final k in _basicFields) {
          if (_new(f[k], p[k])) picked[k] = !_has(p[k]);
        }
        for (final l in _lists) {
          final n = (f[l] as List? ?? const []).length;
          if (n > 0) pickedItems[l] = {for (var i = 0; i < n; i++) i};
        }
      });
    } catch (e) {
      _tick?.cancel();
      if (mounted) setState(() => error = '$e');
    }
  }

  static bool _has(Object? v) => v is String ? v.trim().isNotEmpty : v != null;

  /// The CV has a value for this field that differs from what is saved.
  static bool _new(Object? found, Object? saved) => _has(found) && _key(found) != _key(saved);

  Future<void> _apply() async {
    final f = found!;
    setState(() => busy = true);
    var ok = false, savedAny = false;
    await guard(context, () async {
      final basics = {
        for (final k in _basicFields)
          if (picked[k] == true && _new(f[k], widget.profile.j[k])) k: f[k],
      };
      if (basics.isNotEmpty) {
        await api.updateCandidateProfile(basics);
        savedAny = true;
      }
      for (final l in _lists) {
        final chosen = pickedItems[l] ?? const <int>{};
        if (chosen.isEmpty) continue;
        final all = f[l] as List? ?? const [];
        final current = widget.profile.j[l] as List? ?? const [];
        await api.putSection(l, mergeCvList(l, current, [for (var i = 0; i < all.length; i++) if (chosen.contains(i)) all[i]]));
        savedAny = true;
        pickedItems[l] = {}; // saved: a retry won't send it again
      }
      ok = true;
    });
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) {
      Navigator.pop(context, true);
      toast(context, t('Your profile is updated.'));
    } else if (savedAny) {
      // Part was saved before the error: close so the profile reloads and shows it.
      Navigator.pop(context, true);
    }
  }

  String _label(String k) => t(switch (k) {
    'headline' => 'Job title',
    'summary' => 'About me',
    'phone' => 'Phone',
    'country' => 'Country',
    'location' => 'City',
    'linkedinUrl' => 'LinkedIn',
    'experiences' => 'Experience',
    'educations' => 'Education',
    'skills' => 'Skills',
    _ => 'Languages',
  });

  List<String> _preview(String list) {
    final items = found![list] as List? ?? const [];
    return [
      for (final i in items)
        switch (list) {
          'skills' => '$i',
          'languages' => '${spokenLanguages[i['language']] ?? i['language']} · ${t(_proficiency[i['proficiency']] ?? '${i['proficiency']}')}',
          'experiences' => '${i['title']} · ${i['company']}',
          _ => '${i['degree']} · ${i['school']}',
        },
    ];
  }

  static const _proficiency = {'native': 'Native', 'fluent': 'Fluent', 'working': 'Working', 'basic': 'Basic'};

  /// A list section: a tick for all (or some) of it, then each entry with its own tick.
  /// Skills are chips, since there can be dozens.
  Widget _listSection(String l) {
    final items = _preview(l);
    final chosen = pickedItems[l] ??= {};
    void setAll(bool on) => setState(() => pickedItems[l] = on ? {for (var i = 0; i < items.length; i++) i} : {});
    void toggle(int i) => setState(() => chosen.contains(i) ? chosen.remove(i) : chosen.add(i));
    final all = chosen.length == items.length;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CheckboxListTile(
            value: all ? true : (chosen.isEmpty ? false : null),
            tristate: true,
            onChanged: busy ? null : (_) => setAll(!all),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              '${_label(l)} (${chosen.length}/${items.length})',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
            ),
            subtitle: Text(t('Added to what you have; nothing is removed.'), style: tSmall),
          ),
          if (l == 'skills')
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 4),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < items.length; i++)
                    FilterChip(
                      label: Text(items[i]),
                      selected: chosen.contains(i),
                      onSelected: busy ? null : (_) => toggle(i),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            )
          else
            for (var i = 0; i < items.length; i++)
              CheckboxListTile(
                value: chosen.contains(i),
                onChanged: busy ? null : (_) => toggle(i),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: const EdgeInsets.only(left: 24),
                dense: true,
                visualDensity: VisualDensity.compact,
                title: Text(items[i], style: const TextStyle(fontSize: 14)),
              ),
        ],
      ),
    );
  }

  Widget _check(String k, String title, Widget body) => CheckboxListTile(
    value: picked[k] ?? false,
    onChanged: busy ? null : (v) => setState(() => picked[k] = v ?? false),
    controlAffinity: ListTileControlAffinity.leading,
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
    subtitle: body,
  );

  @override
  Widget build(BuildContext context) {
    final f = found;
    final Widget content;
    if (f == null && error == null) {
      content = Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(_step, style: const TextStyle(fontWeight: FontWeight.w600))),
                Text('${(progress * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700, color: XC.primary)),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: progress),
                duration: const Duration(milliseconds: 250),
                builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 10, backgroundColor: XC.primarySoft),
              ),
            ),
            const SizedBox(height: 12),
            Text(t('Reading your CV… this can take up to a minute.'), textAlign: TextAlign.center, style: tSmall),
          ],
        ),
      );
    } else if (f == null) {
      content = EmptyState(
        icon: Icons.description_outlined,
        title: t('Couldn’t read this CV'),
        body: error,
        action: OutlinedButton(onPressed: _read, child: Text(t('Try again'))),
      );
    } else {
      final basics = _basicFields.where((k) => _new(f[k], widget.profile.j[k])).toList();
      final lists = _lists.where((l) => (f[l] as List? ?? const []).isNotEmpty).toList();
      if (basics.isEmpty && lists.isEmpty) {
        content = Padding(
          padding: const EdgeInsets.symmetric(vertical: 30),
          child: Text(t('We found nothing to add from this CV.'), textAlign: TextAlign.center, style: tSub),
        );
      } else {
        final p = widget.profile.j;
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t('Tick what to add. What you already wrote stays.'), style: tSub),
            const SizedBox(height: 6),
            for (final k in basics)
              _check(
                k,
                _label(k),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${f[k]}', maxLines: 3, overflow: TextOverflow.ellipsis),
                    if (_has(p[k])) Text(t('Replaces: {value}', {'value': '${p[k]}'}), maxLines: 1, overflow: TextOverflow.ellipsis, style: tSmall),
                  ],
                ),
              ),
            for (final l in lists) _listSection(l),
            const SizedBox(height: 12),
            PrimaryButton(
              label: t('Add to my profile'),
              icon: Icons.auto_awesome_rounded,
              busy: busy,
              onPressed: busy || !_anything ? null : _apply,
            ),
          ],
        );
      }
    }
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.auto_awesome_rounded, color: XC.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(t('Fill profile from CV'), style: tH2)),
              ],
            ),
            Text(widget.file.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: tSmall),
            const SizedBox(height: 10),
            content,
          ],
        ),
      ),
    );
  }
}
