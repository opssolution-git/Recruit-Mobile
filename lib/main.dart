import 'dart:async';

import 'package:cupertino_native/cupertino_native.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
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
import 'i18n.dart';
import 'live_notifications.dart';
import 'notifications.dart';
import 'push.dart';
import 'screens/notifications.dart';
import 'screens/apply.dart';
import 'screens/companies.dart';
import 'screens/job_detail.dart';
import 'screens/explore.dart';
import 'screens/profile.dart';
import 'screens/saved.dart';
import 'screens/setup_guide.dart';
import 'screens/sign_in.dart';
import 'tab_bar.dart';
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

/// For notifications that arrive outside any screen (live banner, opened push).
final appNavigator = GlobalKey<NavigatorState>();
final appMessenger = GlobalKey<ScaffoldMessengerState>();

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

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  late int tab = widget.startTab;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final back = context.read<AppState>().returnTo;
    context.read<AppState>().returnTo = null;
    // Back to the job a guest was on; apply leads to profile setup by itself, so skip the offer then.
    back != null ? WidgetsBinding.instance.addPostFrameCallback((_) => _returnTo(back)) : _offerSetup();
    final api = context.read<AppState>().api;
    api.refreshUnread();
    LiveNotifications.instance.start(api);
    Push.instance.register(api);
    _live = LiveNotifications.instance.items.listen(_announce);
    _opened = Push.instance.opened.stream.listen((_) => _openNotifications());
  }

  StreamSubscription<List<AppNotification>>? _live;
  StreamSubscription<String>? _opened;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _live?.cancel();
    _opened?.cancel();
    LiveNotifications.instance.stop();
    super.dispose();
  }

  /// Back in the app: reconnect live updates and refresh the badge. In the background, push takes over.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final api = context.read<AppState>().api;
    if (state == AppLifecycleState.resumed) {
      api.refreshUnread();
      LiveNotifications.instance.start(api);
    } else if (state == AppLifecycleState.paused) {
      LiveNotifications.instance.stop();
    }
  }

  void _openNotifications() {
    final api = context.read<AppState>().api;
    appNavigator.currentState?.push(MaterialPageRoute(builder: (_) => const NotificationsScreen())).then((_) => api.refreshUnread());
  }

  /// A new notification while the app is open: a short banner with a button to see it.
  void _announce(List<AppNotification> items) {
    if (onNotificationsScreen) return;
    final n = items.last;
    appMessenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (n.body.isNotEmpty) Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
          action: SnackBarAction(label: t('View'), onPressed: _openNotifications),
        ),
      );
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

  void go(int i, {bool haptic = true}) {
    if (i != tab) {
      if (haptic) HapticFeedback.selectionClick();
      FocusManager.instance.primaryFocus?.unfocus();
    }
    setState(() => tab = i);
    // Back on Explore after editing the profile elsewhere: update its ring.
    if (i == 0) context.read<AppState>().refreshProfileDone();
  }

  /// SF Symbols for the native iPhone tab bar, in [tabs] order.
  static const _symbols = ['safari', 'building.2', 'heart', 'person.crop.circle'];

  /// iPhone: Apple's own tab bar (Liquid Glass on iOS 26), as Telegram uses.
  Widget _nativeTabBar() => SafeArea(
    top: false,
    child: CNTabBar(
      items: [for (var i = 0; i < tabs.length; i++) CNTabBarItem(label: t(tabs[i].$3), icon: CNSymbol(_symbols[i]))],
      currentIndex: tab,
      tint: kSky,
      onTap: go,
    ),
  );

  static const tabs = [
    (Icons.explore_outlined, Icons.explore_rounded, 'Explore'),
    (Icons.apartment_outlined, Icons.apartment_rounded, 'Companies'),
    (Icons.favorite_border_rounded, Icons.favorite_rounded, 'Saved'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [ExploreScreen(goTab: go), const CompaniesScreen(), const SavedScreen(), ProfileScreen(goTab: go)];
    return Scaffold(
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Tabs keep their state. Only the selected one is shown (no two pages
          // on screen at once); it rises in under a veil that fades away.
          // Glass can't be faded with opacity, so the page itself never is.
          for (var i = 0; i < pages.length; i++)
            Offstage(
              offstage: i != tab,
              child: TickerMode(
                enabled: i == tab,
                child: _TabEnter(
                  key: ValueKey('tab$i'),
                  active: i == tab,
                  // Explore draws its own blue header under the status bar.
                  veil: XC.bg,
                  child: i == 0 ? pages[i] : SafeArea(bottom: false, child: pages[i]),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: defaultTargetPlatform == TargetPlatform.iOS
          ? _nativeTabBar()
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                child: SizedBox(
                  height: 68,
                  child: Glass(
                    radius: 34,
                    strength: 2.4,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: TabBarTouch(tabs: tabs, tab: tab, onChanged: (i) => go(i, haptic: false)),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Plays a short "rise in" each time its tab becomes the selected one.
class _TabEnter extends StatefulWidget {
  const _TabEnter({super.key, required this.active, required this.veil, required this.child});
  final bool active;
  final Color veil;
  final Widget child;
  @override
  State<_TabEnter> createState() => _TabEnterState();
}

class _TabEnterState extends State<_TabEnter> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 260), value: 1);
  late final _a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void didUpdateWidget(_TabEnter old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      AnimatedBuilder(
        animation: _a,
        builder: (context, child) => Transform.translate(offset: Offset(0, 16 * (1 - _a.value)), child: child),
        child: widget.child,
      ),
      IgnorePointer(
        child: AnimatedBuilder(
          animation: _a,
          builder: (context, _) => _a.value >= 1 ? const SizedBox.shrink() : ColoredBox(color: widget.veil.withValues(alpha: 1 - _a.value)),
        ),
      ),
    ],
  );
}
