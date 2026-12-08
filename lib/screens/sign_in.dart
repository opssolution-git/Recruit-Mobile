import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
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

  /// Set when the server emailed a 6-digit code (account not confirmed yet).
  String? challengeId;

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

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_focusChanged);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusChanged);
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
      st.signedIn(await st.api.googleSignIn(idToken), method: 'google', googlePhoto: account.photoUrl);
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
                // Glides up over the keyboard with its own easing (third-party
                // keyboards such as Gboard report their height in jumps), and
                // moves the page without re-laying it out.
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: _lift(bottom)),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, child) => Transform.translate(offset: Offset(0, -v), child: child),
                  child: CustomScrollView(
                    physics: const ClampingScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                        sliver: SliverFillRemaining(
                          hasScrollBody: false,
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
                                      challengeId != null
                                          ? 'code'
                                          : emailForm
                                          ? 'email'
                                          : 'choices',
                                    ),
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: challengeId != null
                                        ? _codeForm()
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
                    ],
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
        onTap: () => openUrl(context, '$apiBase/forgot-password'),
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
