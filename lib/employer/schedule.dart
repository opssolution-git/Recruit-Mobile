import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'employer_api.dart';
import 'parts.dart';

/// Book an interview with people for one applicant.
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key, required this.company, required this.app});
  final EmployerCompany company;
  final ApplicationDetail app;
  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> with EmployerData {
  final _place = TextEditingController();
  final _link = TextEditingController();
  List<StaffMember> members = const [];
  late final Set<String> panel = {?context.read<AppState>().me?.id};
  late DateTime at;
  int minutes = 60;
  bool online = true, invite = true, saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    at = DateTime(now.year, now.month, now.day + 1, 9);
  }

  @override
  void dispose() {
    _place.dispose();
    _link.dispose();
    super.dispose();
  }

  @override
  Future<VoidCallback> fetch() async {
    final list = await api.members(widget.company.id);
    return () {
      // Someone can be listed twice with two roles.
      final seen = <String>{};
      members = list.where((m) => m.active && seen.add(m.id)).toList();
      panel.retainAll(seen);
    };
  }

  Future<void> _date() async {
    final today = dayOf(DateTime.now());
    final d = await showDatePicker(context: context, initialDate: at, firstDate: today, lastDate: DateTime(today.year + 1, today.month, today.day));
    if (d != null) setState(() => at = DateTime(d.year, d.month, d.day, at.hour, at.minute));
  }

  Future<void> _time() async {
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(at));
    if (time != null) setState(() => at = DateTime(at.year, at.month, at.day, time.hour, time.minute));
  }

  Future<void> _save() async {
    final link = _link.text.trim(), place = _place.text.trim();
    final uri = Uri.tryParse(link);
    if (at.isBefore(DateTime.now())) return toast(context, t('Choose a time in the future.'));
    if (online && (uri == null || uri.scheme != 'https' || uri.host.isEmpty)) return toast(context, t('Paste the meeting link (https://…).'));
    if (!online && place.isEmpty) return toast(context, t('Write where to meet.'));
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => saving = true);
    final ok = await change(
      () => api.scheduleInterview(
        widget.company.id,
        widget.app.id,
        at: at,
        minutes: minutes,
        location: online ? null : place,
        meetingUrl: online ? link : null,
        panel: panel.toList(),
        invite: invite,
      ),
      t('Interview scheduled.'),
    );
    if (!mounted) return;
    ok ? Navigator.of(context).pop() : setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: plainBar(t('Schedule interview')),
    body: whenLoaded(
      () => ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          ECard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.app.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text(widget.app.jobTitle, style: tSub),
              ],
            ),
          ),
          SectionTitle(t('When')),
          Row(
            spacing: 10,
            children: [
              Expanded(child: _Field(Icons.event_outlined, dayLabel(at), _date)),
              Expanded(child: _Field(Icons.schedule_rounded, clock(at), _time)),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in const [30, 45, 60, 90])
                Pick(label: t('{n} min', {'n': m}), selected: minutes == m, onTap: () => setState(() => minutes = m)),
            ],
          ),
          SectionTitle(t('Where')),
          Row(
            spacing: 8,
            children: [
              Pick(label: t('Online'), selected: online, onTap: () => setState(() => online = true)),
              Pick(label: t('In person'), selected: !online, onTap: () => setState(() => online = false)),
            ],
          ),
          const SizedBox(height: 10),
          online
              ? TextField(
                  key: const ValueKey('link'),
                  controller: _link,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: InputDecoration(hintText: t('Meeting link (https://…)'), prefixIcon: const Icon(Icons.link_rounded)),
                )
              : TextField(
                  key: const ValueKey('place'),
                  controller: _place,
                  maxLength: 300,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(hintText: t('Office address or room'), prefixIcon: const Icon(Icons.place_outlined), counterText: ''),
                ),
          SectionTitle(t('Interviewers')),
          ECard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final m in members)
                  CheckboxListTile(
                    value: panel.contains(m.id),
                    // The server takes at most ten people.
                    onChanged: !panel.contains(m.id) && panel.length >= 10 ? null : (on) => setState(() => on == true ? panel.add(m.id) : panel.remove(m.id)),
                    title: Text(m.name, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                    dense: true,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ECard(
            padding: EdgeInsets.zero,
            child: SwitchListTile.adaptive(
              value: invite,
              onChanged: (v) => setState(() => invite = v),
              activeTrackColor: XC.primary,
              title: Text(t('Email an invitation'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
              subtitle: Text(t('With the time and place, in the candidate’s language'), style: tSmall),
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: t('Schedule interview'), busy: saving, onPressed: _save),
        ],
      ),
    ),
  );
}

class _Field extends StatelessWidget {
  const _Field(this.icon, this.text, this.onTap);
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ECard(
    onTap: onTap,
    padding: const EdgeInsets.all(14),
    child: Row(
      children: [
        Icon(icon, size: 20, color: XC.primary),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600))),
      ],
    ),
  );
}
