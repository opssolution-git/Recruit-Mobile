import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'employer_api.dart';

// Shared pieces of the employer screens.

/// '2:30 PM'
String clock(DateTime d) => '${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// 'Today', 'Tomorrow' or '12 Dec 2026'.
String dayLabel(DateTime d) {
  final now = DateTime.now();
  if (dayOf(d) == dayOf(now)) return t('Today');
  if (dayOf(d) == DateTime(now.year, now.month, now.day + 1)) return t('Tomorrow');
  return shortDate(d);
}

/// 'Today, 2:30 PM'
String dayTime(DateTime d) => '${dayLabel(d)}, ${clock(d)}';

/// Text and background colours of a pipeline step, by what the candidate sees.
(Color, Color) statusColors(String status) => switch (status) {
  'interview' => (const Color(0xFF4338CA), const Color(0xFFEEF2FF)),
  'offer' => (const Color(0xFFB45309), const Color(0xFFFEF3C7)),
  'hired' => (const Color(0xFF15803D), const Color(0xFFE8F7EE)),
  'not_selected' || 'withdrawn' => (XC.ink2, const Color(0xFFF1F5F9)),
  _ => (XC.primaryDark, XC.primarySoft),
};

/// Text and background colours of a 0–100 score, with the website's bands.
(Color, Color) scoreColors(int score) => score >= 75
    ? (const Color(0xFF047857), const Color(0xFFECFDF5))
    : score >= 55
    ? (XC.primaryDark, XC.primarySoft)
    : score >= 35
    ? (const Color(0xFFB45309), const Color(0xFFFFFBEB))
    : (XC.ink2, const Color(0xFFF1F5F9));

/// White rounded card.
class ECard extends StatelessWidget {
  const ECard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Material(
    color: XC.card,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: XC.line)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
  );
}

/// Section title with an optional link on the right.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 0, 8),
    child: Row(
      children: [
        Expanded(child: Text(text, style: tH2)),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ],
    ),
  );
}

/// A choice in a row of filters.
class Pick extends StatelessWidget {
  const Pick({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? XC.primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? XC.primary : XC.line),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: selected ? Colors.white : XC.ink),
        ),
      ),
    ),
  );
}

/// [Pick]s in one sideways-scrolling row.
class PickRow extends StatelessWidget {
  const PickRow({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(spacing: 8, children: children),
  );
}

/// An applicant's photo, or their initials.
class ApplicantAvatar extends StatefulWidget {
  const ApplicantAvatar({super.key, required this.company, required this.applicationId, required this.name, required this.hasPhoto, this.size = 46});
  final EmployerCompany company;
  final String applicationId, name;
  final bool hasPhoto;
  final double size;

  /// Photos already loaded this run. Cleared on sign-out with [forget].
  static final _cache = <String, Future<Uint8List?>>{};
  static void forget() => _cache.clear();

  @override
  State<ApplicantAvatar> createState() => _ApplicantAvatarState();
}

class _ApplicantAvatarState extends State<ApplicantAvatar> {
  Future<Uint8List?>? _photo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ApplicantAvatar old) {
    super.didUpdateWidget(old);
    if (old.applicationId != widget.applicationId || old.hasPhoto != widget.hasPhoto) _load();
  }

  void _load() {
    final api = context.read<AppState>().api, path = '/employers/${widget.company.id}/applications/${widget.applicationId}/photo';
    _photo = widget.hasPhoto
        ? ApplicantAvatar._cache[path] ??= api.getBytes(path).then<Uint8List?>((b) => b).catchError((_) {
            ApplicantAvatar._cache.remove(path);
            return null;
          })
        : null;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _photo,
    builder: (_, snap) => snap.data == null
        ? Avatar(
            me: Me(id: '', email: widget.name.isEmpty ? '?' : widget.name, name: widget.name),
            size: widget.size,
          )
        : ClipOval(
            child: Image.memory(snap.data!, width: widget.size, height: widget.size, fit: BoxFit.cover, gaplessPlayback: true),
          ),
  );
}

/// The first real error of requests sent together with `(a, b).wait`.
Object _cause(Object e) {
  if (e is! ParallelWaitError) return e;
  final AsyncError? first = switch (e.errors) {
    (AsyncError? a, AsyncError? b) => a ?? b,
    (AsyncError? a, AsyncError? b, AsyncError? c, AsyncError? d) => a ?? b ?? c ?? d,
    _ => null,
  };
  return first?.error ?? e;
}

/// Loads employer data, and again after any change made in another screen ([AppState.employerChanges]).
mixin EmployerData<T extends StatefulWidget> on State<T> {
  String? error;
  bool loaded = false;
  int _run = 0;

  Api get api => context.read<AppState>().api;

  /// Fetch everything, then return the setState body that shows it.
  Future<VoidCallback> fetch();

  late final ValueNotifier<int> _changes = context.read<AppState>().employerChanges;

  @override
  void initState() {
    super.initState();
    _changes.addListener(load);
    load();
  }

  @override
  void dispose() {
    _changes.removeListener(load);
    super.dispose();
  }

  Future<void> load() async {
    final run = ++_run;
    try {
      final show = await fetch();
      if (!mounted || run != _run) return;
      setState(() {
        show();
        loaded = true;
        error = null;
      });
    } catch (problem) {
      if (!mounted || run != _run) return;
      final e = _cause(problem);
      final message = e is ApiException ? e.message : t('Something went wrong. Please try again.');
      // Keep what is already on screen; only say it could not refresh.
      loaded ? toast(context, message) : setState(() => error = message);
    }
  }

  /// Runs a change on the server, then every open screen reloads. True when it worked.
  Future<bool> change(Future<void> Function() f, [String? done]) async {
    var ok = false;
    await guard(context, () async {
      await f();
      ok = true;
    });
    if (ok) {
      _changes.value++;
      if (mounted && done != null) toast(context, done);
    }
    return ok;
  }

  /// Spinner or error until the first load, then [child].
  Widget whenLoaded(Widget Function() child) => error != null
      ? Center(
          child: EmptyState(
            icon: Icons.cloud_off_rounded,
            title: t('Couldn’t load this page'),
            body: error,
            action: OutlinedButton(
              onPressed: () {
                setState(() => error = null);
                load();
              },
              child: Text(t('Try again')),
            ),
          ),
        )
      : !loaded
      ? const Center(child: CircularProgressIndicator())
      : child();
}

AppBar plainBar(String title, {List<Widget>? actions}) => AppBar(
  backgroundColor: XC.bg,
  surfaceTintColor: Colors.transparent,
  title: Text(title, style: tH2),
  actions: actions,
);

/// Asks for a few words. Null when cancelled; an empty answer only when [optional].
Future<String?> askText(BuildContext context, {required String title, String? hint, required String action, bool optional = false, bool danger = false}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _AskText(title: title, hint: hint, action: action, optional: optional, danger: danger),
    );

class _AskText extends StatefulWidget {
  const _AskText({required this.title, this.hint, required this.action, required this.optional, required this.danger});
  final String title, action;
  final String? hint;
  final bool optional, danger;
  @override
  State<_AskText> createState() => _AskTextState();
}

class _AskTextState extends State<_AskText> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: Colors.white,
    title: Text(widget.title, style: tH2),
    content: SizedBox(
      width: 400,
      child: TextField(
        controller: _text,
        autofocus: !widget.optional,
        minLines: 3,
        maxLines: 6,
        maxLength: 2000,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(hintText: widget.hint, counterText: ''),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Cancel'))),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: widget.danger ? XC.red : XC.primary),
        onPressed: !widget.optional && _text.text.trim().isEmpty ? null : () => Navigator.pop(context, _text.text.trim()),
        child: Text(widget.action),
      ),
    ],
  );
}
