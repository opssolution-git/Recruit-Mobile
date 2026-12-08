import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';

/// Google OAuth web client ID of the recruitment server (its GOOGLE_CLIENT_ID).
/// Build with --dart-define=GOOGLE_SERVER_CLIENT_ID=...apps.googleusercontent.com
const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

const _loginRed = Color(0xFFC8323A);

/// First screen: photo background, email + password, Google, and glass shortcuts.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  final _passwordFocus = FocusNode();
  bool busy = false;
  bool hidePassword = true;

  /// Set when the server emailed a 6-digit code (account not confirmed yet).
  String? challengeId;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _code.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return t('Good morning!');
    if (h < 18) return t('Good afternoon!');
    return t('Good evening!');
  }

  Future<void> _run(Future<void> Function() f) async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => busy = true);
    await guard(context, f);
    if (mounted) setState(() => busy = false);
  }

  void _signIn() {
    final email = _email.text.trim();
    if (!email.contains('@') || _password.text.isEmpty) {
      toast(context, t('Enter your email and password.'));
      return;
    }
    _run(() async {
      final st = context.read<AppState>();
      final r = await st.api.signIn(email, _password.text);
      switch (r) {
        case SignedIn(:final me):
          st.signedIn(me);
        case NeedsEmailCode(challengeId: final id):
          setState(() => challengeId = id);
      }
    });
  }

  void _verify() {
    if (_code.text.trim().length != 6) {
      toast(context, t('Enter the 6-digit code from your email.'));
      return;
    }
    _run(() async {
      final st = context.read<AppState>();
      st.signedIn(await st.api.verifyEmail(challengeId!, _code.text));
    });
  }

  void _resend() => _run(() async {
    final id = await context.read<AppState>().api.resendCode(challengeId!);
    setState(() => challengeId = id);
    if (mounted) toast(context, t('A new code is on its way.'));
  });

  void _google() {
    if (googleServerClientId.isEmpty) {
      toast(context, t('Google sign-in is not set up in this build yet. Use your email.'));
      return;
    }
    _run(() async {
      final st = context.read<AppState>();
      final nonce = await st.api.googleNonce();
      final g = GoogleSignIn.instance;
      await g.initialize(serverClientId: googleServerClientId, nonce: nonce);
      final GoogleSignInAccount account;
      try {
        account = await g.authenticate();
      } on GoogleSignInException catch (e) {
        if (e.code == GoogleSignInExceptionCode.canceled) return;
        throw ApiException(t('Google sign-in failed. Please try again.'));
      }
      final idToken = account.authentication.idToken;
      if (idToken == null) throw ApiException(t('Google sign-in failed. Please try again.'));
      st.signedIn(await st.api.googleSignIn(idToken));
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: XC.navy,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Swap assets/images/signin_bg.jpg for any photo (a building, the office...).
            Image.asset('assets/images/signin_bg.jpg', fit: BoxFit.cover),
            // Darker toward the bottom so white text reads on any photo.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x33000000), Color(0x00000000), Color(0x66132A4A), Color(0xF00E1E36)],
                  stops: [0, 0.3, 0.55, 1],
                ),
              ),
            ),
            // One glass layer for every field and button here: one backdrop sample.
            LiquidGlassLayer(
              settings: Glass.clearSettings(),
              child: SafeArea(
                child: AnimatedPadding(
                  duration: const Duration(milliseconds: 180),
                  padding: EdgeInsets.only(bottom: bottom),
                  child: LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight - 28),
                        child: IntrinsicHeight(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Align(alignment: Alignment.centerLeft, child: LanguageButton()),
                              const Spacer(),
                              const SizedBox(height: 24),
                              Text(
                                _greeting,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white, fontSize: 17),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 46,
                                    height: 46,
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 2),
                                    ),
                                    child: Image.asset('assets/images/ops-logo.png', fit: BoxFit.contain),
                                  ),
                                  const SizedBox(width: 12),
                                  const Text(
                                    'OPS TALENT',
                                    style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                t('Good jobs from verified employers'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 14),
                              ),
                              const SizedBox(height: 22),
                              if (challengeId == null) ..._loginForm() else ..._codeForm(),
                              const SizedBox(height: 28),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  GlassCircleButton(glyph: 'G', label: 'Google', onTap: _google),
                                  GlassCircleButton(icon: Icons.work_outline_rounded, label: t('Jobs'), onTap: () => context.read<AppState>().browseAsGuest()),
                                  GlassCircleButton(
                                    icon: Icons.apartment_rounded,
                                    label: t('Companies'),
                                    onTap: () => context.read<AppState>().browseAsGuest(tab: 1),
                                  ),
                                  GlassCircleButton(icon: Icons.person_add_alt_rounded, label: t('Sign up'), onTap: () => openUrl(context, '$apiBase/signup')),
                                ],
                              ),
                              const SizedBox(height: 24),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)),
                                    child: const Text(
                                      'OPS',
                                      style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1),
                                    ),
                                  ),
                                  const Text('  •  App v1.0.0', style: TextStyle(color: Colors.white60, fontSize: 13)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _loginForm() => [
    _GlassField(
      controller: _email,
      hint: t('Email'),
      icon: Icons.mail_outline_rounded,
      keyboard: TextInputType.emailAddress,
      action: TextInputAction.next,
      autofill: const [AutofillHints.email],
      onSubmit: (_) => _passwordFocus.requestFocus(),
    ),
    const SizedBox(height: 12),
    Row(
      children: [
        Expanded(
          child: _GlassField(
            controller: _password,
            focus: _passwordFocus,
            hint: t('Password'),
            icon: Icons.lock_outline_rounded,
            obscure: hidePassword,
            action: TextInputAction.done,
            autofill: const [AutofillHints.password],
            onSubmit: (_) => _signIn(),
            trailing: GestureDetector(
              onTap: () => openUrl(context, '$apiBase/forgot-password'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  t('Forgot?'),
                  style: const TextStyle(color: Colors.white, fontSize: 15, decoration: TextDecoration.underline, decorationColor: Colors.white),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        _LoginButton(busy: busy, onTap: _signIn),
      ],
    ),
  ];

  List<Widget> _codeForm() => [
    Text(
      t('We emailed a 6-digit code to {email}.', {'email': _email.text.trim()}),
      textAlign: TextAlign.center,
      style: const TextStyle(color: Colors.white, fontSize: 14),
    ),
    const SizedBox(height: 12),
    Row(
      children: [
        Expanded(
          child: _GlassField(
            controller: _code,
            hint: t('6-digit code'),
            icon: Icons.pin_outlined,
            keyboard: TextInputType.number,
            action: TextInputAction.done,
            autofill: const [AutofillHints.oneTimeCode],
            onSubmit: (_) => _verify(),
          ),
        ),
        const SizedBox(width: 12),
        _LoginButton(busy: busy, onTap: _verify, label: t('Verify')),
      ],
    ),
    const SizedBox(height: 6),
    Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TextButton(
          onPressed: busy ? null : _resend,
          child: Text(t('Send a new code'), style: const TextStyle(color: Colors.white)),
        ),
        TextButton(
          onPressed: busy ? null : () => setState(() => challengeId = null),
          child: Text(t('Back'), style: const TextStyle(color: Colors.white70)),
        ),
      ],
    ),
  ];
}

class _GlassField extends StatelessWidget {
  const _GlassField({
    required this.controller,
    required this.hint,
    required this.icon,
    this.focus,
    this.obscure = false,
    this.keyboard,
    this.action,
    this.autofill,
    this.onSubmit,
    this.trailing,
  });
  final TextEditingController controller;
  final FocusNode? focus;
  final String hint;
  final IconData icon;
  final bool obscure;
  final TextInputType? keyboard;
  final TextInputAction? action;
  final Iterable<String>? autofill;
  final ValueChanged<String>? onSubmit;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 60,
    child: Glass(
      radius: 18,
      strength: 0.9,
      child: Row(
        children: [
          const SizedBox(width: 16),
          Icon(icon, color: Colors.white70, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focus,
              obscureText: obscure,
              keyboardType: keyboard,
              textInputAction: action,
              autofillHints: autofill,
              onSubmitted: onSubmit,
              autocorrect: false,
              cursorColor: Colors.white,
              style: const TextStyle(color: Colors.white, fontSize: 17),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 17),
                filled: false,
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          trailing ?? const SizedBox(width: 16),
        ],
      ),
    ),
  );
}

/// Red "Log in" button, as on the banking app style sign-in.
class _LoginButton extends StatelessWidget {
  const _LoginButton({required this.busy, required this.onTap, this.label});
  final bool busy;
  final VoidCallback onTap;
  final String? label;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 60,
    child: Material(
      color: _loginRed,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: busy ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Center(
            child: busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.login_rounded, color: Colors.white, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        label ?? t('Log in'),
                        style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
}
