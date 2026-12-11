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
  JobAddressDraft get d => widget.draft;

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
      if (mounted && d.codes[0] == province) setState(() => loadingVillages = false);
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

  void pick(int level, String value) {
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
    if (level == 0 && code != null) _villages(code);
  }

  Widget part(int level, String label) {
    final current = d.controllers[level].text;
    final index = level == 0 || level == 3 ? 2 : 3;
    final choices = rows(level);
    final match = choices.where((r) => '${r[0]}' == d.codes[level] || '${r[index]}'.toLowerCase() == current.toLowerCase() || '${r[index - 1]}' == current).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: JobSelectField(
        label: label,
        value: current.isEmpty
            ? ''
            : match != null
            ? '${match[0]}'
            : 'custom:$current',
        choices: [
          for (final row in choices) JobChoice('${row[0]}', '${row[index - 1]} - ${row[index]}', keywords: '${row[index]}', aliases: ['${row[index - 1]}', '${row[index]}']),
        ],
        enabled: !loading && (level != 3 || !loadingVillages) && (level == 0 || d.controllers[level - 1].text.isNotEmpty),
        allowCustom: true,
        maxCustomLength: 200,
        onChanged: (value) => pick(level, value),
        validator: (_) {
          if (level == 0 && d.province.text.trim().isEmpty) return t('This field is required.');
          if (d.location.length > 200) return t('Keep the complete address within 200 characters.');
          return null;
        },
      ),
    );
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
        decoration: InputDecoration(labelText: t('Street, house no., building (optional)')),
        onChanged: (_) => sync(),
        validator: (_) => d.location.length > 200 ? t('Keep the complete address within 200 characters.') : null,
      ),
    ],
  );
}
