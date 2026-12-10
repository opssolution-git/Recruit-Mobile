import 'package:flutter/material.dart';

import 'flags.dart';
import 'i18n.dart';
import 'skill_logo.dart';
import 'theme.dart';
import 'widgets.dart';

// Inputs for the profile forms, as on the website: phone with a country flag,
// pickers for country, city, time zone and email language, and the skills editor.

class Country {
  const Country(this.iso, this.name, this.dial, this.timezone);
  final String iso, name, dial, timezone;
  String get flag => flagEmoji(iso);
}

/// Countries people here list most; Cambodia first.
const countries = [
  Country('KH', 'Cambodia', '+855', 'Asia/Phnom_Penh'),
  Country('TH', 'Thailand', '+66', 'Asia/Bangkok'),
  Country('VN', 'Vietnam', '+84', 'Asia/Ho_Chi_Minh'),
  Country('LA', 'Laos', '+856', 'Asia/Vientiane'),
  Country('MM', 'Myanmar', '+95', 'Asia/Yangon'),
  Country('MY', 'Malaysia', '+60', 'Asia/Kuala_Lumpur'),
  Country('SG', 'Singapore', '+65', 'Asia/Singapore'),
  Country('ID', 'Indonesia', '+62', 'Asia/Jakarta'),
  Country('PH', 'Philippines', '+63', 'Asia/Manila'),
  Country('CN', 'China', '+86', 'Asia/Shanghai'),
  Country('HK', 'Hong Kong', '+852', 'Asia/Hong_Kong'),
  Country('TW', 'Taiwan', '+886', 'Asia/Taipei'),
  Country('JP', 'Japan', '+81', 'Asia/Tokyo'),
  Country('KR', 'South Korea', '+82', 'Asia/Seoul'),
  Country('IN', 'India', '+91', 'Asia/Kolkata'),
  Country('AE', 'United Arab Emirates', '+971', 'Asia/Dubai'),
  Country('AU', 'Australia', '+61', 'Australia/Sydney'),
  Country('NZ', 'New Zealand', '+64', 'Pacific/Auckland'),
  Country('GB', 'United Kingdom', '+44', 'Europe/London'),
  Country('FR', 'France', '+33', 'Europe/Paris'),
  Country('DE', 'Germany', '+49', 'Europe/Berlin'),
  Country('US', 'United States', '+1', 'America/New_York'),
  Country('CA', 'Canada', '+1', 'America/Toronto'),
];

Country? countryNamed(String? name) {
  final n = name?.trim().toLowerCase();
  if (n == null || n.isEmpty) return null;
  return countries.where((c) => c.name.toLowerCase() == n || c.iso.toLowerCase() == n).firstOrNull;
}

/// Cambodia's capital and provinces, for the city picker.
const cambodiaCities = [
  'Phnom Penh', 'Siem Reap', 'Battambang', 'Preah Sihanouk', 'Kampong Cham', 'Kampot', 'Kep', 'Kandal', 'Takeo', //
  'Kampong Speu', 'Kampong Chhnang', 'Kampong Thom', 'Pursat', 'Banteay Meanchey', 'Koh Kong', 'Kratie', 'Mondulkiri', //
  'Ratanakiri', 'Stung Treng', 'Preah Vihear', 'Oddar Meanchey', 'Pailin', 'Prey Veng', 'Svay Rieng', 'Tbong Khmum',
];

/// Time zones to choose from: each country's own, Phnom Penh first.
List<String> get timeZones => {for (final c in countries) c.timezone}.toList();

String timeZoneLabel(String zone) {
  final c = countries.where((c) => c.timezone == zone).firstOrNull;
  final name = zone.replaceAll('_', ' ');
  return c == null ? name : '$name (${c.name})';
}

// ---------------------------------------------------------------- phone

/// A phone number as a country plus the number typed; [e164] is what the server takes (+855969704325).
class PhoneValue {
  PhoneValue({required this.country, String? number}) : number = TextEditingController(text: number);

  /// Splits a saved +855... number into its country and the rest.
  factory PhoneValue.parse(String? stored, {Country? fallback}) {
    final s = (stored ?? '').replaceAll(RegExp(r'[\s()-]'), '');
    if (s.startsWith('+')) {
      final byLength = [...countries]..sort((a, b) => b.dial.length.compareTo(a.dial.length));
      for (final c in byLength) {
        if (s.startsWith(c.dial)) return PhoneValue(country: c, number: s.substring(c.dial.length));
      }
    }
    return PhoneValue(country: fallback ?? countries.first, number: s.isEmpty ? null : s);
  }

  Country country;
  final TextEditingController number;

  bool get isEmpty => number.text.trim().isEmpty;

  /// The full number (country code first), or null when empty or not a valid number.
  String? get e164 {
    var d = number.text.trim().replaceAll(RegExp(r'[\s()-]'), '');
    if (d.isEmpty) return null;
    if (d.startsWith('+')) {
      // A full number pasted in: keep it, but Cambodia's 0 after +855 is a common slip.
      if (d.startsWith('+8550')) d = '+855${d.substring(5)}';
      return RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(d) ? d : null;
    }
    final n = '${country.dial}${d.replaceFirst(RegExp(r'^0+'), '')}';
    return RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(n) ? n : null;
  }
}

class PhoneField extends StatefulWidget {
  const PhoneField({super.key, required this.value, this.label});
  final PhoneValue value;
  final String? label;
  @override
  State<PhoneField> createState() => _PhoneFieldState();
}

class _PhoneFieldState extends State<PhoneField> {
  Future<void> _pickCountry() async {
    final iso = await pickOption(
      context,
      title: t('Country code'),
      options: [for (final c in countries) PickOption(c.iso, '${c.name}  ${c.dial}', leading: Text(c.flag, style: const TextStyle(fontSize: 22)))],
      selected: widget.value.country.iso,
    );
    if (iso != null) setState(() => widget.value.country = countries.firstWhere((c) => c.iso == iso));
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.value.number,
    keyboardType: TextInputType.phone,
    autofillHints: const [AutofillHints.telephoneNumberNational],
    decoration: InputDecoration(
      labelText: widget.label ?? t('Phone'),
      hintText: '12 345 678',
      prefixIcon: InkWell(
        onTap: _pickCountry,
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.only(left: 12, right: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.value.country.flag, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 4),
              Text(
                widget.value.country.dial,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: XC.ink),
              ),
              const Icon(Icons.arrow_drop_down_rounded, color: XC.ink2),
              Container(width: 1, height: 24, color: XC.line),
            ],
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------- pickers

class PickOption {
  const PickOption(this.value, this.label, {this.leading});
  final String value, label;
  final Widget? leading;
}

/// A searchable list in a bottom sheet. With [allowCustom], what was typed can be used
/// as it is ("Use “Kampong Som”") when it isn't in the list.
Future<String?> pickOption(BuildContext context, {required String title, required List<PickOption> options, String? selected, bool allowCustom = false}) {
  var query = '';
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        final q = query.trim().toLowerCase();
        final shown = q.isEmpty ? options : options.where((o) => o.label.toLowerCase().contains(q) || o.value.toLowerCase().contains(q)).toList();
        final exact = options.any((o) => o.label.toLowerCase() == q || o.value.toLowerCase() == q);
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
          child: SizedBox(
            height: MediaQuery.sizeOf(c).height * 0.72,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(color: XC.line, borderRadius: BorderRadius.circular(3)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                  child: Row(
                    children: [Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700))],
                  ),
                ),
                if (options.length > 7 || allowCustom)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                    child: TextField(
                      autofocus: allowCustom && options.isEmpty,
                      onChanged: (v) => set(() => query = v),
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        hintText: allowCustom ? t('Search or type your own') : t('Search'),
                        prefixIcon: const Icon(Icons.search_rounded),
                        isDense: true,
                      ),
                    ),
                  ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 16),
                    children: [
                      if (allowCustom && q.isNotEmpty && !exact)
                        ListTile(
                          leading: const Icon(Icons.add_circle_outline_rounded, color: XC.primary),
                          title: Text(
                            t('Use “{text}”', {'text': query.trim()}),
                            style: const TextStyle(color: XC.primary, fontWeight: FontWeight.w600),
                          ),
                          onTap: () => Navigator.pop(c, query.trim()),
                        ),
                      for (final o in shown)
                        ListTile(
                          leading: o.leading,
                          title: Text(o.label),
                          trailing: o.value == selected ? const Icon(Icons.check_rounded, color: XC.primary) : null,
                          onTap: () => Navigator.pop(c, o.value),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Looks like a text field; tapping opens a picker.
class PickerField extends StatelessWidget {
  const PickerField({super.key, required this.label, required this.value, required this.onTap, this.leading, this.hint});
  final String label;
  final String? value, hint;
  final Widget? leading;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: InputDecorator(
      isEmpty: value == null,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: leading == null ? null : Padding(padding: const EdgeInsets.only(left: 14, right: 8), child: leading),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        suffixIcon: const Icon(Icons.expand_more_rounded, color: XC.ink2),
      ),
      child: Text(value ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
    ),
  );
}

Future<String?> pickCountry(BuildContext context, String? current) => pickOption(
  context,
  title: t('Country'),
  allowCustom: true,
  selected: countryNamed(current)?.name ?? current,
  options: [for (final c in countries) PickOption(c.name, c.name, leading: Text(c.flag, style: const TextStyle(fontSize: 22)))],
);

/// Cities of the chosen country (Cambodia's provinces); any other city can be typed in.
Future<String?> pickCity(BuildContext context, {String? country, String? current}) {
  final inCambodia = country == null || country.trim().isEmpty || countryNamed(country)?.iso == 'KH';
  return pickOption(
    context,
    title: t('City'),
    allowCustom: true,
    selected: current,
    options: inCambodia ? [for (final c in cambodiaCities) PickOption(c, c, leading: const Icon(Icons.place_outlined, color: XC.ink2))] : const [],
  );
}

Future<String?> pickTimeZone(BuildContext context, String? current) => pickOption(
  context,
  title: t('Time zone'),
  selected: current,
  options: [
    for (final z in timeZones)
      PickOption(z, timeZoneLabel(z), leading: Text(countries.firstWhere((c) => c.timezone == z).flag, style: const TextStyle(fontSize: 22))),
  ],
);

const emailLanguages = {'en': ('English', 'GB'), 'km': ('ខ្មែរ Khmer', 'KH'), 'zh': ('中文 Chinese', 'CN')};

Future<String?> pickEmailLanguage(BuildContext context, String? current) => pickOption(
  context,
  title: t('Language for emails'),
  selected: current,
  options: [for (final e in emailLanguages.entries) PickOption(e.key, e.value.$1, leading: Text(flagEmoji(e.value.$2), style: const TextStyle(fontSize: 22)))],
);

// ---------------------------------------------------------------- skills

const popularSkills = [
  'HTML', 'CSS', 'JavaScript', 'TypeScript', 'React JS', 'Vue.js', 'Tailwind CSS', 'Node.js', 'Express', 'PHP', 'Laravel', //
  'Python', 'MySQL', 'PostgreSQL', 'Docker', 'Git', 'Excel', 'Sales', 'Customer service', 'Accounting', 'English', 'Marketing',
];

/// Add and remove skills like the website: chips with a bin, a box with Add, and popular skills to tap.
/// [onSave] gets the whole new list; it returns whether saving worked.
class SkillsEditor extends StatefulWidget {
  const SkillsEditor({super.key, required this.skills, required this.onSave});
  final List<String> skills;
  final Future<bool> Function(List<String> skills) onSave;
  @override
  State<SkillsEditor> createState() => _SkillsEditorState();
}

class _SkillsEditorState extends State<SkillsEditor> {
  late List<String> skills = [...widget.skills];
  final _input = TextEditingController();
  bool busy = false;

  /// Remove buttons show only while managing, so the list reads cleanly.
  bool managing = false;

  @override
  void didUpdateWidget(SkillsEditor old) {
    super.didUpdateWidget(old);
    if (!busy) skills = [...widget.skills];
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _set(List<String> next) async {
    final before = skills;
    setState(() {
      skills = next;
      busy = true;
    });
    final ok = await widget.onSave(next);
    if (!mounted) return;
    setState(() {
      busy = false;
      if (!ok) skills = before;
    });
  }

  void _add([String? raw]) {
    final parts = (raw ?? _input.text).split(',').map((x) => x.trim().toLowerCase()).where((x) => x.isNotEmpty);
    final have = skills.map((s) => s.toLowerCase()).toSet();
    final add = [
      for (final p in parts)
        if (!have.contains(p)) p,
    ];
    _input.clear();
    if (add.isEmpty) return;
    if (skills.length + add.length > 50) {
      toast(context, t('You can add up to 50 skills.'));
      return;
    }
    _set([...skills, ...add]);
  }

  @override
  Widget build(BuildContext context) {
    final have = skills.map((s) => s.toLowerCase()).toSet();
    final suggested = popularSkills.where((s) => !have.contains(s.toLowerCase())).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (skills.isNotEmpty) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in skills) _SkillPill(skill: s, onRemove: managing ? () => _set([...skills]..remove(s)) : null),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() => managing = !managing),
                icon: Icon(managing ? Icons.check_rounded : Icons.tune_rounded, size: 16),
                label: Text(managing ? t('Done') : t('Manage')),
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact, textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _add(),
                  decoration: InputDecoration(hintText: t('Add skill…'), isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: busy ? null : _add,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(t('Add')),
                style: OutlinedButton.styleFrom(shape: const StadiumBorder(), minimumSize: const Size(0, 46)),
              ),
            ],
          ),
          if (suggested.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: XC.line),
            ),
            Text(
              t('Popular skills'),
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: XC.ink2),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in suggested.take(12))
                  InkWell(
                    onTap: busy ? null : () => _add(s),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: EdgeInsets.fromLTRB(SkillLogo.has(s) ? 6 : 10, 4, 10, 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: XC.line),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (SkillLogo.has(s)) ...[SkillLogo(s, size: 14), const SizedBox(width: 5)],
                          Text('+ $s', style: const TextStyle(fontSize: 12.5, color: XC.ink)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SkillPill extends StatelessWidget {
  const _SkillPill({required this.skill, this.onRemove});
  final String skill;

  /// Null hides the remove button.
  final VoidCallback? onRemove;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(SkillLogo.has(skill) ? 6 : 11, onRemove == null ? 6 : 3, onRemove == null ? 11 : 3, onRemove == null ? 6 : 3),
    decoration: BoxDecoration(
      color: const Color(0xFFF1F4F9),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (SkillLogo.has(skill)) ...[SkillLogo(skill, size: 15), const SizedBox(width: 5)],
        Text(
          skill,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: XC.ink),
        ),
        if (onRemove != null)
          InkResponse(
            onTap: onRemove,
            radius: 16,
            child: const Padding(
              padding: EdgeInsets.all(5),
              child: Icon(Icons.close_rounded, size: 15, color: Color(0xFFDC2626)),
            ),
          ),
      ],
    ),
  );
}
