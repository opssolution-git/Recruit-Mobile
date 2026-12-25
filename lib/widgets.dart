import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'app_state.dart';
import 'i18n.dart';
import 'skill_logo.dart';
import 'theme.dart';

// ---------------------------------------------------------------- glass

/// iOS-style Liquid Glass: bends what is behind it at the rim, with a glint and frost.
///
/// Uses the parent [LiquidGlassLayer] when there is one (so sibling buttons share
/// one backdrop sample), or makes its own. Without Impeller/Flutter GPU it falls
/// back to a blurred look automatically.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = 20, this.shape = BoxShape.rectangle, this.tint = Colors.white, this.strength = 1});
  final Widget child;
  final double radius;
  final BoxShape shape;

  /// A colour to tint the glass; white means untinted.
  final Color tint;

  /// 1 = clear glass over photos and colour; 2 and up = the denser "regular"
  /// material Apple uses for tab bars.
  final double strength;

  static const _shadow = [BoxShadow(color: Color(0x1F000000), blurRadius: 16, offset: Offset(0, 6))];

  /// Layer settings for clear glass with a little frost, so white text on it stays readable.
  static LiquidGlassSettings clearSettings({double frost = 3}) => LiquidGlassSettings.ios27Clear(frost: frost);

  @override
  Widget build(BuildContext context) {
    final regular = strength >= 2;
    final glassTint = tint == Colors.white ? const Color(0x00FFFFFF) : tint.withValues(alpha: (0.22 * strength).clamp(0.0, 0.6));
    return LiquidGlass.auto(
      shape: shape == BoxShape.circle ? const LiquidOval() : LiquidRoundedSuperellipse(borderRadius: radius),
      settings: regular ? LiquidGlassSettings.ios27RegularLight(tintAmount: 0.5) : clearSettings(frost: 3 * strength),
      appearance: regular ? LiquidGlassAppearance.ios27RegularLight(tint: glassTint) : LiquidGlassAppearance.ios27Clear(tint: glassTint),
      shadows: _shadow,
      child: child,
    );
  }
}

/// Makes a glass control react to touch like iOS: it swells and stretches
/// under the finger and a soft light follows the touch.
class GlassPress extends StatelessWidget {
  const GlassPress({super.key, required this.child, this.scale = 1.08});
  final Widget child;
  final double scale;
  @override
  Widget build(BuildContext context) => LiquidStretch(interactionScale: scale, child: child);
}

/// The touch light inside a glass shape; put it in [Glass.child].
class GlassTouchLight extends StatelessWidget {
  const GlassTouchLight({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => GlassGlow(glowColor: const Color(0x33FFFFFF), child: child);
}

/// Sky-blue tint shared by light glass controls (and the selected tab).
const kSky = Color(0xFF229CEB);

/// Glass button for light screens (job page, search): regular iOS glass,
/// floating over the content, swelling under the finger.
class LightGlassButton extends StatelessWidget {
  const LightGlassButton({super.key, required this.icon, required this.onTap, this.size = 46, this.color = XC.ink, this.tooltip, this.radius});
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final Color color;
  final String? tooltip;

  /// Corner radius; null makes a circle.
  final double? radius;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: GlassPress(
        scale: 1.1,
        child: SizedBox.square(
          dimension: size,
          child: LiquidGlass.auto(
            shape: radius == null ? const LiquidOval() : LiquidRoundedSuperellipse(borderRadius: radius!),
            settings: LiquidGlassSettings.ios27RegularLight(),
            appearance: const LiquidGlassAppearance.ios27RegularLight(tint: Color(0x1A229CEB)),
            shadows: const [BoxShadow(color: Color(0x1F0F172A), blurRadius: 14, offset: Offset(0, 4))],
            child: GlassTouchLight(
              child: Center(
                child: Icon(icon, color: color, size: size * 0.46),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Full-width bottom sheet: rounded top, drag handle, safe-area padding.
/// [edgeToEdge] drops the side padding, for sheets that draw their own panels.
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder, bool edgeToEdge = false}) => showModalBottomSheet<T>(
  context: context,
  backgroundColor: Colors.white,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width),
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
  builder: (c) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.fromLTRB(edgeToEdge ? 0 : 24, 10, edgeToEdge ? 0 : 24, edgeToEdge ? 0 : 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(color: XC.line, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(height: 18),
          builder(c),
        ],
      ),
    ),
  ),
);

/// Round glass button with a label under it (sign-in shortcuts).
class GlassCircleButton extends StatelessWidget {
  const GlassCircleButton({super.key, this.icon, this.glyph, required this.label, required this.onTap, this.size = 72});
  final IconData? icon;

  /// A letter instead of an icon (the Google "G").
  final String? glyph;
  final String label;
  final VoidCallback onTap;
  final double size;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlassPress(
          child: SizedBox(
            width: size,
            height: size,
            child: Glass(
              shape: BoxShape.circle,
              child: GlassTouchLight(
                child: Center(
                  child: glyph != null
                      ? Text(
                          glyph!,
                          style: TextStyle(color: Colors.white, fontSize: size * 0.4, fontWeight: FontWeight.w700),
                        )
                      : Icon(icon, color: Colors.white, size: size * 0.4),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ],
    ),
  );
}

/// Round glass icon button, for the header over the blue hero.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({super.key, required this.icon, required this.onTap, this.badge = 0, this.tooltip});
  final IconData icon;
  final VoidCallback onTap;

  /// Red count on the top-right corner (e.g. unread notifications); hidden at 0, "99+" above 99.
  final int badge;
  final String? tooltip;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip ?? '',
    child: GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: GlassPress(
                scale: 1.12,
                child: Glass(
                  shape: BoxShape.circle,
                  child: GlassTouchLight(
                    child: Center(child: Icon(icon, color: Colors.white, size: 22)),
                  ),
                ),
              ),
            ),
            if (badge > 0)
              Positioned(
                right: -4,
                top: -4,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  height: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: XC.red,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text(
                    badge > 99 ? '99+' : '$badge',
                    style: const TextStyle(color: Colors.white, fontSize: 11, height: 1, fontWeight: FontWeight.w700, letterSpacing: 0),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Glass pill: globe, current language, chevron.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => showLanguagePicker(context),
    child: GlassPress(
      scale: 1.05,
      child: Glass(
        radius: 18,
        tint: const Color(0xFF8FE3F5),
        strength: 1.6,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.language_rounded, color: Colors.white, size: 22),
              const SizedBox(width: 10),
              Text(
                lang.lang.label,
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 22),
            ],
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------- general

/// Profile circle: the user's initials on blue (or a person icon for guests).
class Avatar extends StatelessWidget {
  const Avatar({super.key, this.me, this.size = 44});
  final Me? me;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      // Soft sky blue, like the selected tab.
      gradient: const LinearGradient(colors: [Color(0xFFE3F1FD), Color(0xFFC9E3F9)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: [BoxShadow(color: kSky.withValues(alpha: 0.18), blurRadius: 10, offset: const Offset(0, 3))],
    ),
    alignment: Alignment.center,
    child: me == null
        ? Icon(Icons.person_outline_rounded, color: kSky, size: size * 0.5)
        : Text(
            me!.initials,
            style: TextStyle(color: kSky, fontWeight: FontWeight.w700, fontSize: size * 0.36),
          ),
  );
}

/// Company logo in a rounded box, with the small blue "verified" badge.
class CompanyLogo extends StatelessWidget {
  const CompanyLogo({super.key, required this.company, this.size = 44, this.badge = true, this.plain = false});
  final Company company;
  final double size;
  final bool badge;

  /// Just the logo: no white tile or border behind it.
  final bool plain;
  @override
  Widget build(BuildContext context) {
    final letter = company.name.isEmpty ? '?' : company.name.substring(0, 1).toUpperCase();
    final fallback = Container(
      color: _colorFor(company.name),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * 0.4),
      ),
    );
    return SizedBox(
      width: size + 4,
      height: size + 4,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: plain ? null : Colors.white,
              borderRadius: BorderRadius.circular(size * 0.22),
              border: plain ? null : Border.all(color: XC.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: company.logoUrl == null ? fallback : Image.network(company.logoUrl!, fit: BoxFit.contain, errorBuilder: (_, _, _) => fallback),
          ),
          if (badge && company.verified)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: size * 0.38,
                height: size * 0.38,
                decoration: BoxDecoration(
                  color: XC.primary,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Icon(Icons.code_rounded, size: size * 0.24, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  static Color _colorFor(String s) {
    const colors = [Color(0xFFEC4899), Color(0xFF8B5CF6), Color(0xFF0EA5E9), Color(0xFF10B981), Color(0xFFF59E0B), Color(0xFF6366F1)];
    return colors[s.codeUnits.fold(0, (a, b) => a + b) % colors.length];
  }
}

/// Small rounded tag.
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.fg = XC.ink, this.bg = const Color(0xFFF1F5F9), this.border});
  final String text;
  final Color fg, bg;
  final Color? border;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      border: border == null ? null : Border.all(color: border!),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 12, color: fg, fontWeight: FontWeight.w500),
    ),
  );
}

/// A skill as on the website: soft blue pill with the tech's logo when it has one.
class SkillChip extends StatelessWidget {
  const SkillChip(this.skill, {super.key, this.small = false});
  final String skill;
  final bool small;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(SkillLogo.has(skill) ? 6 : 10, small ? 3 : 5, 10, small ? 3 : 5),
    decoration: BoxDecoration(
      color: const Color(0xFFF5F8FF),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFDCE4F7)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (SkillLogo.has(skill)) ...[SkillLogo(skill, size: small ? 13 : 15), const SizedBox(width: 5)],
        Text(
          skill,
          style: TextStyle(fontSize: small ? 11.5 : 12.5, fontWeight: FontWeight.w600, color: const Color(0xFF1E3A8A)),
        ),
      ],
    ),
  );
}

/// AI interview, job labels (On-site, Urgent hiring...) and who may apply (Expat OK), coloured as on the website.
class JobBadges extends StatelessWidget {
  const JobBadges({super.key, required this.job, this.small = false});
  final Job job;
  final bool small;

  static bool any(Job job) => job.aiInterview || job.labels.isNotEmpty || job.openTo.isNotEmpty;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      if (job.aiInterview) _badge(t('AI interview'), const Color(0xFF6D28D9), const Color(0xFFF5F3FF), const Color(0xFFDDD6FE), Icons.smart_toy_outlined),
      for (final l in job.labels)
        l == 'urgent'
            ? _badge(t('Urgent hiring'), const Color(0xFFB91C1C), const Color(0xFFFEF2F2), const Color(0xFFFECACA))
            : _badge(jobLabel(l), const Color(0xFF1D4ED8), const Color(0xFFEFF6FF), const Color(0xFFBFDBFE)),
      for (final o in job.openTo)
        _badge(o == 'expatriate' ? t('Expat OK') : t('Repatriate'), const Color(0xFFC2410C), const Color(0xFFFFF7ED), const Color(0xFFFED7AA)),
    ],
  );

  Widget _badge(String text, Color fg, Color bg, Color ring, [IconData? icon]) => Container(
    padding: EdgeInsets.symmetric(horizontal: small ? 8 : 11, vertical: small ? 2.5 : 4),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: ring),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: small ? 12 : 14, color: fg), const SizedBox(width: 4)],
        Text(
          text,
          style: TextStyle(fontSize: small ? 11 : 12, fontWeight: FontWeight.w600, color: fg),
        ),
      ],
    ),
  );
}

String jobLabel(String label) => switch (label) {
  'onsite' => t('On-site'),
  'urgent' => t('Urgent hiring'),
  'remote' => t('Remote'),
  'hybrid' => t('Hybrid'),
  'fresh_graduate' => t('Fresh graduates welcome'),
  _ => label,
};

String employmentLabel(String? type) => switch (type) {
  'full_time' => t('Full-time'),
  'part_time' => t('Part-time'),
  'contract' => t('Contract'),
  'internship' => t('Internship'),
  'temporary' => t('Temporary'),
  null || '' => '',
  _ => type.replaceAll('_', ' '),
};

String shortDate(DateTime d) {
  final l = d.toLocal();
  return '${l.day} ${tMonth(l.month)} ${l.year}';
}

/// One job, as on the website's job list.
class JobCard extends StatelessWidget {
  const JobCard({super.key, required this.job, required this.saved, required this.onTap, required this.onSave});
  final Job job;
  final bool saved;
  final VoidCallback onTap, onSave;

  @override
  Widget build(BuildContext context) {
    final extra = [if (job.category != null) job.category!];
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: XC.line),
            gradient: const LinearGradient(colors: [Colors.white, Colors.white, Color(0xFFF0F5FF)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            boxShadow: [BoxShadow(color: const Color(0xFF1E3A8A).withValues(alpha: 0.05), blurRadius: 14, offset: const Offset(0, 4))],
          ),
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CompanyLogo(company: job.company),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (job.urgent)
                          _pill(t('URGENT HIRING'), XC.red, XC.redSoft, null)
                        else if (job.closesAt != null)
                          _pill(t('Apply by {d}', {'d': shortDate(job.closesAt!)}), XC.primary, XC.primarySoft, Icons.event_available_rounded),
                        const SizedBox(height: 3),
                        Text(
                          job.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.25),
                        ),
                      ],
                    ),
                  ),
                  SaveButton(saved: saved, onTap: onSave),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 4, child: _fact(t('Salary'), job.salary?.label ?? t('Negotiable'), muted: job.salary == null)),
                  const SizedBox(width: 12),
                  Expanded(flex: 6, child: _fact(t('Location'), job.location ?? '—')),
                ],
              ),
              if (job.skills.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [for (final s in job.skills.take(4)) SkillChip(s, small: true)]),
              ],
              if (JobBadges.any(job)) ...[const SizedBox(height: 8), JobBadges(job: job, small: true)],
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1, color: XC.line),
              ),
              Row(
                children: [
                  const Icon(Icons.work_outline_rounded, size: 16, color: XC.ink2),
                  const SizedBox(width: 5),
                  Text(employmentLabel(job.employmentType), style: const TextStyle(fontSize: 13, color: XC.ink2)),
                  const SizedBox(width: 10),
                  if (job.jobFunction != null) Flexible(child: _orange(job.jobFunction!)),
                  if (extra.isNotEmpty) ...[const SizedBox(width: 6), Tag('+${extra.length}', fg: XC.ink2)],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _pill(String text, Color fg, Color bg, IconData? icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: fg.withValues(alpha: 0.35)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
        Text(
          text,
          style: TextStyle(fontSize: 11.5, color: fg, fontWeight: FontWeight.w700, letterSpacing: icon == null ? 0.4 : 0),
        ),
      ],
    ),
  );

  static Widget _fact(String label, String value, {bool muted = false}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontSize: 12.5, color: XC.ink3)),
      const SizedBox(height: 1),
      Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: muted ? XC.ink2 : XC.ink),
      ),
    ],
  );

  static Widget _orange(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(color: XC.orangeSoft, borderRadius: BorderRadius.circular(20)),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 12.5, color: XC.orange, fontWeight: FontWeight.w500),
    ),
  );
}

/// Heart in a circle.
class SaveButton extends StatelessWidget {
  const SaveButton({super.key, required this.saved, required this.onTap});
  final bool saved;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: onTap,
    radius: 24,
    child: Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: XC.line),
      ),
      child: Icon(saved ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 19, color: saved ? XC.red : XC.ink2),
    ),
  );
}

/// Grey placeholder card while jobs load.
class JobCardSkeleton extends StatelessWidget {
  const JobCardSkeleton({super.key});
  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(color: const Color(0xFFEDF1F7), borderRadius: BorderRadius.circular(6)),
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: XC.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              bar(44, 44),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [bar(110, 12), const SizedBox(height: 8), bar(170, 16)]),
            ],
          ),
          const SizedBox(height: 16),
          bar(220, 12),
          const SizedBox(height: 10),
          bar(140, 12),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.body, this.action});
  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: const BoxDecoration(color: XC.primarySoft, shape: BoxShape.circle),
          child: Icon(icon, size: 34, color: XC.primary),
        ),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: tH2),
        if (body != null) ...[const SizedBox(height: 6), Text(body!, textAlign: TextAlign.center, style: tSub)],
        if (action != null) ...[const SizedBox(height: 18), action!],
      ],
    ),
  );
}

/// Blue filled button.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.busy = false, this.icon, this.color = XC.primary, this.foreground = Colors.white});
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;
  final Color color, foreground;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 54,
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: foreground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      ),
      onPressed: busy ? null : onPressed,
      child: busy
          ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: foreground))
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 22), const SizedBox(width: 10)],
                Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
              ],
            ),
    ),
  );
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 100),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
}

/// Runs [f]; shows its error as a toast.
Future<void> guard(BuildContext context, Future<void> Function() f) async {
  try {
    await f();
  } catch (e) {
    if (context.mounted) toast(context, e is ApiException ? e.message : t('Something went wrong. Please try again.'));
  }
}

Future<void> openUrl(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) toast(context, t('Couldn’t open the link.'));
}

/// A pill button in light Liquid Glass with sky-blue text (Sign in and similar).
class GlassPillButton extends StatelessWidget {
  const GlassPillButton({super.key, required this.label, required this.onTap, this.icon, this.expand = false, this.height = 50});
  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  /// Fill the available width.
  final bool expand;
  final double height;

  @override
  Widget build(BuildContext context) {
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, color: kSky, size: 20), const SizedBox(width: 8)],
        Text(
          label,
          style: const TextStyle(color: kSky, fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ],
    );
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: GlassPress(
          scale: 1.05,
          child: SizedBox(
            height: height,
            width: expand ? double.infinity : null,
            child: LiquidGlass.auto(
              shape: LiquidRoundedSuperellipse(borderRadius: height / 2),
              settings: LiquidGlassSettings.ios27RegularLight(),
              appearance: const LiquidGlassAppearance.ios27RegularLight(tint: Color(0x24229CEB)),
              shadows: const [BoxShadow(color: Color(0x1F0F172A), blurRadius: 14, offset: Offset(0, 4))],
              child: GlassTouchLight(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Center(widthFactor: 1, child: content),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The signed-in person's photo (their own, else their Google photo), or initials.
class MyAvatar extends StatelessWidget {
  const MyAvatar({super.key, this.size = 44, this.border = 2, this.borderColor = Colors.white});
  final double size, border;
  final Color borderColor;
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final ImageProvider? image = st.me == null
        ? null
        : st.photo != null
        ? MemoryImage(st.photo!)
        : st.googlePhotoUrl != null
        ? NetworkImage(st.googlePhotoUrl!)
        : null;
    if (image == null) return Avatar(me: st.me, size: size);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: border > 0 ? Border.all(color: borderColor, width: border) : null,
        image: DecorationImage(image: image, fit: BoxFit.cover),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 8, offset: const Offset(0, 3))],
      ),
    );
  }
}

/// [MyAvatar] with a ring showing how much of the profile is filled in, and the percent
/// in a small badge under it. Just the photo for guests and until the share is known.
class ProfileProgressAvatar extends StatelessWidget {
  const ProfileProgressAvatar({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) {
    final done = context.select<AppState, double?>((s) => s.me == null ? null : s.profileDone);
    if (done == null) return MyAvatar(size: size);
    final full = done >= 1;
    return Semantics(
      label: t('Profile {n}% complete', {'n': (done * 100).round()}),
      child: SizedBox(
        width: size + 8,
        height: size + 8,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.all(4),
              child: MyAvatar(size: size, border: 0),
            ),
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: done),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => CircularProgressIndicator(
                  value: v,
                  strokeWidth: 3,
                  strokeCap: StrokeCap.round,
                  color: full ? const Color(0xFF4ADE80) : Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.25),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: -7,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: full ? XC.green : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 4, offset: Offset(0, 1))],
                  ),
                  child: Text(
                    '${(done * 100).round()}%',
                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, height: 1.2, color: full ? Colors.white : XC.primary),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet that opens at its content's height and grows to full height:
/// tap the handle or drag it up; tap again or drag down to shrink (down again closes it).
/// [body] scrolls; [footer] (the main button) stays at the bottom.
Future<T?> showExpandableSheet<T>(BuildContext context, {required WidgetBuilder body, required WidgetBuilder footer}) => showModalBottomSheet<T>(
  context: context,
  backgroundColor: Colors.white,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width),
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
  builder: (c) => _ExpandableSheet(body: body, footer: footer),
);

class _ExpandableSheet extends StatefulWidget {
  const _ExpandableSheet({required this.body, required this.footer});
  final WidgetBuilder body, footer;
  @override
  State<_ExpandableSheet> createState() => _ExpandableSheetState();
}

class _ExpandableSheetState extends State<_ExpandableSheet> {
  bool full = false;

  void _drag(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (v < -200 && !full) setState(() => full = true);
    if (v > 200) full ? setState(() => full = false) : Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final handle = Semantics(
      button: true,
      label: full ? t('Collapse') : t('Expand'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => full = !full),
        onVerticalDragEnd: _drag,
        child: SizedBox(
          height: 30,
          child: Center(
            child: Container(width: 40, height: 5, decoration: BoxDecoration(color: XC.line, borderRadius: BorderRadius.circular(3))),
          ),
        ),
      ),
    );
    final content = Column(
      mainAxisSize: full ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        handle,
        Flexible(
          fit: full ? FlexFit.tight : FlexFit.loose,
          child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 0, 24, 8), child: widget.body(context)),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(24, 4, 24, 12), child: widget.footer(context)),
      ],
    );
    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
        child: SafeArea(
          top: false,
          child: full ? SizedBox(height: mq.size.height - mq.padding.top - mq.viewInsets.bottom - mq.padding.bottom, child: content) : content,
        ),
      ),
    );
  }
}
