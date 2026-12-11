import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../candidate.dart';
import '../i18n.dart';
import '../profile_inputs.dart';
import '../theme.dart';
import '../widgets.dart';
import 'my_profile.dart';

/// Step-by-step profile setup for a new job seeker, like the website's guide:
/// basics → about → skills → experience → education → languages → CV.
class SetupGuide extends StatefulWidget {
  const SetupGuide({super.key, this.startStep = 0});
  final int startStep;
  @override
  State<SetupGuide> createState() => _SetupGuideState();
}

class _SetupGuideState extends State<SetupGuide> {
  late int step = widget.startStep;
  CandidateProfile? profile;
  bool busy = false;

  // Step 1 fields.
  final _name = TextEditingController(), _headline = TextEditingController();
  var _phone = PhoneValue(country: countries.first);
  String? _country = 'Cambodia', _city;
  bool _agree = false;

  static const _titles = ['About you', 'Write about you', 'Your skills', 'Experience', 'Education', 'Languages', 'Your CV'];
  static const _subs = [
    'Your name and the work you do. Employers see this first.',
    'A few lines about your work and what you are looking for.',
    'Add the skills employers search for, like Excel, sales or React.',
    'Jobs you have had. Start with the latest.',
    'Schools and universities.',
    'Languages you speak and how well.',
    'Upload your CV to apply with one tap.',
  ];

  @override
  void initState() {
    super.initState();
    final me = context.read<AppState>().me;
    _name.text = me?.name ?? '';
    _phone = PhoneValue.parse(me?.phone);
    _reload();
  }

  Future<void> _reload() async {
    try {
      final p = await context.read<AppState>().api.candidateProfile();
      if (!mounted) return;
      setState(() {
        profile = p;
        if (p != null && step == 0) {
          _name.text = p.fullName;
          _headline.text = p.headline ?? '';
          _phone = PhoneValue.parse(p.phone, fallback: countryNamed(p.country));
          _country = p.country ?? _country;
          _city = p.location;
          _agree = true;
        }
      });
    } catch (_) {}
  }

  void _go(int next) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (next >= _titles.length) {
      Navigator.of(context).pop();
      toast(context, t('Your profile is ready.'));
      return;
    }
    setState(() => step = next);
  }

  Future<void> _saveBasics() async {
    if (_name.text.trim().isEmpty) {
      toast(context, t('Enter your full name.'));
      return;
    }
    if (!_phone.isEmpty && _phone.e164 == null) {
      toast(context, t('Check the phone number.'));
      return;
    }
    if (profile == null && !_agree) {
      toast(context, t('Please agree to the Privacy Policy.'));
      return;
    }
    setState(() => busy = true);
    final api = context.read<AppState>().api;
    String? v(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    try {
      if (profile == null) {
        final policies = await api.policies();
        final privacy = policies.where((p) => p.type == 'privacy_policy').firstOrNull;
        await api.createCandidateProfile(
          fullName: _name.text.trim(),
          consentVersion: privacy?.version ?? 'privacy-policy',
          headline: v(_headline),
          phone: _phone.e164,
          location: _city,
          preferredLanguage: lang.lang.name,
        );
        // Country and time zone are set once the profile exists.
        final c = countryNamed(_country);
        if (_country != null) await api.updateCandidateProfile({'country': _country, 'timezone': ?c?.timezone});
      } else {
        await api.updateCandidateProfile({
          'fullName': _name.text.trim(),
          'headline': v(_headline),
          'phone': _phone.e164,
          'location': _city,
          'country': _country,
        });
      }
      await _reload();
      if (mounted) _go(1);
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final p = profile;
    return Scaffold(
      backgroundColor: XC.bg,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(20, top + 76, 20, 140),
            children: [
              // Progress dots: one per step.
              Row(
                children: [
                  for (var i = 0; i < _titles.length; i++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(color: i <= step ? kSky : XC.line, borderRadius: BorderRadius.circular(3)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text(t('Step {n} of {total}', {'n': step + 1, 'total': _titles.length}), style: tSmall),
              const SizedBox(height: 2),
              Text(t(_titles[step]), style: tTitle),
              const SizedBox(height: 4),
              Text(t(_subs[step]), style: tSub),
              const SizedBox(height: 18),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (c, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(a),
                    child: c,
                  ),
                ),
                child: KeyedSubtree(key: ValueKey('$step-${p == null}'), child: _body(p)),
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: top + 70,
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
            child: LiquidGlassLayer(
              settings: LiquidGlassSettings.ios27RegularLight(),
              child: LightGlassButton(
                icon: step == 0 ? Icons.close_rounded : Icons.arrow_back_ios_new_rounded,
                tooltip: t('Back'),
                onTap: () => step == 0 ? Navigator.of(context).maybePop() : _go(step - 1),
              ),
            ),
          ),
          // Bottom buttons.
          Positioned(
            left: 20,
            right: 20,
            bottom: MediaQuery.paddingOf(context).bottom + 16,
            child: Row(
              children: [
                if (step > 0) ...[TextButton(onPressed: () => _go(step + 1), child: Text(t('Skip'))), const SizedBox(width: 8)],
                Expanded(
                  child: PrimaryButton(
                    label: step == _titles.length - 1 ? t('Finish') : t('Next'),
                    busy: busy,
                    onPressed: step == 0 ? _saveBasics : () => _go(step + 1),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(CandidateProfile? p) {
    void changed() => _reload();
    if (step == 0 || p == null) {
      return PCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: MyAvatar(size: 76)),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: t('Full name')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _headline,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: t('Headline, e.g. Full Stack Developer')),
            ),
            const SizedBox(height: 12),
            PhoneField(key: ObjectKey(_phone), value: _phone),
            const SizedBox(height: 12),
            PickerField(
              label: t('Country'),
              value: _country,
              leading: countryNamed(_country) == null ? null : Text(countryNamed(_country)!.flag, style: const TextStyle(fontSize: 20)),
              onTap: () async {
                final v = await pickCountry(context, _country);
                if (v == null) return;
                setState(() {
                  if (v != _country) _city = null;
                  _country = v;
                  final c = countryNamed(v);
                  if (c != null && _phone.isEmpty) _phone.country = c;
                });
              },
            ),
            const SizedBox(height: 12),
            PickerField(
              label: t('City'),
              value: _city,
              hint: t('Choose your city'),
              leading: const Icon(Icons.place_outlined, color: XC.ink2, size: 20),
              onTap: () async {
                final v = await pickCity(context, country: _country, current: _city);
                if (v != null) setState(() => _city = v);
              },
            ),
            if (p == null) ...[
              const SizedBox(height: 8),
              Material(
                type: MaterialType.transparency,
                child: CheckboxListTile(
                  value: _agree,
                  onChanged: (v) => setState(() => _agree = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: kSky,
                  title: Text(t('I agree that employers I apply to can see my profile and CV, as the Privacy Policy explains.'), style: tSub),
                ),
              ),
            ],
          ],
        ),
      );
    }
    final section = switch (step) {
      1 => AboutSection(profile: p, onChanged: changed),
      2 => SkillsSection(profile: p, onChanged: changed),
      3 => ExperienceSection(profile: p, onChanged: changed),
      4 => EducationSection(profile: p, onChanged: changed),
      5 => LanguagesSection(profile: p, onChanged: changed),
      _ => CvSection(profile: p, onChanged: changed),
    };
    return PCard(child: section);
  }
}
