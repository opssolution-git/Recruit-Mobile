import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'i18n.dart';
import 'theme.dart';
import 'widgets.dart';

/// Height of the area button and the sort switch beside it.
const kFilterHeight = 30.0;

/// Most areas one search can cover.
const kMaxAreas = 5;

/// The chosen areas, kept in [AppState.jobLocation] joined by "|" (the server's format).
List<String> splitAreas(String? v) => [
  for (final p in (v ?? '').split('|'))
    if (p.trim().isNotEmpty) p.trim(),
];

/// "Phnom Penh", or "Phnom Penh +2" for several areas; null for all areas.
String? areasLabel(String? v) {
  final areas = splitAreas(v);
  if (areas.isEmpty) return null;
  return areas.length == 1 ? areas.first : '${areas.first} +${areas.length - 1}';
}

/// Pick up to [kMaxAreas] areas for job lists: provinces or districts. The choice is kept
/// and applies to every job list (Explore, categories, search) until changed.
Future<void> pickJobLocation(BuildContext context) async {
  final st = context.read<AppState>();
  try {
    st.jobAreas ??= jobAreas((await st.api.jobFilters()).locations);
  } catch (e) {
    if (context.mounted) toast(context, '$e');
    return;
  }
  if (!context.mounted || st.jobAreas!.isEmpty) return;
  final picked = await showAppSheet<List<String>>(
    context,
    edgeToEdge: true,
    builder: (_) => AreaSheet(areas: st.jobAreas!, current: splitAreas(st.jobLocation)),
  );
  if (picked != null) await st.setJobLocation(picked.isEmpty ? null : picked.join('|'));
}

/// Provinces and their districts from job addresses such as
/// "Phum 2, Boeng Keng Kang Ti Muoy, Chamkar Mon, Phnom Penh": the last part is the
/// province, the one before it the district. Each once, sorted, links left out.
/// The server matches part of the address, so a province or district finds all its jobs.
Map<String, List<String>> jobAreas(List<String> places) {
  final names = <String, String>{}; // lower-case → first spelling seen
  final areas = <String, Set<String>>{};
  String once(String n) => names.putIfAbsent(n.toLowerCase(), () => n);
  for (final p in places) {
    if (p.contains('://')) continue;
    final parts = [
      for (final x in p.split(','))
        if (x.trim().isNotEmpty) x.trim(),
    ];
    if (parts.isEmpty) continue;
    final districts = areas.putIfAbsent(once(parts.last), () => <String>{});
    if (parts.length > 1) districts.add(once(parts[parts.length - 2]));
  }
  int byName(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());
  return {for (final prov in areas.keys.toList()..sort(byName)) prov: areas[prov]!.toList()..sort(byName)};
}

/// Two-panel area picker: provinces on the left, the shown province's districts on the right.
/// Several areas can be ticked across provinces; pops the list on Confirm ([] = all areas).
class AreaSheet extends StatefulWidget {
  const AreaSheet({super.key, required this.areas, required this.current});
  final Map<String, List<String>> areas;
  final List<String> current;
  @override
  State<AreaSheet> createState() => _AreaSheetState();
}

class _AreaSheetState extends State<AreaSheet> {
  late final List<String> picked = [...widget.current];
  late String province = (widget.current.isEmpty ? null : _provinceOf(widget.current.first)) ?? widget.areas.keys.first;

  String? _provinceOf(String v) {
    for (final e in widget.areas.entries) {
      if (e.key == v || e.value.contains(v)) return e.key;
    }
    return null;
  }

  int _countIn(String p) => picked.where((v) => _provinceOf(v) == p).length;

  void _toggle(String v) {
    if (picked.contains(v)) return setState(() => picked.remove(v));
    // A whole province and its districts would overlap: keep only the newer choice.
    final next = [...picked];
    if (v == province) {
      next.removeWhere((x) => _provinceOf(x) == v);
    } else {
      next.remove(province);
    }
    if (next.length >= kMaxAreas) {
      toast(context, t('Up to {n} areas', {'n': kMaxAreas}));
      return;
    }
    setState(
      () => picked
        ..clear()
        ..addAll([...next, v]),
    );
  }

  Widget _side(String p) {
    final on = p == province;
    final n = _countIn(p);
    return Material(
      color: on ? Colors.white : Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => province = p),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: on ? XC.primary : Colors.transparent, width: 3)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  p,
                  style: TextStyle(fontSize: 13, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? XC.primary : XC.ink2),
                ),
              ),
              if (n > 0)
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: XC.primary, shape: BoxShape.circle),
                  child: Text(
                    '$n',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String value, String label) {
    final on = picked.contains(value);
    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(
        label,
        style: TextStyle(fontSize: 13, fontWeight: on ? FontWeight.w600 : FontWeight.w400, color: on ? XC.primary : XC.ink),
      ),
      trailing: on ? const Icon(Icons.check_circle_rounded, size: 18, color: XC.primary) : null,
      onTap: () => _toggle(value),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
            child: Row(
              children: [
                Expanded(child: Text(t('Select area'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                // Close without changing the areas.
                LightGlassButton(icon: Icons.close_rounded, size: 40, tooltip: t('Close'), onTap: () => Navigator.of(context).pop()),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 140,
                  color: XC.bg,
                  child: ListView(padding: EdgeInsets.zero, children: [for (final p in widget.areas.keys) _side(p)]),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      _row(province, t('All of {place}', {'place': province})),
                      for (final d in widget.areas[province]!) _row(d, d),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (picked.isNotEmpty)
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                children: [
                  for (final v in picked)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: InputChip(
                        label: Text(v),
                        onDeleted: () => setState(() => picked.remove(v)),
                        labelStyle: const TextStyle(color: XC.primary, fontWeight: FontWeight.w600),
                        side: BorderSide(color: XC.primary.withValues(alpha: 0.5)),
                        backgroundColor: Colors.white,
                        deleteIconColor: XC.primary,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: picked.isEmpty ? null : () => setState(picked.clear), child: Text(t('Reset'))),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(picked),
                      child: Text(picked.isEmpty ? t('Show all') : t('Confirm {n}/{max}', {'n': picked.length, 'max': kMaxAreas})),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "📍 Phnom Penh ▾" button that opens [pickJobLocation]. Blue when a city is chosen.
class LocationButton extends StatelessWidget {
  const LocationButton({super.key});
  @override
  Widget build(BuildContext context) {
    final place = areasLabel(context.select<AppState, String?>((s) => s.jobLocation));
    final on = place != null;
    return Semantics(
      button: true,
      label: '${t('Area')}: ${place ?? t('All areas')}',
      child: ExcludeSemantics(
        child: Material(
          color: on ? XC.primarySoft : Colors.white,
          shape: StadiumBorder(side: BorderSide(color: on ? kSky.withValues(alpha: 0.5) : XC.line)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => pickJobLocation(context),
            child: Container(
              height: kFilterHeight,
              padding: const EdgeInsets.fromLTRB(10, 0, 6, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.place_outlined, size: 17, color: on ? XC.primary : XC.ink2),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      place ?? t('All areas'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: on ? XC.primary : XC.ink),
                    ),
                  ),
                  Icon(Icons.expand_more_rounded, size: 18, color: on ? XC.primary : XC.ink2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A list of choices with "Any" first and a search box for long lists. Pops (value,) or (null,) for any.
class OptionSheet extends StatefulWidget {
  const OptionSheet({super.key, required this.title, required this.options, required this.current, this.anyLabel});
  final String title;
  final List<(String, String)> options;
  final String? current;

  /// The first row, meaning no filter.
  final String? anyLabel;
  @override
  State<OptionSheet> createState() => _OptionSheetState();
}

class _OptionSheetState extends State<OptionSheet> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final shown = widget.options.where((o) => q.isEmpty || o.$2.toLowerCase().contains(q.toLowerCase())).toList();
    Widget row(String? value, String label) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: value == widget.current ? const Icon(Icons.check_rounded, color: XC.primary) : null,
      onTap: () => Navigator.pop(context, (value,)),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Text(widget.title, style: tH2),
          if (widget.options.length > 8) ...[
            const SizedBox(height: 10),
            TextField(
              onChanged: (v) => setState(() => q = v.trim()),
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: t('Search')),
            ),
          ],
          const SizedBox(height: 6),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                if (q.isEmpty) row(null, widget.anyLabel ?? t('Any')),
                for (final o in shown) row(o.$1, o.$2),
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(t('Nothing found.'), textAlign: TextAlign.center, style: tSub),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
