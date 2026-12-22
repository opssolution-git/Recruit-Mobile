import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'app_state.dart';
import 'candidate.dart';
import 'employer/shell.dart';
import 'i18n.dart';
import 'notifications.dart';
import 'screens/apply.dart';
import 'screens/companies.dart';
import 'screens/job_detail.dart';
import 'screens/explore.dart';
import 'screens/profile.dart';
import 'screens/saved.dart';
import 'screens/setup_guide.dart';
import 'screens/sign_in.dart';
import 'tab_shell.dart';
import 'theme.dart';
import 'widgets.dart';

/// Build flags:
///   --dart-define=RECRUIT_API=https://recruitment.opssolution.tech   (default)
///   --dart-define=GOOGLE_IOS_CLIENT_ID=...apps.googleusercontent.com   (see google_config.dart)
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Poppins is bundled in assets/google_fonts; never wait on the network for it.
  GoogleFonts.config.allowRuntimeFetching = false;
  await Future.wait([lang.load(), LiquidGlass.precache()]);
  final state = AppState(Api())..onExpired = () => appNavigator.currentState?.popUntil((r) => r.isFirst);
  state.start();
  runApp(ChangeNotifierProvider.value(value: state, child: const RecruitApp()));
}

class RecruitApp extends StatelessWidget {
  const RecruitApp({super.key});
  @override
  Widget build(BuildContext context) => LangScope(
    child: ListenableBuilder(
      listenable: lang,
      builder: (context, _) => MaterialApp(
        title: 'OPS Talent',
        debugShowCheckedModeBanner: false,
        locale: lang.lang.locale,
        supportedLocales: [for (final l in Lang.values) l.locale],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildTheme(),
        navigatorKey: appNavigator,
        scaffoldMessengerKey: appMessenger,
        // Tap outside a text field to close the keyboard.
        builder: (context, child) =>
            GestureDetector(behavior: HitTestBehavior.translucent, onTap: () => FocusManager.instance.primaryFocus?.unfocus(), child: child),
        home: const _Root(),
      ),
    ),
  );
}

class _Root extends StatelessWidget {
  const _Root();
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final Widget page = st.loading
        ? const Scaffold(
            key: ValueKey('loading'),
            body: Center(child: CircularProgressIndicator()),
          )
        : st.isEmployer
        ? EmployerRoot(key: ValueKey('employer-${st.me?.id}'))
        : st.inApp
        ? Shell(key: ValueKey('shell-${st.me?.id}'), startTab: st.startTab)
        : const SignInScreen(key: ValueKey('signin'));
    return AnimatedSwitcher(duration: const Duration(milliseconds: 350), child: page);
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key, this.startTab = 0});
  final int startTab;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver, NotificationHost {
  late int tab = widget.startTab;

  @override
  void initState() {
    super.initState();
    final back = context.read<AppState>().returnTo;
    context.read<AppState>().returnTo = null;
    // Back to the job a guest was on; apply leads to profile setup by itself, so skip the offer then.
    back != null ? WidgetsBinding.instance.addPostFrameCallback((_) => _returnTo(back)) : _offerSetup();
  }

  /// After sign-in from Save or Apply: reopen that job, then save it or start applying.
  Future<void> _returnTo(({Job job, String action}) back) async {
    final st = context.read<AppState>();
    if (!mounted || st.me == null) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => JobDetailScreen(job: back.job)));
    if (back.action == 'apply') {
      await ApplyScreen.open(context, back.job);
    } else if (!st.isSaved(back.job.id)) {
      await guard(context, () => st.toggleSaved(back.job.id));
      if (mounted) toast(context, t('Saved.'));
    }
  }

  /// A new job seeker (signed in, no profile yet) goes straight into the
  /// step-by-step profile guide, once per account on this phone.
  Future<void> _offerSetup() async {
    final st = context.read<AppState>();
    final id = st.me?.id;
    if (id == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'setup_offered_$id';
      if (prefs.getBool(key) ?? false) return;
      if (await st.api.candidateProfile() != null) {
        await prefs.setBool(key, true);
        return;
      }
      if (!mounted) return;
      await prefs.setBool(key, true);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SetupGuide()));
    } catch (_) {
      // Offline or server error: the guide is still on My profile.
    }
  }

  /// An identity check result opens Profile, where the card shows it (and "Try again"); others open the list.
  @override
  void openFromNotification(String link) {
    if (link != profileLink) return super.openFromNotification(link);
    appNavigator.currentState?.popUntil((route) => route.isFirst);
    go(3, haptic: false);
  }

  void go(int i, {bool haptic = true}) {
    if (i != tab) {
      if (haptic) HapticFeedback.selectionClick();
      FocusManager.instance.primaryFocus?.unfocus();
    }
    setState(() => tab = i);
    // Back on Explore after editing the profile elsewhere: update its ring.
    if (i == 0) context.read<AppState>().refreshProfileDone();
  }

  static const tabs = [
    (Icons.explore_outlined, Icons.explore_rounded, 'Explore'),
    (Icons.apartment_outlined, Icons.apartment_rounded, 'Companies'),
    (Icons.favorite_border_rounded, Icons.favorite_rounded, 'Saved'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [ExploreScreen(goTab: go), const CompaniesScreen(), const SavedScreen(), ProfileScreen(goTab: go)];
    return TabShell(
      tabs: tabs,
      pages: pages,
      tab: tab,
      onChanged: (i) => go(i, haptic: false),
    );
  }
}
