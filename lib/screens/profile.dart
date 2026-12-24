import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../candidate.dart';
import '../i18n.dart';
import '../kyc.dart';
import '../notifications.dart';
import '../theme.dart';
import '../widgets.dart';
import 'applications.dart';
import 'my_profile.dart';
import 'scan.dart';
import 'security.dart';
import 'notifications.dart';

const _appVersion = '1.0.0';

/// Profile tab: account card with photo, menu, sign out, footer.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.goTab});

  /// Switch to another tab (Saved jobs).
  final void Function(int)? goTab;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final me = st.me;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 130),
      children: [
        Text(t('Your account'), style: tTitle),
        const SizedBox(height: 16),
        MenuCard(
          padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      me?.displayName ?? t('Guest'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: XC.ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      me == null
                          ? t('Sign in to apply and save jobs.')
                          : st.signInMethod == 'google'
                          ? t('Signed in with Google')
                          : t('Signed in with email'),
                      style: tSub,
                    ),
                    if (me != null && me.email.isNotEmpty) Text(me.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: tSmall),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              _Photo(st: st),
            ],
          ),
        ),
        if (me == null) ...[const SizedBox(height: 16), GlassPillButton(label: t('Sign in'), icon: Icons.login_rounded, expand: true, onTap: st.leaveGuest)],
        if (me != null) KycCard(key: ValueKey(me.email), api: st.api),
        const SizedBox(height: 16),
        MenuCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              if (me != null) ...[
                MenuRow(
                  Icons.badge_outlined,
                  t('My profile'),
                  null,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyProfileScreen())),
                ),
                MenuRow(
                  Icons.assignment_outlined,
                  t('My applications'),
                  null,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ApplicationsScreen())),
                ),
                MenuRow(Icons.favorite_border_rounded, t('Saved jobs'), null, onTap: () => goTab?.call(2)),
                MenuRow(
                  Icons.qr_code_scanner_rounded,
                  t('Scan QR code'),
                  t('Sign in on the website'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ScanScreen())),
                ),
                MenuRow(
                  Icons.shield_outlined,
                  t('Account and security'),
                  null,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SecurityScreen())),
                ),
              ],
              ValueListenableBuilder<int>(
                valueListenable: unreadNotifications,
                builder: (_, unread, _) => MenuRow(
                  Icons.notifications_none_rounded,
                  t('Notifications'),
                  unread > 0 ? t('{n} unread', {'n': unread}) : null,
                  onTap: () {
                    final api = context.read<AppState>().api;
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())).then((_) => api.refreshUnread());
                  },
                ),
              ),
              MenuRow(Icons.language_rounded, t('Language'), lang.lang.label, onTap: () => showLanguagePicker(context)),
              MenuRow(Icons.public_rounded, t('Open the website'), null, onTap: () => openUrl(context, apiBase)),
              MenuRow(Icons.info_outline_rounded, t('About OPS Talent'), t('Version {v}', {'v': _appVersion}), onTap: () => showAbout(context), last: true),
            ],
          ),
        ),
        if (me != null) ...[const SizedBox(height: 16), SignOutButton(onTap: () => confirmSignOut(context, st))],
        const SizedBox(height: 10),
        const PoweredBy(),
      ],
    );
  }
}

Future<void> confirmSignOut(BuildContext context, AppState st) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(t('Sign out?')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Cancel'))),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(t('Sign out'), style: const TextStyle(color: XC.red)),
        ),
      ],
    ),
  );
  if (ok == true) await st.signOut();
}

void showAbout(BuildContext context) => showAppSheet<void>(
  context,
  builder: (c) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 84,
        height: 84,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: XC.line),
          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, 6))],
        ),
        child: Image.asset('assets/images/ops-logo.png', fit: BoxFit.contain),
      ),
      const SizedBox(height: 14),
      const Text(
        'OPS Talent',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: XC.ink),
      ),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(color: XC.primarySoft, borderRadius: BorderRadius.circular(20)),
        child: Text(
          t('Version {v}', {'v': _appVersion}),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: XC.primary),
        ),
      ),
      const SizedBox(height: 14),
      Text(
        t('Good jobs from verified employers in Cambodia. Browse jobs and companies, save the ones you like, and apply on the website.'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 15, height: 1.5, color: XC.ink2),
      ),
      const SizedBox(height: 18),
      Material(
        color: XC.bg,
        borderRadius: BorderRadius.circular(20),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          leading: const Icon(Icons.public_rounded, color: XC.primary),
          title: Text(t('Open the website'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: const Text('recruitment.opssolution.tech'),
          trailing: const Icon(Icons.open_in_new_rounded, size: 18, color: XC.ink3),
          onTap: () => openUrl(c, apiBase),
        ),
      ),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: PrimaryButton(label: t('Close'), onPressed: () => Navigator.pop(c)),
      ),
      const SizedBox(height: 4),
      const PoweredBy(),
    ],
  ),
);

/// Round photo with a camera badge: own photo, else the Google photo, else initials.
class _Photo extends StatefulWidget {
  const _Photo({required this.st});
  final AppState st;
  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  /// Share of the profile filled in, 0–1; null until known (or for guests).
  double? done;

  bool _wasCurrent = true;

  /// Load once, and again on coming back from another page (such as My profile).
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (current && (done == null || !_wasCurrent)) _load();
    _wasCurrent = current;
  }

  Future<void> _load() async {
    if (widget.st.me == null) return;
    try {
      final p = await widget.st.api.candidateProfile();
      if (mounted) setState(() => done = p == null ? 0 : (7 - p.missing) / 7);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.st;
    final me = st.me;
    final ImageProvider? image = st.photo != null
        ? MemoryImage(st.photo!)
        : st.googlePhotoUrl != null
        ? NetworkImage(st.googlePhotoUrl!)
        : null;
    final circle = AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: image == null
          ? Avatar(key: const ValueKey('initials'), me: me, size: 68)
          : Container(
              key: ValueKey(image),
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: XC.bg,
                image: DecorationImage(image: image, fit: BoxFit.cover),
              ),
            ),
    );
    if (me == null) return circle;
    return GestureDetector(
      onTap: () => _changePhoto(context, st),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // How much of the profile is filled in, as a ring round the photo.
          Padding(padding: const EdgeInsets.all(5), child: circle),
          if (done != null) ...[
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: done!),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => CircularProgressIndicator(
                  value: v,
                  strokeWidth: 3.5,
                  strokeCap: StrokeCap.round,
                  color: v >= 1 ? XC.green : kSky,
                  backgroundColor: XC.primarySoft,
                ),
              ),
            ),
            Positioned(
              left: -8,
              top: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: done! >= 1 ? XC.green : kSky,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: XC.card, width: 2),
                ),
                child: Text(
                  '${(done! * 100).round()}%',
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.white, height: 1.2),
                ),
              ),
            ),
          ],
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: XC.primary,
                shape: BoxShape.circle,
                border: Border.all(color: XC.card, width: 2.5),
              ),
              child: const Icon(Icons.photo_camera_rounded, size: 14, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pick a new profile photo (photos or camera), or remove it.
Future<void> _changePhoto(BuildContext context, AppState st) async {
  final source = await showAppSheet<Object>(
    context,
    builder: (c) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(t('Profile photo'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        _SheetOption(icon: Icons.photo_library_outlined, label: t('Choose from photos'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
        _SheetOption(icon: Icons.photo_camera_outlined, label: t('Take a photo'), onTap: () => Navigator.pop(c, ImageSource.camera)),
        if (st.photo != null) _SheetOption(icon: Icons.delete_outline_rounded, label: t('Remove photo'), danger: true, onTap: () => Navigator.pop(c, 'remove')),
      ],
    ),
  );
  if (source == null || !context.mounted) return;
  if (source == 'remove') {
    await guard(context, () => st.setPhoto(null));
    return;
  }
  try {
    // A small JPEG: the server takes photos up to 1 MB.
    final f = await ImagePicker().pickImage(source: source as ImageSource, maxWidth: 720, maxHeight: 720, imageQuality: 82);
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (!context.mounted) return;
    if (bytes.length > 1000 * 1000) {
      toast(context, t('That photo is too large. Try another one.'));
      return;
    }
    await guard(context, () async {
      await st.setPhoto(bytes);
      if (context.mounted) toast(context, t('Photo updated'));
    });
  } catch (_) {
    if (context.mounted) toast(context, t('Couldn’t open your photos.'));
  }
}

class MenuCard extends StatelessWidget {
  const MenuCard({super.key, required this.child, required this.padding});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: XC.card,
      borderRadius: BorderRadius.circular(28),
      boxShadow: [BoxShadow(color: const Color(0xFF1E3A8A).withValues(alpha: 0.05), blurRadius: 16, offset: const Offset(0, 4))],
    ),
    child: child,
  );
}

/// Menu row: round icon, title and subtitle, chevron.
class MenuRow extends StatelessWidget {
  const MenuRow(this.icon, this.title, this.sub, {super.key, this.onTap, this.last = false});
  final IconData icon;
  final String title;
  final String? sub;
  final VoidCallback? onTap;
  final bool last;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: BorderSide(color: XC.bg, width: 1.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(color: XC.primarySoft, shape: BoxShape.circle),
            child: Icon(icon, size: 21, color: XC.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: XC.ink),
                ),
                if (sub != null) ...[const SizedBox(height: 1), Text(sub!, maxLines: 2, overflow: TextOverflow.ellipsis, style: tSub)],
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: XC.ink3),
        ],
      ),
    ),
  );
}

class SignOutButton extends StatelessWidget {
  const SignOutButton({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: XC.card,
    borderRadius: BorderRadius.circular(30),
    child: InkWell(
      borderRadius: BorderRadius.circular(30),
      onTap: onTap,
      child: SizedBox(
        height: 60,
        child: Center(
          child: Text(
            t('Sign out'),
            style: const TextStyle(color: XC.red, fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    ),
  );
}

class PoweredBy extends StatelessWidget {
  const PoweredBy({super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => openUrl(context, apiBase),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text.rich(
          TextSpan(
            style: const TextStyle(fontSize: 12.5, color: XC.ink3),
            children: [
              TextSpan(text: t('Powered by ')),
              const TextSpan(
                text: 'OPS Solutions',
                style: TextStyle(fontWeight: FontWeight.w700, color: XC.ink2),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SheetOption extends StatelessWidget {
  const _SheetOption({required this.icon, required this.label, required this.onTap, this.danger = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Material(
      color: XC.bg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Icon(icon, color: danger ? XC.red : XC.primary),
              const SizedBox(width: 14),
              Text(
                label,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: danger ? XC.red : XC.ink),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
