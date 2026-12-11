import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'my_profile.dart' show confirm;

/// Account and security: two-step login, other devices, my data, terms and privacy.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});
  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  /// Two-step login on or off; null while loading or when it could not be read.
  bool? mfa;
  bool busy = false;

  Api get api => context.read<AppState>().api;

  @override
  void initState() {
    super.initState();
    _loadMfa();
  }

  Future<void> _loadMfa() async {
    try {
      final on = await api.mfaEnabled();
      if (mounted) setState(() => mfa = on);
    } catch (_) {}
  }

  Future<void> _run(Future<void> Function() f) async {
    if (busy) return;
    setState(() => busy = true);
    await guard(context, f);
    if (mounted) setState(() => busy = false);
  }

  void _toggleMfa() {
    if (mfa == true) {
      _turnOffMfa();
    } else {
      _run(() async {
        final setup = await api.mfaSetup();
        if (!mounted) return;
        final on = await showAppSheet<bool>(context, builder: (_) => _MfaSetupSheet(setup: setup, email: context.read<AppState>().me?.email ?? ''));
        if (on == true && mounted) {
          setState(() => mfa = true);
          toast(context, t('Two-step login is on.'));
        }
      });
    }
  }

  Future<void> _turnOffMfa() async {
    final code = await showAppSheet<String>(context, builder: (_) => const _CodeSheet());
    if (code == null || !mounted) return;
    _run(() async {
      await api.mfaDisable(code);
      if (!mounted) return;
      setState(() => mfa = false);
      toast(context, t('Two-step login is off.'));
    });
  }

  Future<void> _signOutOthers() async {
    if (await confirm(context, t('Sign out on every other phone and computer?'), t('Sign out others')) != true || !mounted) return;
    _run(() async {
      final n = await api.signOutOtherDevices();
      if (mounted) toast(context, n == 0 ? t('No other devices were signed in.') : t('Signed out on {n} other devices.', {'n': n}));
    });
  }

  /// Download everything the server keeps about the candidate, as a JSON file to save or send.
  void _export() => _run(() async {
    final Uint8List bytes;
    try {
      bytes = await api.getBytes('/candidate/export');
    } on ApiException catch (e) {
      if (e.status == 404) throw ApiException(t('You have no candidate profile yet, so there is no data to export.'));
      rethrow;
    }
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    const name = 'my-ops-talent-data.json';
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, name: name, mimeType: 'application/json')],
        fileNameOverrides: const [name],
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  });

  void _policies() => _run(() async {
    final list = await api.policies();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _PoliciesScreen(policies: list)));
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: XC.bg,
    appBar: AppBar(backgroundColor: XC.bg, surfaceTintColor: Colors.transparent, title: Text(t('Account and security'), style: tH2)),
    body: Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            _Section(t('Sign-in')),
            _Tile(
              icon: Icons.verified_user_outlined,
              title: t('Two-step login'),
              sub: t('Ask for a code from an authenticator app when signing in.'),
              trailing: mfa == null
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : Switch(value: mfa!, onChanged: busy ? null : (_) => _toggleMfa()),
              onTap: mfa == null || busy ? null : _toggleMfa,
            ),
            _Tile(
              icon: Icons.devices_other_rounded,
              title: t('Sign out other devices'),
              sub: t('Keep this phone signed in and end every other session.'),
              onTap: busy ? null : _signOutOthers,
            ),
            const SizedBox(height: 18),
            _Section(t('Your data')),
            // The export is the job seeker profile; employer accounts have none.
            if (!context.read<AppState>().isEmployer)
              _Tile(
                icon: Icons.download_rounded,
                title: t('Export my data'),
                sub: t('A file with your profile, CVs list, applications and saved jobs.'),
                onTap: busy ? null : _export,
              ),
            _Tile(icon: Icons.policy_outlined, title: t('Terms and privacy policy'), onTap: busy ? null : _policies),
          ],
        ),
        if (busy) const Positioned(left: 0, right: 0, top: 0, child: LinearProgressIndicator(minHeight: 2)),
      ],
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
    child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: XC.ink2)),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, this.sub, this.trailing, this.onTap});
  final IconData icon;
  final String title;
  final String? sub;
  final Widget? trailing;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: XC.card,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(color: XC.primarySoft, shape: BoxShape.circle),
                child: Icon(icon, size: 20, color: XC.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    if (sub != null) Text(sub!, style: tSmall),
                  ],
                ),
              ),
              trailing ?? const Icon(Icons.chevron_right_rounded, color: XC.ink3),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Turn on two-step login: add the key to an authenticator app, then confirm with its code.
class _MfaSetupSheet extends StatefulWidget {
  const _MfaSetupSheet({required this.setup, required this.email});
  final ({String key, String qrImage}) setup;
  final String email;
  @override
  State<_MfaSetupSheet> createState() => _MfaSetupSheetState();
}

class _MfaSetupSheetState extends State<_MfaSetupSheet> {
  final _code = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  /// The same link the QR code holds; authenticator apps on this phone open it.
  Uri get _otpauth => Uri.parse(
    'otpauth://totp/${Uri.encodeComponent('OPS Talent:${widget.email}')}?secret=${widget.setup.key}&issuer=${Uri.encodeComponent('OPS Talent')}',
  );

  Future<void> _openApp() async {
    final ok = await launchUrl(_otpauth, mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && mounted) toast(context, t('No authenticator app found. Install one, or copy the key into it.'));
  }

  Future<void> _confirm() async {
    if (_code.text.trim().length != 6) {
      toast(context, t('Enter the 6-digit code from your authenticator app.'));
      return;
    }
    setState(() => busy = true);
    var ok = false;
    await guard(context, () async {
      await context.read<AppState>().api.mfaConfirm(_code.text);
      ok = true;
    });
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.setup.qrImage;
    final comma = data.indexOf(',');
    Uint8List? qr;
    try {
      if (comma > 0) qr = base64Decode(data.substring(comma + 1));
    } catch (_) {}
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Text(t('Turn on two-step login'), textAlign: TextAlign.center, style: tH2),
          const SizedBox(height: 6),
          Text(
            t('Add OPS Talent to an authenticator app (such as Google Authenticator), then enter the code it shows.'),
            textAlign: TextAlign.center,
            style: tSub,
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(onPressed: _openApp, icon: const Icon(Icons.open_in_new_rounded), label: Text(t('Open authenticator app'))),
          const SizedBox(height: 10),
          if (qr != null) ...[
            Text(t('Or scan this code from another phone:'), textAlign: TextAlign.center, style: tSmall),
            const SizedBox(height: 6),
            Center(child: Image.memory(qr, width: 160, height: 160)),
          ],
          const SizedBox(height: 6),
          Text(t('Or type this key:'), textAlign: TextAlign.center, style: tSmall),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: SelectableText(widget.setup.key, style: const TextStyle(fontFamily: 'monospace', fontSize: 14, fontWeight: FontWeight.w600)),
              ),
              IconButton(
                tooltip: t('Copy'),
                icon: const Icon(Icons.copy_rounded, size: 20),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: widget.setup.key));
                  toast(context, t('Copied.'));
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            maxLength: 6,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, letterSpacing: 6),
            decoration: InputDecoration(hintText: t('6-digit code'), counterText: ''),
            onSubmitted: (_) => _confirm(),
          ),
          const SizedBox(height: 12),
          PrimaryButton(label: t('Turn on'), busy: busy, onPressed: busy ? null : _confirm),
        ],
      ),
    );
  }
}

/// Asks for the authenticator code (to turn two-step login off). Pops it, or null.
class _CodeSheet extends StatefulWidget {
  const _CodeSheet();
  @override
  State<_CodeSheet> createState() => _CodeSheetState();
}

class _CodeSheetState extends State<_CodeSheet> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _done() {
    if (_code.text.trim().length != 6) {
      toast(context, t('Enter the 6-digit code from your authenticator app.'));
      return;
    }
    Navigator.pop(context, _code.text.trim());
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Text(t('Turn off two-step login'), textAlign: TextAlign.center, style: tH2),
        const SizedBox(height: 6),
        Text(t('Enter the 6-digit code from your authenticator app.'), textAlign: TextAlign.center, style: tSub),
        const SizedBox(height: 14),
        TextField(
          controller: _code,
          autofocus: true,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          maxLength: 6,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, letterSpacing: 6),
          decoration: InputDecoration(hintText: t('6-digit code'), counterText: ''),
          onSubmitted: (_) => _done(),
        ),
        const SizedBox(height: 12),
        PrimaryButton(label: t('Turn off'), color: XC.red, onPressed: _done),
      ],
    ),
  );
}

/// Terms of Service and Privacy Policy, read in the app.
class _PoliciesScreen extends StatelessWidget {
  const _PoliciesScreen({required this.policies});
  final List<Policy> policies;
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: policies.length,
    child: Scaffold(
      backgroundColor: XC.bg,
      appBar: AppBar(
        backgroundColor: XC.bg,
        surfaceTintColor: Colors.transparent,
        title: Text(t('Terms and privacy policy'), style: tH2),
        bottom: policies.length > 1 ? TabBar(tabs: [for (final p in policies) Tab(text: p.title)]) : null,
      ),
      body: policies.isEmpty
          ? Center(child: Text(t('Nothing to show yet.'), style: tSub))
          : TabBarView(
              children: [
                for (final p in policies)
                  ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                    children: [
                      Text(p.title, style: tTitle),
                      const SizedBox(height: 4),
                      Text(t('Version {v}', {'v': p.version}), style: tSub),
                      const SizedBox(height: 16),
                      SelectableText(p.content, style: const TextStyle(fontSize: 14.5, height: 1.6, color: XC.ink)),
                    ],
                  ),
              ],
            ),
    ),
  );
}
