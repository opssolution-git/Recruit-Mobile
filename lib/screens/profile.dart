import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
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
        _Card(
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
        if (me == null) ...[const SizedBox(height: 16), PrimaryButton(label: t('Sign in'), icon: Icons.login_rounded, onPressed: st.leaveGuest)],
        const SizedBox(height: 16),
        _Card(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              if (me != null) ...[
                _Item(
                  Icons.assignment_outlined,
                  t('My applications and CV'),
                  t('Track applications, update your CV'),
                  onTap: () => openUrl(context, '$apiBase/me'),
                ),
                _Item(Icons.favorite_border_rounded, t('Saved jobs'), t('Jobs you tapped the heart on.'), onTap: () => goTab?.call(2)),
              ],
              _Item(
                Icons.notifications_none_rounded,
                t('Notifications'),
                t('Application updates and interviews'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
              ),
              _Item(Icons.language_rounded, t('Language'), lang.lang.label, onTap: () => showLanguagePicker(context)),
              _Item(Icons.public_rounded, t('Open the website'), 'recruitment.opssolution.tech', onTap: () => openUrl(context, apiBase)),
              _Item(Icons.info_outline_rounded, t('About OPS Talent'), t('Version {v}', {'v': _appVersion}), onTap: () => _about(context), last: true),
            ],
          ),
        ),
        if (me != null) ...[const SizedBox(height: 16), _SignOutButton(onTap: () => _signOut(context, st))],
        const SizedBox(height: 10),
        const _PoweredBy(),
      ],
    );
  }
}

Future<void> _signOut(BuildContext context, AppState st) async {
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

void _about(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: XC.card,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (_) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('OPS Talent', style: tTitle),
          const SizedBox(height: 4),
          Text(t('Version {v}', {'v': _appVersion}), style: tSub),
          const SizedBox(height: 12),
          Text(t('Good jobs from verified employers'), style: const TextStyle(fontSize: 15, height: 1.5, color: XC.ink)),
        ],
      ),
    ),
  ),
);

/// Round photo with a camera badge: own photo, else the Google photo, else initials.
class _Photo extends StatelessWidget {
  const _Photo({required this.st});
  final AppState st;
  @override
  Widget build(BuildContext context) {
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
          circle,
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
  final source = await showModalBottomSheet<Object>(
    context: context,
    backgroundColor: XC.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t('Profile photo'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(t('Choose from photos')),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
            ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text(t('Take a photo')), onTap: () => Navigator.pop(c, ImageSource.camera)),
            if (st.photo != null)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: XC.red),
                title: Text(t('Remove photo'), style: const TextStyle(color: XC.red)),
                onTap: () => Navigator.pop(c, 'remove'),
              ),
          ],
        ),
      ),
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

class _Card extends StatelessWidget {
  const _Card({required this.child, required this.padding});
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
class _Item extends StatelessWidget {
  const _Item(this.icon, this.title, this.sub, {this.onTap, this.last = false});
  final IconData icon;
  final String title, sub;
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
                const SizedBox(height: 1),
                Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: tSub),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: XC.ink3),
        ],
      ),
    ),
  );
}

class _SignOutButton extends StatelessWidget {
  const _SignOutButton({required this.onTap});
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

class _PoweredBy extends StatelessWidget {
  const _PoweredBy();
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
