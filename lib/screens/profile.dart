import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';

/// Profile tab: account, language, links to the website, sign out.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final me = st.me;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 120), children: [
      Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 16), child: Text(t('Profile'), style: tTitle)),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(colors: [Color(0xFF2F5BEA), Color(0xFF5B8CFF)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: Row(children: [
          Avatar(me: me, size: 60),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(me?.displayName ?? t('Guest'), style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
              Text(me?.email ?? t('Sign in to apply and save jobs.'), style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 13.5)),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      if (me == null) ...[
        PrimaryButton(label: t('Sign in'), icon: Icons.login_rounded, onPressed: st.leaveGuest),
        const SizedBox(height: 16),
      ],
      _Group(children: [
        _Row(icon: Icons.language_rounded, label: t('Language'), value: lang.lang.label, onTap: () => showLanguagePicker(context)),
        if (me != null) ...[
          _Row(icon: Icons.assignment_outlined, label: t('My applications and CV'), onTap: () => openUrl(context, '$apiBase/me')),
        ],
        _Row(icon: Icons.public_rounded, label: t('Open the website'), onTap: () => openUrl(context, apiBase)),
      ]),
      if (me != null) ...[
        const SizedBox(height: 16),
        _Group(children: [
          _Row(
            icon: Icons.logout_rounded,
            label: t('Sign out'),
            danger: true,
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text(t('Sign out?')),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Cancel'))),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('Sign out'), style: const TextStyle(color: XC.red))),
                  ],
                ),
              );
              if (ok == true) await st.signOut();
            },
          ),
        ]),
      ],
      const SizedBox(height: 24),
      const Center(child: Text('OPS Talent · App v1.0.0', style: TextStyle(color: XC.ink3, fontSize: 12.5))),
    ]);
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: XC.line)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) const Divider(height: 1, indent: 60, color: XC.line),
          ],
        ]),
      );
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.onTap, this.value, this.danger = false});
  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onTap;
  final bool danger;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: danger ? XC.redSoft : XC.primarySoft, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 18, color: danger ? XC.red : XC.primary),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: TextStyle(fontSize: 15, color: danger ? XC.red : XC.ink, fontWeight: FontWeight.w500))),
            if (value != null) Text(value!, style: tSub),
            if (!danger) const Icon(Icons.chevron_right_rounded, color: XC.ink3),
          ]),
        ),
      );
}
