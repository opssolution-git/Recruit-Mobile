import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../google_config.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';

const _loginRed = Color(0xFFC8323A);

/// First screen: photo background, Continue with Google, Sign in with email
/// (opens the email + password form), and glass shortcuts.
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
  final _emailFocus = FocusNode();
  bool busy = false;
  bool hidePassword = true;

  /// The email + password form is open (after tapping Sign in with email).
  bool emailForm = false;

  /// The Create account form is open.
  bool signupForm = false;
  bool agreed = false;
  bool showNewPassword = false;
  List<Policy>? _policies;

  /// Set when the server emailed a 6-digit code (account not confirmed yet).
  String? challengeId;

  /// Set when the account has two-step login on: the code comes from an authenticator app.
  String? mfaToken;

  /// Set while resetting a forgotten password (the emailed code's challenge).
  String? resetChallenge;

  /// Last keyboard height seen while typing.
  double _keyboard = 0;

  bool get _typing => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() != null;

  /// How far to lift the page. Stays up while a field has focus, even if the
  /// keyboard closes for a moment: going from Email to Password swaps
  /// Gboard for the iOS keyboard (iOS insists on its own for passwords).
  double _lift(double keyboard) {
    if (keyboard > 0) {
      _keyboard = keyboard;
    } else if (!_typing) {
      _keyboard = 0;
    }
    return (_keyboard - 170).clamp(0.0, double.infinity);
  }

  void _focusChanged() {
    if (mounted) setState(() {});
  }

  /// Seconds until another code can be sent (the server allows one a minute).
  int _resendWait = 0;
  Timer? _resendTimer;

  /// A code was emailed: show the code form and wait a minute before offering another.
  void _gotCode(String id) {
    setState(() => challengeId = id);
    _startResendWait();
  }

  void _startResendWait() {
    _resendTimer?.cancel();
    setState(() => _resendWait = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _resendWait--);
      if (_resendWait <= 0) timer.cancel();
    });
  }

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_focusChanged);
    final st = context.read<AppState>();
    if (st.employerBlocked) {
      st.employerBlocked = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) toast(context, t(kEmployerAccountMessage));
      });
    }
    if (st.sessionExpired) {
      st.sessionExpired = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) toast(context, t('You were signed out. Please sign in again.'));
      });
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusChanged);
    _resendTimer?.cancel();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    _passwordFocus.dispose();
    _emailFocus.dispose();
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
          _gotCode(id);
        case NeedsMfaCode(mfaToken: final token):
          _askMfa(token);
      }
    });
  }

  void _askMfa(String token, {String method = 'email', String? googlePhoto}) {
    _code.clear();
    _mfaMethod = (method, googlePhoto);
    setState(() => mfaToken = token);
  }

  (String, String?) _mfaMethod = ('email', null);

  void _verifyMfa() {
    if (_code.text.trim().length != 6) {
      toast(context, t('Enter the 6-digit code from your authenticator app.'));
      return;
    }
    _run(() async {
      final st = context.read<AppState>();
      try {
        st.signedIn(await st.api.verifyMfa(mfaToken!, _code.text), method: _mfaMethod.$1, googlePhoto: _mfaMethod.$2);
      } on ApiException catch (e) {
        if (e.code == 'MFA_TOKEN_EXPIRED' && mounted) setState(() => mfaToken = null);
        rethrow;
      }
    });
  }

  /// "Forgot?": email a reset code, then ask for it and a new password.
  void _forgot() {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      toast(context, t('Enter your email first.'));
      _emailFocus.requestFocus();
      return;
    }
    _run(() async {
      final id = await context.read<AppState>().api.requestPasswordReset(email);
      _code.clear();
      _password.clear();
      setState(() => resetChallenge = id);
      _startResendWait();
    });
  }

  void _resendReset() => _run(() async {
    final id = await context.read<AppState>().api.requestPasswordReset(_email.text.trim());
    setState(() => resetChallenge = id);
    _startResendWait();
    if (mounted) toast(context, t('A new code is on its way.'));
  });

  void _savePassword() {
    if (_code.text.trim().length != 6) {
      toast(context, t('Enter the 6-digit code from your email.'));
      return;
    }
    if (_password.text.length < kMinPasswordLength) {
      toast(context, t('Use at least {n} characters for your password.', {'n': kMinPasswordLength}));
      return;
    }
    _run(() async {
      await context.read<AppState>().api.resetPassword(resetChallenge!, _code.text, _password.text);
      if (!mounted) return;
      setState(() {
        resetChallenge = null;
        emailForm = true;
      });
      toast(context, t('Your password is changed. Signing you in…'));
      _signIn();
    });
  }

  /// Sign in with a code emailed to the address instead of the password.
  void _emailCode() {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      toast(context, t('Enter your email first.'));
      _emailFocus.requestFocus();
      return;
    }
    _run(() async {
      final id = await context.read<AppState>().api.requestSigninCode(email);
      _code.clear();
      _gotCode(id);
    });
  }

  void _openSignup() {
    setState(() {
      signupForm = true;
      emailForm = false;
      challengeId = null;
    });
    Future.delayed(const Duration(milliseconds: 280), () {
      if (mounted && signupForm) _emailFocus.requestFocus();
    });
    _loadPolicies();
  }

  Future<List<Policy>> _loadPolicies() async {
    final p = _policies ?? await context.read<AppState>().api.policies();
    _policies = p;
    return p;
  }

  void _signUp() {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      toast(context, t('Enter your email.'));
      return;
    }
    if (_password.text.length < kMinPasswordLength) {
      toast(context, t('Use at least {n} characters for your password.', {'n': kMinPasswordLength}));
      return;
    }
    if (!agreed) {
      toast(context, t('Please agree to the Terms and Privacy Policy.'));
      return;
    }
    _run(() async {
      final policies = await _loadPolicies();
      if (!mounted) return;
      final id = await context.read<AppState>().api.signUp(email, _password.text, policies);
      _code.clear();
      _gotCode(id);
    });
  }

  /// Show a policy in a sheet, read in the app.
  Future<void> _showPolicy(String type) async {
    List<Policy> list;
    try {
      list = await _loadPolicies();
    } catch (_) {
      if (mounted) toast(context, t('Can’t reach the server. Check your internet and try again.'));
      return;
    }
    final p = list.where((x) => x.type == type).firstOrNull;
    if (p == null || !mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (c, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 32),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(color: XC.line, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              p.title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: XC.ink),
            ),
            const SizedBox(height: 4),
            Text(t('Version {v}', {'v': p.version}), style: tSub),
            const SizedBox(height: 16),
            SelectableText(p.content, style: const TextStyle(fontSize: 14.5, height: 1.6, color: XC.ink)),
          ],
        ),
      ),
    );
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
    final String id;
    try {
      id = await context.read<AppState>().api.resendCode(challengeId!);
    } on ApiException catch (e) {
      // An email that already has an account gets a made-up challenge the server can't resend.
      if (signupForm && e.code == 'INVALID_CODE') throw ApiException(t('No code could be sent. If you already have an account, log in instead.'));
      rethrow;
    }
    _gotCode(id);
    if (mounted) toast(context, t('A new code is on its way.'));
  });

  void _google() {
    if (Platform.isIOS && googleIosClientId.isEmpty) {
      toast(context, t('Google sign-in is not set up in this build yet. Use your email.'));
      return;
    }
    _run(() async {
      final st = context.read<AppState>();
      final web = await st.api.googleWebClientId();
      if (web == null) throw ApiException(t('Google sign-in is not set up in this build yet. Use your email.'));
      final nonce = await st.api.googleNonce();
      final g = GoogleSignIn.instance;
      await g.initialize(clientId: Platform.isIOS ? googleIosClientId : null, serverClientId: web, nonce: nonce);
      final GoogleSignInAccount account;
      try {
        account = await g.authenticate();
      } on GoogleSignInException catch (e) {
        if (e.code == GoogleSignInExceptionCode.canceled) return;
        throw ApiException(t('Google sign-in failed. Please try again.'));
      }
      final idToken = account.authentication.idToken;
      if (idToken == null) throw ApiException(t('Google sign-in failed. Please try again.'));
      try {
        switch (await st.api.googleSignIn(idToken)) {
          case SignedIn(:final me):
            st.signedIn(me, method: 'google', googlePhoto: account.photoUrl);
          case NeedsMfaCode(mfaToken: final token):
            _askMfa(token, method: 'google', googlePhoto: account.photoUrl);
          case NeedsEmailCode(challengeId: final id):
            _gotCode(id);
        }
      } on GoogleSignupNeeded catch (need) {
        // New to OPS Talent: agree to the policies, then the account is made from Google.
        if (!mounted) return;
        final policies = await _loadPolicies();
        if (!mounted || await _confirmGoogleSignup(need.email ?? account.email) != true) return;
        final r = await st.api.socialSignUp(need.signupToken, policies);
        switch (r) {
          case SignedIn(:final me):
            st.signedIn(me, method: 'google', googlePhoto: account.photoUrl);
          case NeedsEmailCode(challengeId: final id):
            _email.text = need.email ?? account.email;
            _gotCode(id);
          case NeedsMfaCode(mfaToken: final token):
            _askMfa(token, method: 'google', googlePhoto: account.photoUrl);
        }
      }
    });
  }

  /// "Create your account with Google": shows the email and asks to agree to the policies.
  Future<bool?> _confirmGoogleSignup(String email) {
    var ok = false;
    return showAppSheet<bool>(
      context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('Create your account'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: XC.ink),
            ),
            const SizedBox(height: 6),
            Text(t('No account uses {email} yet. Create one with your Google account?', {'email': email}), textAlign: TextAlign.center, style: tSub),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () => set(() => ok = !ok),
              behavior: HitTestBehavior.opaque,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(value: ok, activeColor: kSky, onChanged: (v) => set(() => ok = v ?? false)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Wrap(
                        children: [
                          Text(t('I agree to the '), style: const TextStyle(fontSize: 14, color: XC.ink)),
                          GestureDetector(
                            onTap: () => _showPolicy('terms_of_service'),
                            child: Text(
                              t('Terms of Service'),
                              style: const TextStyle(fontSize: 14, color: XC.primary, fontWeight: FontWeight.w700, decoration: TextDecoration.underline),
                            ),
                          ),
                          Text(t(' and '), style: const TextStyle(fontSize: 14, color: XC.ink)),
                          GestureDetector(
                            onTap: () => _showPolicy('privacy_policy'),
                            child: Text(
                              t('Privacy Policy'),
                              style: const TextStyle(fontSize: 14, color: XC.primary, fontWeight: FontWeight.w700, decoration: TextDecoration.underline),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            PrimaryButton(label: t('Create account'), icon: Icons.person_add_alt_rounded, onPressed: ok ? () => Navigator.pop(c, true) : null),
            const SizedBox(height: 6),
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Cancel'))),
          ],
        ),
      ),
    );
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
                // Glides up over the keyboard with its own easing (third-party
                // keyboards such as Gboard report their height in jumps), and
                // moves the page without re-laying it out.
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: _lift(bottom)),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, child) => Transform.translate(offset: Offset(0, -v), child: child),
                  // Fills the screen when the form is short, and scrolls when it is
                  // taller (the Sign up form): the form sits at the bottom.
                  child: LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight - 28),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Align(alignment: Alignment.centerLeft, child: LanguageButton()),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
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
                                // Buttons, email form and code form cross-fade while the height eases.
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 320),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.topCenter,
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 260),
                                    switchInCurve: Curves.easeOutCubic,
                                    switchOutCurve: Curves.easeInCubic,
                                    layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
                                    transitionBuilder: (child, a) => FadeTransition(
                                      opacity: a,
                                      child: SlideTransition(
                                        position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(a),
                                        child: child,
                                      ),
                                    ),
                                    child: Column(
                                      key: ValueKey(
                                        resetChallenge != null
                                            ? 'reset'
                                            : mfaToken != null
                                            ? 'mfa'
                                            : challengeId != null
                                            ? 'code'
                                            : signupForm
                                            ? 'signup'
                                            : emailForm
                                            ? 'email'
                                            : 'choices',
                                      ),
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: resetChallenge != null
                                          ? _resetForm()
                                          : mfaToken != null
                                          ? _mfaForm()
                                          : challengeId != null
                                          ? _codeForm()
                                          : signupForm
                                          ? _signupForm()
                                          : emailForm
                                          ? _loginForm()
                                          : _choices(),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 28),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                  children: [
                                    GlassCircleButton(
                                      icon: Icons.work_outline_rounded,
                                      label: t('Jobs'),
                                      onTap: () => context.read<AppState>().browseAsGuest(),
                                    ),
                                    GlassCircleButton(
                                      icon: Icons.apartment_rounded,
                                      label: t('Companies'),
                                      onTap: () => context.read<AppState>().browseAsGuest(tab: 1),
                                    ),
                                    GlassCircleButton(icon: Icons.person_add_alt_rounded, label: t('Sign up'), onTap: _openSignup),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                Text.rich(
                                  TextSpan(
                                    style: const TextStyle(color: Colors.white60, fontSize: 13),
                                    children: [
                                      TextSpan(text: t('Powered by ')),
                                      const TextSpan(
                                        text: 'OPS Solutions',
                                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                      ),
                                    ],
                                  ),
                                  textAlign: TextAlign.center,
                                ),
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
          ],
        ),
      ),
    );
  }

  /// The two ways to sign in, as on the first screen.
  List<Widget> _choices() => [
    _PillButton(
      white: true,
      busy: busy,
      icon: SvgPicture.string(_googleSvg, width: 22, height: 22),
      label: busy ? t('Signing in…') : t('Continue with Google'),
      onTap: _google,
    ),
    const SizedBox(height: 12),
    _PillButton(
      icon: const Icon(Icons.mail_outline_rounded, color: Colors.white, size: 22),
      label: t('Sign in with email'),
      onTap: () {
        setState(() => emailForm = true);
        // Open the keyboard once the form has faded in.
        Future.delayed(const Duration(milliseconds: 280), () {
          if (mounted && emailForm) _emailFocus.requestFocus();
        });
      },
    ),
  ];

  List<Widget> _loginForm() => [
    _GlassField(
      controller: _email,
      focus: _emailFocus,
      hint: t('Email'),
      icon: Icons.mail_outline_rounded,
      keyboard: TextInputType.emailAddress,
      action: TextInputAction.next,
      autofill: const [AutofillHints.email],
      onSubmit: (_) => _passwordFocus.requestFocus(),
    ),
    const SizedBox(height: 12),
    _GlassField(
      controller: _password,
      focus: _passwordFocus,
      hint: t('Password'),
      icon: Icons.lock_outline_rounded,
      obscure: hidePassword,
      action: TextInputAction.done,
      autofill: const [AutofillHints.password],
      onSubmit: (_) => _signIn(),
      trailing: GestureDetector(
        onTap: busy ? null : _forgot,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            t('Forgot?'),
            style: const TextStyle(color: Colors.white, fontSize: 15, decoration: TextDecoration.underline, decorationColor: Colors.white),
          ),
        ),
      ),
    ),
    const SizedBox(height: 16),
    _LoginButton(busy: busy, onTap: _signIn),
    const SizedBox(height: 4),
    Center(
      child: TextButton(
        onPressed: busy ? null : _emailCode,
        child: Text(
          t('Email me a sign-in code instead'),
          style: const TextStyle(color: Colors.white, fontSize: 14, decoration: TextDecoration.underline, decorationColor: Colors.white),
        ),
      ),
    ),
    Center(
      child: TextButton(
        onPressed: busy
            ? null
            : () {
                FocusManager.instance.primaryFocus?.unfocus();
                setState(() => emailForm = false);
              },
        child: Text(
          t('Other ways to sign in'),
          style: const TextStyle(color: Colors.white, fontSize: 14, decoration: TextDecoration.underline, decorationColor: Colors.white),
        ),
      ),
    ),
  ];

  List<Widget> _signupForm() => [
    Text(
      t('Create your account'),
      textAlign: TextAlign.center,
      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
    ),
    const SizedBox(height: 12),
    // One tap: the account is made from the Gmail address.
    _PillButton(white: true, busy: busy, icon: SvgPicture.string(_googleSvg, width: 22, height: 22), label: t('Sign up with Google'), onTap: _google),
    const SizedBox(height: 14),
    Row(
      children: [
        const Expanded(child: Divider(color: Colors.white38)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(t('or with email'), style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ),
        const Expanded(child: Divider(color: Colors.white38)),
      ],
    ),
    const SizedBox(height: 14),
    _GlassField(
      controller: _email,
      focus: _emailFocus,
      hint: t('Email'),
      icon: Icons.mail_outline_rounded,
      keyboard: TextInputType.emailAddress,
      action: TextInputAction.next,
      autofill: const [AutofillHints.email],
      onSubmit: (_) => _passwordFocus.requestFocus(),
    ),
    const SizedBox(height: 12),
    _GlassField(
      controller: _password,
      focus: _passwordFocus,
      hint: t('New password'),
      icon: Icons.lock_outline_rounded,
      obscure: !showNewPassword,
      action: TextInputAction.done,
      autofill: const [AutofillHints.newPassword],
      onSubmit: (_) => _signUp(),
      trailing: IconButton(
        onPressed: () => setState(() => showNewPassword = !showNewPassword),
        icon: Icon(showNewPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.white70, size: 21),
      ),
    ),
    const SizedBox(height: 8),
    _lengthCheck(),
    const SizedBox(height: 10),
    GestureDetector(
      onTap: () => setState(() => agreed = !agreed),
      behavior: HitTestBehavior.opaque,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 24,
            height: 24,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(
              color: agreed ? kSky : Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: Colors.white.withValues(alpha: 0.8), width: 1.5),
            ),
            child: agreed ? const Icon(Icons.check_rounded, size: 17, color: Colors.white) : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Wrap(
              children: [
                Text(t('I agree to the '), style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.5)),
                _Link(label: t('Terms of Service'), onTap: () => _showPolicy('terms_of_service')),
                Text(t(' and '), style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.5)),
                _Link(label: t('Privacy Policy'), onTap: () => _showPolicy('privacy_policy')),
              ],
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    _LoginButton(busy: busy, onTap: _signUp, label: t('Create account'), icon: Icons.person_add_alt_rounded),
    const SizedBox(height: 4),
    Center(
      child: TextButton(
        onPressed: busy
            ? null
            : () {
                setState(() {
                  signupForm = false;
                  emailForm = true;
                });
              },
        child: Text(
          t('Already have an account? Log in'),
          style: const TextStyle(color: Colors.white, fontSize: 14, decoration: TextDecoration.underline, decorationColor: Colors.white),
        ),
      ),
    ),
  ];

  /// From the sign-up code step to the email log-in form, keeping the email.
  void _loginInstead() => setState(() {
    challengeId = null;
    signupForm = false;
    emailForm = true;
    _code.clear();
    _password.clear();
  });

  List<Widget> _resetForm() => [
    Text(
      t('We emailed a 6-digit code to {email}. Enter it and choose a new password.', {'email': _email.text.trim()}),
      textAlign: TextAlign.center,
      style: const TextStyle(color: Colors.white, fontSize: 14),
    ),
    const SizedBox(height: 12),
    _GlassField(
      controller: _code,
      hint: t('6-digit code'),
      icon: Icons.pin_outlined,
      keyboard: TextInputType.number,
      action: TextInputAction.next,
      autofill: const [AutofillHints.oneTimeCode],
      onSubmit: (_) => _passwordFocus.requestFocus(),
    ),
    const SizedBox(height: 12),
    _GlassField(
      controller: _password,
      focus: _passwordFocus,
      hint: t('New password'),
      icon: Icons.lock_outline_rounded,
      obscure: !showNewPassword,
      action: TextInputAction.done,
      autofill: const [AutofillHints.newPassword],
      onSubmit: (_) => _savePassword(),
      trailing: IconButton(
        onPressed: () => setState(() => showNewPassword = !showNewPassword),
        icon: Icon(showNewPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.white70, size: 21),
      ),
    ),
    const SizedBox(height: 8),
    _lengthCheck(),
    const SizedBox(height: 12),
    _LoginButton(busy: busy, onTap: _savePassword, label: t('Save new password')),
    const SizedBox(height: 6),
    Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TextButton(
          onPressed: busy || _resendWait > 0 ? null : _resendReset,
          child: Text(
            _resendWait > 0 ? t('Send a new code in {s}s', {'s': _resendWait}) : t('Send a new code'),
            style: TextStyle(color: _resendWait > 0 ? Colors.white60 : Colors.white),
          ),
        ),
        TextButton(
          onPressed: busy ? null : () => setState(() => resetChallenge = null),
          child: Text(t('Back'), style: const TextStyle(color: Colors.white70)),
        ),
      ],
    ),
  ];

  /// Live password length check under a new password field.
  Widget _lengthCheck() => ListenableBuilder(
      listenable: _password,
      builder: (context, _) {
        final n = _password.text.length;
        final ok = n >= kMinPasswordLength;
        return Row(
          children: [
            const SizedBox(width: 6),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Icon(
                ok ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                key: ValueKey(ok),
                size: 16,
                color: ok ? const Color(0xFF6EE7A8) : Colors.white70,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              t('At least {n} characters ({count}/{n})', {'n': kMinPasswordLength, 'count': n}),
              style: TextStyle(color: ok ? const Color(0xFF6EE7A8) : Colors.white70, fontSize: 13),
            ),
          ],
        );
      },
    );

  List<Widget> _mfaForm() => [
    Text(
      t('Two-step login is on. Enter the 6-digit code from your authenticator app.'),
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
            icon: Icons.verified_user_outlined,
            keyboard: TextInputType.number,
            action: TextInputAction.done,
            autofill: const [AutofillHints.oneTimeCode],
            onSubmit: (_) => _verifyMfa(),
          ),
        ),
        const SizedBox(width: 12),
        _LoginButton(busy: busy, onTap: _verifyMfa, label: t('Verify')),
      ],
    ),
    const SizedBox(height: 6),
    Center(
      child: TextButton(
        onPressed: busy ? null : () => setState(() => mfaToken = null),
        child: Text(t('Back'), style: const TextStyle(color: Colors.white70)),
      ),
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
          onPressed: busy || _resendWait > 0 ? null : _resend,
          child: Text(
            _resendWait > 0 ? t('Send a new code in {s}s', {'s': _resendWait}) : t('Send a new code'),
            style: TextStyle(color: _resendWait > 0 ? Colors.white60 : Colors.white),
          ),
        ),
        TextButton(
          onPressed: busy ? null : () => setState(() => challengeId = null),
          child: Text(t('Back'), style: const TextStyle(color: Colors.white70)),
        ),
      ],
    ),
    // The server never says whether an email is taken, so say what to do if it is.
    if (signupForm) ...[
      const SizedBox(height: 6),
      Text(
        t('If you already have an account, no code is sent. Log in instead.'),
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 14),
      ),
      Center(
        child: TextButton(
          onPressed: busy ? null : _loginInstead,
          child: Text(
            t('Log in'),
            style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600, decoration: TextDecoration.underline, decorationColor: Colors.white),
          ),
        ),
      ),
    ],
  ];
}

class _GlassField extends StatefulWidget {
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
  State<_GlassField> createState() => _GlassFieldState();
}

class _GlassFieldState extends State<_GlassField> {
  late final FocusNode _focus = widget.focus ?? FocusNode();
  bool _on = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_changed);
  }

  void _changed() {
    if (_focus.hasFocus != _on) setState(() => _on = _focus.hasFocus);
  }

  @override
  void dispose() {
    _focus.removeListener(_changed);
    if (widget.focus == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedScale(
    // The field being typed in lifts a little, like iOS text fields on glass.
    scale: _on ? 1.02 : 1,
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutBack,
    child: SizedBox(
      height: 60,
      child: Glass(
        radius: 18,
        strength: 0.9,
        child: Row(
          children: [
            const SizedBox(width: 16),
            Icon(widget.icon, color: _on ? Colors.white : Colors.white70, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                obscureText: widget.obscure,
                keyboardType: widget.keyboard,
                textInputAction: widget.action,
                autofillHints: widget.autofill,
                onSubmitted: widget.onSubmit,
                autocorrect: false,
                cursorColor: Colors.white,
                style: const TextStyle(color: Colors.white, fontSize: 17),
                decoration: InputDecoration(
                  hintText: widget.hint,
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
            widget.trailing ?? const SizedBox(width: 16),
          ],
        ),
      ),
    ),
  );
}

/// Red "Log in" button, as on the banking app style sign-in.
class _LoginButton extends StatelessWidget {
  const _LoginButton({required this.busy, required this.onTap, this.label, this.icon = Icons.login_rounded});
  final bool busy;
  final VoidCallback onTap;
  final String? label;
  final IconData icon;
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
                      Icon(icon, color: Colors.white, size: 22),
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

/// Big rounded sign-in button: white (Google) or Liquid Glass (email).
class _PillButton extends StatelessWidget {
  const _PillButton({required this.icon, required this.label, required this.onTap, this.white = false, this.busy = false});
  final Widget icon;
  final String label;
  final VoidCallback onTap;
  final bool white;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    final content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        busy ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: white ? XC.ink : Colors.white)) : icon,
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: white ? const Color(0xFF111111) : Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: busy ? null : onTap,
        behavior: HitTestBehavior.opaque,
        child: GlassPress(
          scale: 1.03,
          child: SizedBox(
            height: 60,
            child: white
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 18, offset: Offset(0, 6))],
                    ),
                    child: content,
                  )
                : Glass(radius: 30, child: GlassTouchLight(child: content)),
          ),
        ),
      ),
    );
  }
}

/// Google's four-colour "G".
const _googleSvg =
    '<svg viewBox="0 0 48 48">'
    '<path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/>'
    '<path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/>'
    '<path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/>'
    '<path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/>'
    '</svg>';

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Text(
      label,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 14,
        height: 1.5,
        fontWeight: FontWeight.w700,
        decoration: TextDecoration.underline,
        decorationColor: Colors.white,
      ),
    ),
  );
}
