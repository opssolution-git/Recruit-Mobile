import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../app_state.dart';
import '../candidate.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'applications.dart';
import 'cv_viewer.dart';
import 'my_profile.dart';
import 'setup_guide.dart';

/// Apply for a job inside the app, like the website's apply panel:
/// your profile and CV, then the employer's questions, then sent.
class ApplyScreen extends StatefulWidget {
  const ApplyScreen({super.key, required this.job});
  final Job job;

  /// Opens the apply screen, or sign-in first for a guest.
  static Future<void> open(BuildContext context, Job job) async {
    final st = context.read<AppState>();
    if (st.me == null) {
      final go = await confirm(context, t('Sign in to apply. It takes a minute.'), t('Sign in'));
      if (go == true && context.mounted) {
        Navigator.of(context).popUntil((r) => r.isFirst);
        st
          ..returnTo = (job: job, action: 'apply')
          ..leaveGuest();
      }
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ApplyScreen(job: job)));
  }

  @override
  State<ApplyScreen> createState() => _ApplyScreenState();
}

class _ApplyScreenState extends State<ApplyScreen> {
  CandidateProfile? profile;
  Application? existing;
  bool loaded = false, busy = false, onQuestions = false;
  String? loadError, cvId;
  bool cvTouched = false;
  ({String id, String? interviewId})? sent;
  final answers = <String, String>{};
  final _text = <String, TextEditingController>{};

  Job get job => widget.job;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => loadError = null);
    final api = context.read<AppState>().api;
    try {
      final results = await Future.wait([api.candidateProfile(), api.applications().catchError((_) => <Application>[])]);
      if (!mounted) return;
      final p = results[0] as CandidateProfile?;
      final apps = results[1] as List<Application>;
      setState(() {
        profile = p;
        existing = apps.where((a) => a.jobId == job.id && a.status != 'withdrawn').firstOrNull;
        // Start with the latest CV, as on the website.
        if (!cvTouched && p != null && p.files.isNotEmpty) cvId = p.files.first.id;
        loaded = true;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          loadError = '$e';
          loaded = true;
        });
      }
    }
  }

  Future<void> _setUpProfile() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SetupGuide()));
    if (mounted) _load();
  }

  Future<void> _uploadCv() async {
    setState(() => busy = true);
    final ok = await pickAndUploadCv(context);
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) {
      cvTouched = false; // pick the new one (newest first)
      await _load();
    }
  }

  void _pick(String? id) => setState(() {
    cvTouched = true;
    cvId = id;
  });

  void _next() {
    if (job.questions.isEmpty) {
      _send();
    } else {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => onQuestions = true);
    }
  }

  Future<void> _send() async {
    FocusManager.instance.primaryFocus?.unfocus();
    for (final q in job.questions) {
      if (q.required && (answers[q.id] ?? '').trim().isEmpty) {
        toast(context, t('Please answer: {q}', {'q': q.label}));
        return;
      }
    }
    setState(() => busy = true);
    try {
      final r = await context.read<AppState>().api.apply(
        job.id,
        cvFileId: cvId,
        answers: [
          for (final q in job.questions)
            if ((answers[q.id] ?? '').trim().isNotEmpty)
              {'id': q.id, 'value': q.type == 'number' ? (num.tryParse(answers[q.id]!.trim()) ?? answers[q.id]!.trim()) : answers[q.id]!.trim()},
        ],
      );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => sent = r);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'ALREADY_APPLIED') {
        await _load();
      } else {
        toast(context, e.message);
      }
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottomBar = _bottomBar();
    return Scaffold(
      backgroundColor: XC.bg,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(16, top + 72, 16, bottomBar == null ? 40 : 130),
            children: [
              _JobHeader(job: job),
              const SizedBox(height: 14),
              ..._content(),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: top + 76,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [XC.bg, XC.bg.withValues(alpha: 0.94), XC.bg.withValues(alpha: 0)],
                    stops: const [0, 0.75, 1],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            top: top + 8,
            right: 16,
            child: LiquidGlassLayer(
              settings: LiquidGlassSettings.ios27RegularLight(),
              child: Row(
                children: [
                  LightGlassButton(
                    icon: onQuestions && sent == null ? Icons.arrow_back_ios_new_rounded : Icons.close_rounded,
                    tooltip: t('Back'),
                    onTap: () => onQuestions && sent == null ? setState(() => onQuestions = false) : Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Text(t('Apply for this job'), style: tH2),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: bottomBar,
    );
  }

  List<Widget> _content() {
    if (!loaded) {
      return [
        const Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
        ),
      ];
    }
    if (loadError != null) {
      return [
        EmptyState(
          icon: Icons.wifi_off_rounded,
          title: t('Couldn’t load your profile'),
          body: loadError,
          action: OutlinedButton(onPressed: _load, child: Text(t('Try again'))),
        ),
      ];
    }
    if (sent != null) return [_Sent(job: job, interviewId: sent!.interviewId)];
    final e = existing;
    if (e != null) return [_AlreadyApplied(app: e)];
    final p = profile;
    if (p == null) {
      return [
        PCard(
          child: Column(
            children: [
              const Icon(Icons.person_add_alt_1_rounded, size: 40, color: XC.primary),
              const SizedBox(height: 10),
              Text(t('Set up your profile'), style: tTitle, textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Text(t('Employers see it when you apply. It takes about 3 minutes.'), style: tSub, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              PrimaryButton(label: t('Start'), icon: Icons.arrow_forward_rounded, onPressed: _setUpProfile),
            ],
          ),
        ),
      ];
    }
    return onQuestions ? _questions(p) : _details(p);
  }

  List<Widget> _details(CandidateProfile p) => [
    if (job.aiInterview) ...[const _AiNote(), const SizedBox(height: 12)],
    _StepTitle(n: 1, total: job.questions.isEmpty ? 1 : 2, title: t('Your profile')),
    PCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const MyAvatar(size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.fullName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                if (p.headline != null) Text(p.headline!, style: tSub, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text([?p.email, ?p.phone].join(' · '), style: tSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          TextButton(
            onPressed: () async {
              if (await editBasics(context, p) == true) _load();
            },
            child: Text(t('Edit')),
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    _StepTitle(title: t('Your CV')),
    PCard(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
      child: Column(
        children: [
          for (final f in p.files) _CvOption(file: f, selected: cvId == f.id, onTap: () => _pick(f.id)),
          _CvOption(file: null, selected: cvId == null, onTap: () => _pick(null)),
          const Divider(height: 8, color: XC.line),
          ListTile(
            onTap: busy ? null : _uploadCv,
            leading: busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2))
                : const Icon(Icons.upload_rounded, color: XC.primary),
            title: Text(
              t('Upload a new CV'),
              style: const TextStyle(color: XC.primary, fontWeight: FontWeight.w700),
            ),
            subtitle: Text('PDF, DOCX, JPG, PNG · 5 MB', style: tSmall),
          ),
        ],
      ),
    ),
    const SizedBox(height: 12),
    Text(t('The employer will see your profile and the CV you choose.'), style: tSmall, textAlign: TextAlign.center),
  ];

  List<Widget> _questions(CandidateProfile p) {
    final cv = p.files.where((f) => f.id == cvId).firstOrNull;
    return [
      _StepTitle(n: 2, total: 2, title: t('Questions from the employer')),
      PCard(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(
          children: [
            const Icon(Icons.description_outlined, color: XC.ink2, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${p.fullName} · ${cv?.fileName ?? t('No CV')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
            TextButton(onPressed: () => setState(() => onQuestions = false), child: Text(t('Edit'))),
          ],
        ),
      ),
      const SizedBox(height: 12),
      for (final q in job.questions) ...[_question(q), const SizedBox(height: 12)],
    ];
  }

  Widget _question(ScreeningQuestion q) {
    final label = '${q.label}${q.required ? ' *' : ''}';
    if (q.type == 'yes_no') {
      return PCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final v in ['yes', 'no']) ...[
                  Expanded(
                    child: _Choice(label: v == 'yes' ? t('Yes') : t('No'), selected: answers[q.id] == v, onTap: () => setState(() => answers[q.id] = v)),
                  ),
                  if (v == 'yes') const SizedBox(width: 10),
                ],
              ],
            ),
          ],
        ),
      );
    }
    final c = _text.putIfAbsent(q.id, () => TextEditingController(text: answers[q.id]));
    return PCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          TextField(
            controller: c,
            onChanged: (v) => answers[q.id] = v,
            keyboardType: q.type == 'number' ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.multiline,
            minLines: q.type == 'number' ? 1 : 3,
            maxLines: q.type == 'number' ? 1 : 6,
            maxLength: q.type == 'number' ? null : 5000,
            decoration: InputDecoration(hintText: q.type == 'number' ? '0' : t('Your answer')),
          ),
        ],
      ),
    );
  }

  Widget? _bottomBar() {
    if (!loaded || loadError != null || sent != null || existing != null || profile == null) return null;
    final last = onQuestions || job.questions.isEmpty;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [XC.bg.withValues(alpha: 0), XC.bg.withValues(alpha: 0.9), XC.bg],
          stops: const [0, 0.35, 1],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
          child: PrimaryButton(
            label: last ? t('Send application') : t('Next'),
            icon: last ? Icons.send_rounded : Icons.arrow_forward_rounded,
            busy: busy,
            onPressed: busy ? null : (last ? _send : _next),
          ),
        ),
      ),
    );
  }
}

class _JobHeader extends StatelessWidget {
  const _JobHeader({required this.job});
  final Job job;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      CompanyLogo(company: job.company, size: 46),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              job.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            Text(job.company.name, style: tSub),
          ],
        ),
      ),
    ],
  );
}

class _StepTitle extends StatelessWidget {
  const _StepTitle({required this.title, this.n, this.total});
  final String title;
  final int? n, total;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
    child: Row(
      children: [
        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const Spacer(),
        if (n != null && total! > 1)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            decoration: BoxDecoration(color: XC.primarySoft, borderRadius: BorderRadius.circular(20)),
            child: Text(
              t('Step {n} of {total}', {'n': n, 'total': total}),
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: XC.primary),
            ),
          ),
      ],
    ),
  );
}

/// One CV to choose (or, with no file, "Apply without a CV").
class _CvOption extends StatelessWidget {
  const _CvOption({required this.file, required this.selected, required this.onTap});
  final CvFile? file;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final f = file;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      margin: const EdgeInsets.symmetric(vertical: 3),
      decoration: BoxDecoration(
        color: selected ? XC.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: selected ? XC.primary.withValues(alpha: 0.5) : Colors.transparent),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.only(left: 10, right: 4),
        leading: Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: selected ? XC.primary : XC.ink2),
        title: Text(
          f?.fileName ?? t('Apply without a CV'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w600, color: f == null ? XC.ink2 : XC.ink),
        ),
        subtitle: f == null ? null : Text('${(f.size / 1024).round()} kB${f.createdAt == null ? '' : ' · ${formatDate(f.createdAt!)}'}', style: tSmall),
        trailing: f == null
            ? null
            : IconButton(
                tooltip: t('Preview'),
                icon: const Icon(Icons.visibility_outlined, color: XC.primary),
                onPressed: () => CvViewer.open(context, f),
              ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? XC.primarySoft : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: selected ? XC.primary : XC.line),
      ),
      child: Text(
        label,
        style: TextStyle(fontWeight: FontWeight.w600, color: selected ? XC.primary : XC.ink),
      ),
    ),
  );
}

class _AiNote extends StatelessWidget {
  const _AiNote();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFF5F3FF),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFDDD6FE)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.smart_toy_outlined, size: 20, color: Color(0xFF6D28D9)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            t('This job starts with a short AI interview (about 15 minutes). You do it on a laptop or computer with a camera and microphone.'),
            style: const TextStyle(fontSize: 13, color: Color(0xFF4C1D95), height: 1.4),
          ),
        ),
      ],
    ),
  );
}

/// After sending: done, and for AI-interview jobs, how to take the interview on a computer.
class _Sent extends StatelessWidget {
  const _Sent({required this.job, required this.interviewId});
  final Job job;
  final String? interviewId;
  @override
  Widget build(BuildContext context) {
    final link = interviewId == null ? null : '$apiBase/me/interviews/$interviewId';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PCard(
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(color: Color(0xFFDCFCE7), shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, size: 36, color: Color(0xFF15803D)),
              ),
              const SizedBox(height: 12),
              Text(t('Application sent'), style: tTitle, textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Text(
                t('{company} has your application. We’ll let you know when it moves forward.', {'company': job.company.name}),
                style: tSub,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        if (link != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F3FF),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFDDD6FE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.smart_toy_outlined, color: Color(0xFF6D28D9)),
                    const SizedBox(width: 8),
                    Text(
                      t('Next: your AI interview'),
                      style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF4C1D95), fontSize: 15),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  t('Open this link on a laptop or computer with a camera and microphone. It takes about 15 minutes.'),
                  style: const TextStyle(fontSize: 13, color: Color(0xFF4C1D95), height: 1.4),
                ),
                const SizedBox(height: 10),
                SelectableText(
                  link,
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF6D28D9), fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: link));
                        toast(context, t('Link copied'));
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: Text(t('Copy link')),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => SharePlus.instance.share(ShareParams(text: '${t('My AI interview for {job}', {'job': job.title})}\n$link')),
                      icon: const Icon(Icons.ios_share_rounded, size: 16),
                      label: Text(t('Send to computer')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        PrimaryButton(
          label: t('Track my applications'),
          icon: Icons.assignment_outlined,
          onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const ApplicationsScreen())),
        ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t('Back to the job'))),
      ],
    );
  }
}

class _AlreadyApplied extends StatelessWidget {
  const _AlreadyApplied({required this.app});
  final Application app;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PCard(
        child: Column(
          children: [
            const Icon(Icons.task_alt_rounded, size: 44, color: Color(0xFF15803D)),
            const SizedBox(height: 10),
            Text(t('You already applied for this job'), style: tTitle, textAlign: TextAlign.center),
            if (app.appliedAt != null) ...[
              const SizedBox(height: 4),
              Text(t('Applied {date}', {'date': formatDate(app.appliedAt!)}), style: tSub),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      PrimaryButton(
        label: t('Track my applications'),
        icon: Icons.assignment_outlined,
        onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const ApplicationsScreen())),
      ),
    ],
  );
}
