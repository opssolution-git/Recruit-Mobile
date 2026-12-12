import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n.dart';
import 'job_select.dart';

/// The same address lists and most-specific-first format as the website.
class JobAddressDraft {
  final province = TextEditingController(),
      district = TextEditingController(),
      commune = TextEditingController(),
      village = TextEditingController(),
      street = TextEditingController();
  final codes = <String?>[null, null, null, null];
  List<TextEditingController> get controllers => [province, district, commune, village, street];
  String get location => [street, village, commune, district, province].map((c) => c.text.trim()).where((s) => s.isNotEmpty).join(', ');
  void dispose() {
    for (final c in controllers) {
      c.dispose();
    }
  }
}

class JobLocationFields extends StatefulWidget {
  const JobLocationFields({super.key, required this.draft, required this.controller, required this.onChanged});
  final JobAddressDraft draft;
  final TextEditingController controller;
  final VoidCallback onChanged;
  @override
  State<JobLocationFields> createState() => _JobLocationFieldsState();
}

class _JobLocationFieldsState extends State<JobLocationFields> {
  Map<String, dynamic> geo = {}, villages = {};
  bool loading = true, loadingVillages = false;
  final _changes = ValueNotifier<int>(0);
  final _streetFocus = FocusNode();
  JobAddressDraft get d => widget.draft;

  List<String> get labels => [t('Province / Capital'), t('District / Khan'), t('Commune / Sangkat'), t('Village')];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final bytes = await rootBundle.load('assets/geo/cambodia.json');
      final raw = jsonDecode(utf8.decode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes))) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        geo = raw;
        loading = false;
        // Resolve names entered before the lists loaded or restored across steps.
        for (var level = 0; level < 3; level++) {
          final index = level == 0 ? 2 : 3;
          final name = d.controllers[level].text.trim().toLowerCase();
          final row = rows(level).where((r) => '${r[index]}'.toLowerCase() == name || '${r[index - 1]}'.toLowerCase() == name).firstOrNull;
          d.codes[level] = row == null ? null : '${row[0]}';
        }
      });
      if (d.codes[0] != null) await _villages(d.codes[0]!);
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _villages(String province) async {
    setState(() => loadingVillages = true);
    try {
      final bytes = await rootBundle.load('assets/geo/villages/$province.json');
      final raw = jsonDecode(utf8.decode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes))) as Map<String, dynamic>;
      if (mounted && d.codes[0] == province) setState(() => villages = raw);
    } catch (_) {
      /* Village names can be entered manually. */
    } finally {
      if (mounted && d.codes[0] == province) {
        setState(() => loadingVillages = false);
        _changes.value++;
      }
    }
  }

  List<List<dynamic>> rows(int level) {
    if (level == 3) return (villages[d.codes[2]] as List? ?? []).map((r) => List<dynamic>.from(r as List)).toList();
    final raw = (geo[['p', 'd', 'c'][level]] as List? ?? []).map((r) => List<dynamic>.from(r as List));
    return raw.where((r) => level == 0 || r[1] == d.codes[level - 1]).toList();
  }

  void sync() {
    widget.controller.text = d.location;
    widget.onChanged();
  }

  Future<void> pick(int level, String value) async {
    final query = (value.startsWith('custom:') ? value.substring(7) : value).trim().toLowerCase();
    final index = level == 0 || level == 3 ? 2 : 3;
    final row = rows(level).where((r) => '${r[0]}' == value || '${r[index]}'.toLowerCase() == query || '${r[index - 1]}'.toLowerCase() == query).firstOrNull;
    final name = row != null
        ? '${row[level == 0 || level == 3 ? 2 : 3]}'
        : value.startsWith('custom:')
        ? value.substring(7)
        : '';
    final code = row == null ? null : '${row[0]}';
    // Re-selecting the same parent must preserve the existing child selections.
    if (d.controllers[level].text == name && d.codes[level] == code) return;
    setState(() {
      d.codes[level] = code;
      d.controllers[level].text = name;
      for (var i = level + 1; i < 4; i++) {
        d.codes[i] = null;
        d.controllers[i].clear();
      }
      if (level == 0) {
        villages = {};
        loadingVillages = false;
      }
    });
    sync();
    _changes.value++;
    if (level == 0 && code != null) await _villages(code);
  }

  String selection(int level) {
    final current = d.controllers[level].text;
    final index = level == 0 || level == 3 ? 2 : 3;
    final match = rows(level).where((r) => '${r[0]}' == d.codes[level] || '${r[index]}'.toLowerCase() == current.toLowerCase() || '${r[index - 1]}' == current).firstOrNull;
    return current.isEmpty
        ? ''
        : match != null
        ? '${match[0]}'
        : 'custom:$current';
  }

  List<JobChoice> choices(int level) {
    final index = level == 0 || level == 3 ? 2 : 3;
    return [
      for (final row in rows(level)) JobChoice('${row[0]}', '${row[index - 1]} - ${row[index]}', keywords: '${row[index]}', aliases: ['${row[index - 1]}', '${row[index]}']),
    ];
  }

  Route<void> _addressPage(
    int level,
    BuildContext sheetContext,
    GlobalKey<NavigatorState> navigator, {
    required bool canGoBack,
    required bool Function() active,
    required ValueChanged<bool> finish,
  }) => PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (pageContext, _, _) => Material(
      color: Theme.of(pageContext).scaffoldBackgroundColor,
      child: ValueListenableBuilder<int>(
        valueListenable: _changes,
        builder: (_, _, _) => JobChoiceSheet(
          key: ValueKey('address-page-$level'),
          label: labels[level],
          value: selection(level),
          choices: choices(level),
          allowCustom: true,
          clearable: true,
          maxCustomLength: 200,
          onClose: () => finish(false),
          onBack: canGoBack ? () => navigator.currentState?.pop() : null,
          onSkip: level > 0 ? () => finish(false) : null,
          onSelected: (value) async {
            await pick(level, value);
            if (!active() || !mounted || !sheetContext.mounted || !pageContext.mounted || ModalRoute.of(pageContext)?.isCurrent != true) return;
            if (value.isEmpty || level == 3) {
              finish(level == 3 && value.isNotEmpty);
            } else {
              navigator.currentState?.push(_addressPage(level + 1, sheetContext, navigator, canGoBack: true, active: active, finish: finish));
            }
          },
        ),
      ),
    ),
    transitionsBuilder: (context, animation, _, child) {
      final reducedMotion = MediaQuery.disableAnimationsOf(context);
      final curve = animation.drive(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: reducedMotion ? const AlwaysStoppedAnimation(1) : curve,
        child: SlideTransition(
          key: ValueKey('address-slide-$level'),
          position: reducedMotion ? const AlwaysStoppedAnimation(Offset.zero) : Tween(begin: const Offset(0.12, 0), end: Offset.zero).animate(curve),
          child: child,
        ),
      );
    },
  );

  Future<void> openAddress(int level) async {
    final navigator = GlobalKey<NavigatorState>();
    var active = true;
    final completed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(),
      builder: (sheetContext) {
        void finish(bool completed) {
          if (!active) return;
          active = false;
          Navigator.of(sheetContext).pop(completed);
        }

        return SizedBox(
          height: double.infinity,
          child: NavigatorPopHandler<void>(
            onPopWithResult: (_) => navigator.currentState?.pop(),
            child: Navigator(
              key: navigator,
              onGenerateInitialRoutes: (_, _) => [_addressPage(level, sheetContext, navigator, canGoBack: false, active: () => active, finish: finish)],
            ),
          ),
        );
      },
    );
    active = false;
    if (mounted && completed == true) _streetFocus.requestFocus();
  }

  Widget part(int level, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: JobSelectField(
        label: label,
        value: selection(level),
        choices: choices(level),
        enabled: !loading && (level != 3 || !loadingVillages) && (level == 0 || d.controllers[level - 1].text.isNotEmpty),
        allowCustom: true,
        maxCustomLength: 200,
        onChanged: (value) => pick(level, value),
        onOpen: () => openAddress(level),
        validator: (_) {
          if (level == 0 && d.province.text.trim().isEmpty) return t('This field is required.');
          if (d.location.length > 200) return t('Keep the complete address within 200 characters.');
          return null;
        },
      ),
    );
  }

  @override
  void dispose() {
    _changes.dispose();
    _streetFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (loading || loadingVillages) const LinearProgressIndicator(),
      part(0, t('Province / Capital')),
      part(1, t('District / Khan')),
      part(2, t('Commune / Sangkat')),
      part(3, t('Village')),
      TextFormField(
        controller: d.street,
        focusNode: _streetFocus,
        // Floating like the selects above, so the long label is not cut off inside the empty field.
        decoration: InputDecoration(labelText: t('Street, house no., building (optional)'), floatingLabelBehavior: FloatingLabelBehavior.always),
        onChanged: (_) => sync(),
        validator: (_) => d.location.length > 200 ? t('Keep the complete address within 200 characters.') : null,
      ),
    ],
  );
}
