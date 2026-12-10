import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../candidate.dart';
import '../flags.dart';
import '../link_brand.dart';
import '../profile_inputs.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'cv_viewer.dart';
import 'setup_guide.dart';
import 'cv_autofill.dart';

/// "My profile", as on the website: who you are, then Skills, About,
/// Experience, Education, Languages and CVs. A new job seeker gets the setup guide.
class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key});
  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  CandidateProfile? profile;
  bool loaded = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await context.read<AppState>().api.candidateProfile();
      if (mounted) {
        setState(() {
          profile = p;
          loaded = true;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          loaded = true;
          error = '$e';
        });
      }
    }
  }

  Future<void> _setup([int step = 0]) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SetupGuide(startStep: step)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final p = profile;
    return Scaffold(
      backgroundColor: XC.bg,
      body: Stack(
        children: [
          if (!loaded)
            const Center(child: CircularProgressIndicator(strokeWidth: 2.4))
          else if (error != null)
            EmptyState(
              icon: Icons.wifi_off_rounded,
              title: t('Couldn’t load your profile'),
              body: error,
              action: OutlinedButton(onPressed: _load, child: Text(t('Try again'))),
            )
          else if (p == null)
            _NoProfile(onStart: _setup)
          else
            RefreshIndicator(
              onRefresh: _load,
              edgeOffset: top + 60,
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, top + 72, 16, 40),
                children: [
                  _Header(profile: p, onChanged: _load),
                  if (p.missing > 0) ...[const SizedBox(height: 12), _Progress(profile: p, onTap: () => _setup(1))],
                  const SizedBox(height: 12),
                  ProfileSections(profile: p, onChanged: _load),
                  const SizedBox(height: 12),
                  _OpenToEmployers(profile: p),
                ],
              ),
            ),
          // Soft fade under the floating header so content never shows through the title.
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
          // Glass back button over the page.
          Positioned(
            left: 12,
            top: top + 8,
            right: 16,
            child: LiquidGlassLayer(
              settings: LiquidGlassSettings.ios27RegularLight(),
              child: Row(
                children: [
                  LightGlassButton(icon: Icons.arrow_back_ios_new_rounded, tooltip: t('Back'), onTap: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 12),
                  Text(t('My profile'), style: tH2),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Talent search opt-in: off until the job seeker turns it on.
class _OpenToEmployers extends StatefulWidget {
  const _OpenToEmployers({required this.profile});
  final CandidateProfile profile;
  @override
  State<_OpenToEmployers> createState() => _OpenToEmployersState();
}

class _OpenToEmployersState extends State<_OpenToEmployers> {
  late bool on = widget.profile.openToEmployers;
  bool busy = false;

  @override
  void didUpdateWidget(_OpenToEmployers old) {
    super.didUpdateWidget(old);
    if (old.profile != widget.profile) on = widget.profile.openToEmployers;
  }

  Future<void> _set(bool v) async {
    setState(() => busy = true);
    await guard(context, () async => on = await context.read<AppState>().api.setOpenToEmployers(v));
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => PCard(
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('Let employers find me'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text(t('Companies with the talent database can see your profile and CV and contact you, even for jobs you have not applied to.'), style: tSub),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Switch(value: on, onChanged: busy ? null : _set),
      ],
    ),
  );
}

class _NoProfile extends StatelessWidget {
  const _NoProfile({required this.onStart});
  final VoidCallback onStart;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MyAvatar(size: 84),
          const SizedBox(height: 18),
          Text(t('Set up your profile'), style: tTitle, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(t('Employers see it when you apply. It takes about 3 minutes.'), style: tSub, textAlign: TextAlign.center),
          const SizedBox(height: 22),
          GlassPillButton(label: t('Start'), icon: Icons.arrow_forward_rounded, expand: true, onTap: onStart),
        ],
      ),
    ),
  );
}

/// White card used for every block on this page.
class PCard extends StatelessWidget {
  const PCard({super.key, required this.child, this.padding = const EdgeInsets.all(18)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: XC.card,
      borderRadius: BorderRadius.circular(24),
      boxShadow: [BoxShadow(color: const Color(0xFF1E3A8A).withValues(alpha: 0.05), blurRadius: 16, offset: const Offset(0, 4))],
    ),
    child: child,
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.profile, required this.onChanged});
  final CandidateProfile profile;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    final p = profile;
    final pay = p.expectedSalary;
    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MyAvatar(size: 72),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.fullName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                    if (p.headline != null) Text(p.headline!, style: tSub),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final l in p.links)
                          _Chip(
                            leading: linkBrand(l.kind, l.url).mark,
                            label: linkBrand(l.kind, l.url).label,
                            blue: true,
                            trailing: Icons.open_in_new_rounded,
                            onTap: () => openUrl(context, l.url),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (p.location != null || p.country != null)
                _Chip(
                  outlined: true,
                  icon: Icons.place_outlined,
                  label: [p.location, p.country].whereType<String>().join(', '),
                  trailingText: countryFlag(p.country, p.location),
                ),
              if (p.email != null) _Chip(outlined: true, icon: Icons.mail_outline_rounded, label: p.email!),
              if (p.phone != null) _Chip(outlined: true, icon: Icons.phone_outlined, label: p.phone!),
            ],
          ),
          const SizedBox(height: 10),
          _Line(
            Icons.payments_outlined,
            pay == null
                ? t('Expected pay: not set')
                : t('Expected pay: {pay}', {'pay': '${p.salaryCurrency == 'USD' ? 'US\$' : '${p.salaryCurrency} '}${_money(pay)}/${t(p.salaryPeriod)}'}),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (p.createdAt != null) Expanded(child: Text(t('Joined {date}', {'date': _date(p.createdAt!)}), style: tSmall)),
              if (p.createdAt == null) const Spacer(),
              OutlinedButton.icon(
                onPressed: () async {
                  if (await editBasics(context, p) == true) onChanged();
                },
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: Text(t('Edit')),
                style: OutlinedButton.styleFrom(
                  shape: const StadiumBorder(),
                  side: const BorderSide(color: XC.line),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Icon(icon, size: 17, color: XC.ink2),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 14, color: XC.ink)),
        ),
      ],
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.icon, this.leading, this.trailing, this.trailingText, this.blue = false, this.outlined = false, this.onTap});
  final String label;
  final IconData? icon, trailing;
  final Widget? leading;
  final String? trailingText;
  final bool blue, outlined;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: outlined ? Colors.white : (blue ? XC.primarySoft : const Color(0xFFF1F5F9)),
    shape: StadiumBorder(side: outlined ? const BorderSide(color: XC.line) : BorderSide.none),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(leading == null ? 12 : 8, 6, 12, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 6)],
            if (icon != null) ...[Icon(icon, size: 15, color: blue ? XC.primary : XC.ink2), const SizedBox(width: 5)],
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: blue ? XC.primary : XC.ink, fontWeight: blue ? FontWeight.w600 : FontWeight.w500),
              ),
            ),
            if (trailingText != null) ...[const SizedBox(width: 5), Text(trailingText!, style: const TextStyle(fontSize: 14))],
            if (trailing != null) ...[const SizedBox(width: 4), Icon(trailing, size: 13, color: blue ? XC.primary : XC.ink2)],
          ],
        ),
      ),
    ),
  );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.profile, required this.onTap});
  final CandidateProfile profile;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final done = 7 - profile.missing;
    return GestureDetector(
      onTap: onTap,
      child: PCard(
        child: Row(
          children: [
            SizedBox(
              width: 46,
              height: 46,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(value: done / 7, strokeWidth: 4, color: kSky, backgroundColor: XC.primarySoft),
                  Text(
                    '${(done * 100 / 7).round()}%',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: kSky),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('Finish your profile'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(t('A full profile gets more replies from employers.'), style: tSub),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: XC.ink3),
          ],
        ),
      ),
    );
  }
}

/// The section list (Skills, About, Experience, Education, Languages, CVs),
/// each folding open like on the website.
class ProfileSections extends StatelessWidget {
  const ProfileSections({super.key, required this.profile, required this.onChanged});
  final CandidateProfile profile;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => PCard(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      children: [
        _Fold(
          title: t('Skills'),
          count: profile.skills.length,
          child: SkillsSection(profile: profile, onChanged: onChanged),
        ),
        _Fold(
          title: t('About'),
          child: AboutSection(profile: profile, onChanged: onChanged),
        ),
        _Fold(
          title: t('Experience'),
          count: profile.experiences.length,
          child: ExperienceSection(profile: profile, onChanged: onChanged),
        ),
        _Fold(
          title: t('Education'),
          count: profile.educations.length,
          child: EducationSection(profile: profile, onChanged: onChanged),
        ),
        _Fold(
          title: t('Languages'),
          count: profile.languages.length,
          child: LanguagesSection(profile: profile, onChanged: onChanged),
        ),
        _Fold(
          title: t('My CVs'),
          count: profile.files.length,
          last: true,
          open: true,
          child: CvSection(profile: profile, onChanged: onChanged),
        ),
      ],
    ),
  );
}

class _Fold extends StatefulWidget {
  const _Fold({required this.title, required this.child, this.count, this.last = false, this.open = false});
  final String title;
  final Widget child;
  final int? count;
  final bool last, open;
  @override
  State<_Fold> createState() => _FoldState();
}

class _FoldState extends State<_Fold> {
  late bool open = widget.open;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: widget.last ? null : const Border(bottom: BorderSide(color: XC.bg, width: 1.5)),
    ),
    child: Column(
      children: [
        InkWell(
          onTap: () => setState(() => open = !open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
            child: Row(
              children: [
                Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                if (widget.count != null && widget.count! > 0) ...[const SizedBox(width: 8), Tag('${widget.count}', fg: XC.ink2)],
                const Spacer(),
                AnimatedRotation(
                  turns: open ? 0.5 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: const Icon(Icons.keyboard_arrow_down_rounded, color: XC.ink2),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: open ? Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 16), child: widget.child) : const SizedBox(width: double.infinity),
        ),
      ],
    ),
  );
}

// ---------- Sections (also used by the setup guide) ----------

/// Runs a save, shows errors as a toast, then reloads.
Future<bool> _save(BuildContext context, Future<void> Function(Api api) run) async {
  final api = context.read<AppState>().api;
  try {
    await run(api);
    return true;
  } catch (e) {
    if (context.mounted) toast(context, '$e');
    return false;
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(onPressed: onTap, icon: const Icon(Icons.add_rounded, size: 20), label: Text(label)),
  );
}

class SkillsSection extends StatelessWidget {
  const SkillsSection({super.key, required this.profile, required this.onChanged});
  final CandidateProfile profile;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => SkillsEditor(
    skills: profile.skills,
    onSave: (skills) async {
      final ok = await _save(context, (api) => api.putSection('skills', skills));
      if (ok) onChanged();
      return ok;
    },
  );
}

class AboutSection extends StatelessWidget {
  const AboutSection({super.key, required this.profile, required this.onChanged});
  final CandidateProfile profile;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        profile.summary ?? t('A few lines about your work and what you are looking for.'),
        style: profile.summary == null ? tSub : const TextStyle(fontSize: 14.5, height: 1.55),
      ),
      _AddButton(
        label: profile.summary == null ? t('Write about you') : t('Edit'),
        onTap: () async {
          final text = await askText(
            context,
            title: t('About'),
            hint: t('e.g. Full stack developer with 3 years in React and Laravel. I enjoy building fast, clean apps and I am looking for a remote or Phnom Penh role.'),
            initial: profile.summary,
            lines: 8,
            max: 5000,
          );
          if (text == null || !context.mounted) return;
          if (await _save(context, (api) => api.updateCandidateProfile({'summary': text.trim().isEmpty ? null : text.trim()}))) onChanged();
        },
      ),
    ],
  );
}

class ExperienceSection extends StatelessWidget {
  const ExperienceSection({super.key, required this.profile, required this.onChanged});
  final CandidateProfile profile;
  final VoidCallback onChanged;

  Future<void> _edit(BuildContext context, [int? index]) async {
    final list = profile.experiences;
    final result = await editExperience(context, index == null ? null : list[index]);
    if (result == null || !context.mounted) return;
    final next = [...list];
    if (result == _delete) {
      next.removeAt(index!);
    } else if (index == null) {
      next.insert(0, result as Experience);
    } else {
      next[index] = result as Experience;
    }
    if (await _save(context, (api) => api.putSection('experiences', [for (final e in next) e.toJson()]))) onChanged();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < profile.experiences.length; i++)
        _Entry(
          icon: Icons.work_outline_rounded,
          title: profile.experiences[i].title,
          sub: profile.experiences[i].company,
          when: _range(profile.experiences[i].startDate, profile.experiences[i].endDate, t('Now')),
          onTap: () => _edit(context, i),
        ),
      _AddButton(label: t('Add experience'), onTap: () => _edit(context)),
    ],
  );
}

class EducationSection extends StatelessWidget {
  const EducationSection({super.key, required this.profile, required this.onChanged});
  final CandidateProfile profile;
  final VoidCallback onChanged;

  Future<void> _edit(BuildContext context, [int? index]) async {
    final list = profile.educations;
    final result = await editEducation(context, index == null ? null : list[index]);
    if (result == null || !context.mounted) return;
    final next = [...list];
    if (result == _delete) {
      next.removeAt(index!);
    } else if (index == null) {
      next.insert(0, result as Education);
    } else {
      next[index] = result as Education;
    }
    if (await _save(context, (api) => api.putSection('educations', [for (final e in next) e.toJson()]))) onChanged();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < profile.educations.length; i++)
        _Entry(
          icon: Icons.school_outlined,
          title: profile.educations[i].school,
          sub: [profile.educations[i].degree, profile.educations[i].fieldOfStudy].whereType<String>().join(' · '),
          when: _range(profile.educations[i].startDate, profile.educations[i].endDate, ''),
          onTap: () => _edit(context, i),
        ),
      _AddButton(label: t('Add education'), onTap: () => _edit(context)),
    ],
  );
}

class LanguagesSection extends StatelessWidget {
  const LanguagesSection({super.key, required this.profile, required this.onChanged});
  final CandidateProfile profile;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) {
    final list = profile.languages;
    Future<void> put(List<SpokenLanguage> next) async {
      if (await _save(context, (api) => api.putSection('languages', [for (final l in next) l.toJson()]))) onChanged();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final l in list) _LanguageChip(language: l, onDelete: () => put([...list]..remove(l))),
          ],
        ),
        _AddButton(
          label: t('Add language'),
          onTap: () async {
            final l = await pickLanguage(context, taken: {for (final x in list) x.language});
            if (l != null) await put([...list, l]);
          },
        ),
      ],
    );
  }
}

class CvSection extends StatefulWidget {
  const CvSection({super.key, required this.profile, required this.onChanged});
  final CandidateProfile profile;
  final VoidCallback onChanged;
  @override
  State<CvSection> createState() => _CvSectionState();
}

class _CvSectionState extends State<CvSection> {
  bool busy = false;

  Future<void> _upload() async {
    setState(() => busy = true);
    final ok = await pickAndUploadCv(context);
    if (mounted) setState(() => busy = false);
    if (ok) widget.onChanged();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final f in widget.profile.files)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => CvViewer.open(context, f),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            decoration: BoxDecoration(
              border: Border.all(color: XC.line),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: XC.redSoft, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    f.fileName.split('.').last.toUpperCase(),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: XC.red),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        f.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text('${(f.size / 1024).round()} kB${f.createdAt == null ? '' : ' · ${_date(f.createdAt!)}'}', style: tSmall),
                    ],
                  ),
                ),
                if (widget.profile.cvReadingAvailable)
                  IconButton(
                    tooltip: t('Fill profile from CV'),
                    icon: const Icon(Icons.auto_awesome_rounded, color: XC.primary),
                    onPressed: () async {
                      if (await fillProfileFromCv(context, widget.profile, f)) widget.onChanged();
                    },
                  ),
                IconButton(
                  tooltip: t('Preview'),
                  icon: const Icon(Icons.visibility_outlined, color: XC.primary),
                  onPressed: () => CvViewer.open(context, f),
                ),
                IconButton(
                  tooltip: t('Delete'),
                  icon: const Icon(Icons.delete_outline_rounded, color: XC.ink2),
                  onPressed: () async {
                    if (await confirm(context, t('Delete this CV?'), t('Delete')) != true || !context.mounted) return;
                    if (await _save(context, (api) => api.deleteCv(f.id))) widget.onChanged();
                  },
                ),
              ],
            ),
          ),
        ),
      InkWell(
        onTap: busy ? null : _upload,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            color: XC.primarySoft.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kSky.withValues(alpha: 0.35)),
          ),
          child: Column(
            children: [
              busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                  : const Icon(Icons.upload_rounded, color: XC.primary),
              const SizedBox(height: 4),
              Text(
                t('Upload a new CV'),
                style: const TextStyle(color: XC.primary, fontWeight: FontWeight.w700),
              ),
              Text('PDF, DOCX, JPG, PNG · 5 MB', style: tSmall),
            ],
          ),
        ),
      ),
    ],
  );
}

const _cvTypes = {
  'pdf': 'application/pdf',
  'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
};

/// Pick a PDF, DOCX, JPG or PNG (5 MB at most) and add it to the candidate's CVs. True when one was uploaded.
Future<bool> pickAndUploadCv(BuildContext context) async {
  final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: _cvTypes.keys.toList());
  if (picked.isEmpty || !context.mounted) return false;
  final f = picked.single;
  final bytes = await f.xFile.readAsBytes();
  if (!context.mounted) return false;
  if (bytes.length > 5 * 1024 * 1024) {
    toast(context, t('This file is over 5 MB. Choose a smaller one.'));
    return false;
  }
  final type = _cvTypes[(f.extension ?? '').toLowerCase()];
  if (type == null) return false;
  return _save(context, (api) => api.uploadCv(f.name, type, bytes));
}

class _Entry extends StatelessWidget {
  const _Entry({required this.icon, required this.title, required this.sub, required this.when, required this.onTap});
  final IconData icon;
  final String title, sub, when;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: XC.primarySoft, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 20, color: XC.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                if (sub.isNotEmpty) Text(sub, style: tSub),
                if (when.isNotEmpty) Text(when, style: tSmall),
              ],
            ),
          ),
          const Icon(Icons.edit_outlined, size: 18, color: XC.ink3),
        ],
      ),
    ),
  );
}

// ---------- Editors (bottom sheets) ----------

const _delete = Object();

Future<bool?> confirm(BuildContext context, String title, String action) => showAppSheet<bool>(
  context,
  builder: (c) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 18),
      PrimaryButton(label: action, color: XC.red, onPressed: () => Navigator.pop(c, true)),
      TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Cancel'))),
    ],
  ),
);

/// A sheet with a title, fields and Save. [onSave] returns the value to close with (null keeps it open).
Future<T?> _formSheet<T>(
  BuildContext context, {
  required String title,
  required List<Widget> Function(StateSetter set) fields,
  required T? Function() onSave,
  bool canDelete = false,
}) {
  // One set of fields shared by the scrolling body and the Save button below it.
  StateSetter? refresh;
  return showExpandableSheet<T>(
    context,
    body: (c) => StatefulBuilder(
      builder: (c, set) {
        refresh = set;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            for (final f in fields(set)) Padding(padding: const EdgeInsets.only(bottom: 12), child: f),
          ],
        );
      },
    ),
    footer: (c) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrimaryButton(
          label: t('Save'),
          onPressed: () {
            final v = onSave();
            if (v != null) {
              Navigator.pop(c, v);
            } else {
              refresh?.call(() {});
            }
          },
        ),
        if (canDelete)
          TextButton(
            onPressed: () => Navigator.pop(c, _delete as T),
            child: Text(t('Delete'), style: const TextStyle(color: XC.red)),
          ),
      ],
    ),
  );
}

/// Look of the profile form fields: soft grey fill, no border, blue edge while typing, optional icon.
InputDecoration _sheetDecoration(String label, {IconData? icon, Widget? suffix}) {
  OutlineInputBorder edge(Color c, [double w = 0]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: w == 0 ? BorderSide.none : BorderSide(color: c, width: w));
  return InputDecoration(
    labelText: label,
    filled: true,
    fillColor: const Color.fromARGB(255, 241, 241, 241),
    prefixIcon: icon == null ? null : Icon(icon, size: 20, color: XC.ink3),
    suffixIcon: suffix,
    border: edge(Colors.transparent),
    enabledBorder: edge(const Color.fromARGB(0, 151, 151, 151)),
    focusedBorder: edge(XC.primary, 1.5),
    contentPadding: EdgeInsets.fromLTRB(icon == null ? 16 : 4, 16, 16, 16),
  );
}

Widget _field(TextEditingController c, String label, {int lines = 1, TextInputType? keyboard, int? max, IconData? icon}) => TextField(
  controller: c,
  minLines: lines,
  maxLines: lines == 1 ? 1 : lines + 4,
  maxLength: max,
  keyboardType: keyboard,
  textCapitalization: keyboard == null ? TextCapitalization.sentences : TextCapitalization.none,
  decoration: _sheetDecoration(label, icon: lines == 1 ? icon : null),
);

/// Ask for one piece of text.
Future<String?> askText(BuildContext context, {required String title, String? hint, String? initial, int lines = 1, int? max}) {
  final c = TextEditingController(text: initial);
  return _formSheet<String>(
    context,
    title: title,
    fields: (_) => [
      TextField(
        controller: c,
        autofocus: true,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 4,
        maxLength: max,
        textCapitalization: TextCapitalization.sentences,
        // Plain writing area on the sheet: no box around it.
        decoration: InputDecoration(
          hintText: hint,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
        ),
      ),
    ],
    onSave: () => c.text,
  );
}

class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.value, required this.onPick, this.emptyText, this.future = false});
  final String label;
  final String? value, emptyText;
  final bool future;
  final ValueChanged<String?> onPick;
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () async {
      final now = DateTime.now();
      final d = await showDatePicker(
        context: context,
        initialDate: DateTime.tryParse(value ?? '') ?? now,
        firstDate: DateTime(1950),
        lastDate: future ? DateTime(now.year + 8) : now,
      );
      if (d != null) onPick('${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}');
    },
    child: InputDecorator(
      decoration: _sheetDecoration(
        label,
        icon: Icons.calendar_month_outlined,
        suffix: value != null && emptyText != null ? IconButton(icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => onPick(null)) : null,
      ),
      child: Text(value == null ? (emptyText ?? '') : _month(value!), style: TextStyle(color: value == null ? XC.ink3 : XC.ink)),
    ),
  );
}

Future<Object?> editExperience(BuildContext context, Experience? e) {
  final title = TextEditingController(text: e?.title), company = TextEditingController(text: e?.company);
  final location = TextEditingController(text: e?.location), about = TextEditingController(text: e?.description);
  String? start = e?.startDate, end = e?.endDate;
  return _formSheet<Object>(
    context,
    title: e == null ? t('Add experience') : t('Edit experience'),
    canDelete: e != null,
    fields: (set) => [
      _field(title, t('Job title'), icon: Icons.work_outline_rounded),
      _field(company, t('Company'), icon: Icons.apartment_rounded),
      _field(location, t('Location (optional)'), icon: Icons.place_outlined),
      Row(
        children: [
          Expanded(
            child: _DateField(label: t('Start'), value: start, onPick: (v) => set(() => start = v)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _DateField(label: t('End'), value: end, emptyText: t('Now'), onPick: (v) => set(() => end = v)),
          ),
        ],
      ),
      _field(about, t('What you did (optional)'), lines: 3, max: 10000),
    ],
    onSave: () {
      if (title.text.trim().isEmpty || company.text.trim().isEmpty || start == null) {
        toast(context, t('Fill in the job title, company and start date.'));
        return null;
      }
      return Experience(
        title: title.text.trim(),
        company: company.text.trim(),
        location: location.text.trim().isEmpty ? null : location.text.trim(),
        startDate: start!,
        endDate: end,
        description: about.text.trim().isEmpty ? null : about.text.trim(),
      );
    },
  );
}

Future<Object?> editEducation(BuildContext context, Education? e) {
  final school = TextEditingController(text: e?.school), degree = TextEditingController(text: e?.degree);
  final field = TextEditingController(text: e?.fieldOfStudy);
  String? start = e?.startDate, end = e?.endDate;
  return _formSheet<Object>(
    context,
    title: e == null ? t('Add education') : t('Edit education'),
    canDelete: e != null,
    fields: (set) => [
      _field(school, t('School or university'), icon: Icons.school_outlined),
      _field(degree, t('Degree'), icon: Icons.workspace_premium_outlined),
      _field(field, t('Field of study (optional)'), icon: Icons.menu_book_outlined),
      Row(
        children: [
          Expanded(
            child: _DateField(label: t('Start'), value: start, future: true, onPick: (v) => set(() => start = v)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _DateField(label: t('End'), value: end, future: true, emptyText: '—', onPick: (v) => set(() => end = v)),
          ),
        ],
      ),
    ],
    onSave: () {
      if (school.text.trim().isEmpty || degree.text.trim().isEmpty || start == null) {
        toast(context, t('Fill in the school, degree and start date.'));
        return null;
      }
      return Education(
        school: school.text.trim(),
        degree: degree.text.trim(),
        fieldOfStudy: field.text.trim().isEmpty ? null : field.text.trim(),
        startDate: start!,
        endDate: end,
      );
    },
  );
}

/// Languages people list most in Cambodia, by ISO code.
/// Language names in English; the flag beside each shows the country.
const spokenLanguages = {
  'km': 'Khmer',
  'en': 'English',
  'zh': 'Chinese',
  'th': 'Thai',
  'vi': 'Vietnamese',
  'ja': 'Japanese',
  'ko': 'Korean',
  'fr': 'French',
  'de': 'German',
  'es': 'Spanish',
};
const _proficiency = {'native': 'Native', 'fluent': 'Fluent', 'working': 'Working', 'basic': 'Basic'};

Future<SpokenLanguage?> pickLanguage(BuildContext context, {required Set<String> taken}) {
  String? lang;
  var level = 'fluent';
  return _formSheet<SpokenLanguage>(
    context,
    title: t('Add language'),
    fields: (set) => [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final e in spokenLanguages.entries.where((e) => !taken.contains(e.key)))
            _ChoicePill(
              leading: languageFlag(e.key),
              label: e.value,
              on: lang == e.key,
              onTap: () => set(() => lang = e.key),
            ),
        ],
      ),
      Text(t('Level'), style: tH2),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final e in _proficiency.entries) _ChoicePill(label: t(e.value), on: level == e.key, onTap: () => set(() => level = e.key)),
        ],
      ),
    ],
    onSave: () => lang == null ? null : SpokenLanguage(lang!, level),
  );
}

/// Name, headline, contact, pay and links.
Future<bool?> editBasics(BuildContext context, CandidateProfile p) async {
  final name = TextEditingController(text: p.fullName), headline = TextEditingController(text: p.headline);
  final phone = PhoneValue.parse(p.phone, fallback: countryNamed(p.country));
  final pay = TextEditingController(text: p.expectedSalary == null ? '' : _money(p.expectedSalary!).replaceAll(',', ''));
  var period = p.salaryPeriod, currency = p.salaryCurrency;
  String? country = p.country, city = p.location, zone = p.timezone;
  var emailLang = p.preferredLanguage;
  // Links: up to 6 (the server's limit), any site; the kind can be chosen or is worked out from the address.
  final links = [for (final l in p.links) _LinkDraft(l.kind, l.url)];
  if (links.isEmpty) links.add(_LinkDraft('portfolio', ''));
  final ok = await _formSheet<bool>(
    context,
    title: t('Edit profile'),
    fields: (set) => [
      _field(name, t('Full name'), icon: Icons.person_outline_rounded),
      _field(headline, t('Job title, e.g. Full Stack Developer'), icon: Icons.badge_outlined),
      PhoneField(value: phone),
      Row(
        children: [
          Expanded(child: _field(pay, t('Expected pay'), keyboard: const TextInputType.numberWithOptions(decimal: true))),
          const SizedBox(width: 6),
          DropdownButton<String>(
            value: currency,
            underline: const SizedBox(),
            items: [
              for (final x in ['USD', 'KHR']) DropdownMenuItem(value: x, child: Text(x)),
            ],
            onChanged: (v) => set(() => currency = v ?? currency),
          ),
          const SizedBox(width: 4),
          DropdownButton<String>(
            value: period,
            underline: const SizedBox(),
            items: [
              for (final x in ['hour', 'month', 'year']) DropdownMenuItem(value: x, child: Text('/ ${t(x)}')),
            ],
            onChanged: (v) => set(() => period = v ?? period),
          ),
        ],
      ),
      PickerField(
        label: t('Country'),
        value: country,
        leading: countryNamed(country) == null ? null : Text(countryNamed(country)!.flag, style: const TextStyle(fontSize: 20)),
        onTap: () async {
          final v = await pickCountry(context, country);
          if (v == null) return;
          set(() {
            country = v;
            final c = countryNamed(v);
            if (c != null) {
              zone ??= c.timezone;
              if (phone.isEmpty) phone.country = c;
            }
          });
        },
      ),
      PickerField(
        label: t('City'),
        value: city,
        leading: const Icon(Icons.place_outlined, color: XC.ink2, size: 20),
        onTap: () async {
          final v = await pickCity(context, country: country, current: city);
          if (v != null) set(() => city = v);
        },
      ),
      PickerField(
        label: t('Time zone'),
        value: zone == null ? null : timeZoneLabel(zone!),
        hint: t('Not set'),
        onTap: () async {
          final v = await pickTimeZone(context, zone);
          if (v != null) set(() => zone = v);
        },
      ),
      PickerField(
        label: t('Language for emails'),
        value: emailLanguages[emailLang]?.$1 ?? emailLang,
        leading: Text(flagEmoji(emailLanguages[emailLang]?.$2 ?? 'GB'), style: const TextStyle(fontSize: 20)),
        onTap: () async {
          final v = await pickEmailLanguage(context, emailLang);
          if (v != null) set(() => emailLang = v);
        },
      ),
      Row(
        children: [
          Text(t('Profile websites'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const Spacer(),
          if (links.length < 6)
            TextButton.icon(
              onPressed: () => set(() => links.add(_LinkDraft('other', ''))),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(t('Add website')),
            ),
        ],
      ),
      for (final (i, l) in links.indexed) _LinkRow(key: ObjectKey(l), draft: l, onRemove: () => set(() => links.removeAt(i))),
    ],
    onSave: () {
      if (name.text.trim().isEmpty) {
        toast(context, t('Enter your full name.'));
        return null;
      }
      if (!phone.isEmpty && phone.e164 == null) {
        toast(context, t('Check the phone number.'));
        return null;
      }
      return true;
    },
  );
  if (ok != true || !context.mounted) return false;
  String? v(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
  String https(String u) => u.startsWith(RegExp('https?://', caseSensitive: false)) ? u : 'https://$u';
  return _save(
    context,
    (api) => api.updateCandidateProfile({
      'fullName': name.text.trim(),
      'headline': v(headline),
      'phone': phone.e164,
      'location': city,
      'country': country,
      'timezone': zone,
      'preferredLanguage': emailLang,
      'expectedSalary': num.tryParse(pay.text.trim()),
      'salaryCurrency': currency,
      'salaryPeriod': period,
      'links': [
        for (final l in links)
          if (v(l.url) != null) {'kind': detectLinkKind(v(l.url)!, l.kind), 'url': https(v(l.url)!)},
      ],
    }),
  );
}

class _LinkDraft {
  _LinkDraft(this.kind, String url) : url = TextEditingController(text: url);
  String kind;
  final TextEditingController url;
}

/// 🇬🇧 English | Fluent  🗑 — as on the website.
class _LanguageChip extends StatelessWidget {
  const _LanguageChip({required this.language, required this.onDelete});
  final SpokenLanguage language;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) {
    final flag = languageFlag(language.language);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 5, 4, 5),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: XC.line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (flag != null) ...[Text(flag, style: const TextStyle(fontSize: 16)), const SizedBox(width: 6)],
          Text(
            spokenLanguages[language.language] ?? language.language.toUpperCase(),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: XC.ink),
          ),
          Container(width: 1, height: 14, margin: const EdgeInsets.symmetric(horizontal: 8), color: XC.line),
          Text(t(_proficiency[language.proficiency] ?? language.proficiency), style: const TextStyle(fontSize: 13, color: XC.ink2)),
          IconButton(
            onPressed: onDelete,
            tooltip: t('Remove'),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 28),
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Color(0xFFEF4444)),
          ),
        ],
      ),
    );
  }
}

// ---------- Small helpers ----------

/// One website in Edit profile, as on the website: kind (with its logo), address, bin.
class _LinkRow extends StatefulWidget {
  const _LinkRow({super.key, required this.draft, required this.onRemove});
  final _LinkDraft draft;
  final VoidCallback onRemove;
  @override
  State<_LinkRow> createState() => _LinkRowState();
}

class _LinkRowState extends State<_LinkRow> {
  static const _kinds = ['portfolio', 'linkedin', 'github', 'behance', 'telegram', 'other'];

  Future<void> _pickKind() async {
    final k = await pickOption(
      context,
      title: t('Website type'),
      selected: widget.draft.kind,
      options: [for (final k in _kinds) PickOption(k, linkBrand(k, '').label, leading: linkBrand(k, '', size: 22).mark)],
    );
    if (k != null) setState(() => widget.draft.kind = k);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.draft.url,
    builder: (context, value, _) {
      final url = value.text.trim();
      // Typing a known address picks its kind, like the website.
      final kind = url.isEmpty ? widget.draft.kind : detectLinkKind(url, widget.draft.kind);
      widget.draft.kind = kind;
      final brand = linkBrand(kind, url, size: 20);
      return TextField(
        controller: widget.draft.url,
        keyboardType: TextInputType.url,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: brand.label,
          hintText: 'https://',
          prefixIcon: InkWell(
            onTap: _pickKind,
            borderRadius: const BorderRadius.horizontal(left: Radius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.only(left: 12, right: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  brand.mark,
                  const Icon(Icons.arrow_drop_down_rounded, color: XC.ink2),
                ],
              ),
            ),
          ),
          suffixIcon: IconButton(
            tooltip: t('Remove'),
            icon: const Icon(Icons.delete_outline_rounded, color: XC.ink2),
            onPressed: widget.onRemove,
          ),
        ),
      );
    },
  );
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _month(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? iso : '${_months[d.month - 1]} ${d.year}';
}

String _range(String start, String? end, String openEnd) => '${_month(start)} – ${end == null ? openEnd : _month(end)}'.replaceAll(RegExp(r' – $'), '');
String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
String _money(num n) => n.toStringAsFixed(n == n.roundToDouble() ? 0 : 2).replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
String formatMoney(num n) => _money(n);
String formatDate(DateTime d) => _date(d);
String formatMonth(String iso) => _month(iso);

/// One choice in a profile form: soft grey pill, blue border when picked.
class _ChoicePill extends StatelessWidget {
  const _ChoicePill({required this.label, required this.on, required this.onTap, this.leading});
  final String label;
  final bool on;
  final VoidCallback onTap;

  /// A flag emoji or other short text before the label.
  final String? leading;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: on ? XC.primarySoft : const Color(0xFFF3F6FA),
          border: Border.all(color: on ? XC.primary : Colors.transparent, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[Text(leading!, style: const TextStyle(fontSize: 16)), const SizedBox(width: 7)],
            Text(
              label,
              style: TextStyle(fontSize: 13.5, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? XC.primary : XC.ink),
            ),
          ],
        ),
      ),
    ),
  );
}
