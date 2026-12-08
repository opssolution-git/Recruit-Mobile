import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'api.dart';
import 'app_state.dart';
import 'i18n.dart';
import 'screens/companies.dart';
import 'screens/explore.dart';
import 'screens/profile.dart';
import 'screens/saved.dart';
import 'screens/sign_in.dart';
import 'theme.dart';
import 'widgets.dart';

/// Build flags:
///   --dart-define=RECRUIT_API=https://recruitment.opssolution.tech   (default)
///   --dart-define=GOOGLE_SERVER_CLIENT_ID=...apps.googleusercontent.com
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([lang.load(), LiquidGlass.precache()]);
  final state = AppState(Api());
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

class _ShellState extends State<Shell> {
  late int tab = widget.startTab;

  void go(int i) {
    if (i != tab) {
      HapticFeedback.selectionClick();
      FocusManager.instance.primaryFocus?.unfocus();
    }
    setState(() => tab = i);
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
    return Scaffold(
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Tabs keep their state; the new one fades and rises in.
          for (var i = 0; i < pages.length; i++)
            IgnorePointer(
              ignoring: i != tab,
              child: ExcludeSemantics(
                excluding: i != tab,
                // The fade itself must keep ticking; only the page inside pauses.
                child: AnimatedOpacity(
                  opacity: i == tab ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  child: AnimatedSlide(
                    offset: i == tab ? Offset.zero : const Offset(0, 0.015),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    child: TickerMode(
                      enabled: i == tab,
                      // Explore draws its own blue header under the status bar.
                      child: i == 0 ? pages[i] : SafeArea(bottom: false, child: pages[i]),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
          child: SizedBox(
            height: 68,
            child: Glass(
              radius: 34,
              strength: 2.4,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Stack(
                  children: [
                    // The blue pill slides to the selected tab with a little spring.
                    AnimatedAlign(
                      alignment: Alignment(-1 + 2 * tab / (tabs.length - 1), 0),
                      duration: const Duration(milliseconds: 420),
                      curve: const Cubic(0.34, 1.36, 0.64, 1),
                      child: FractionallySizedBox(
                        widthFactor: 1 / tabs.length,
                        heightFactor: 1,
                        // Soft sky-blue glass, bright blue icon on it.
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFFE3F1FD), Color(0xFFC9E3F9)],
                            ),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 1.2),
                            boxShadow: [BoxShadow(color: _sky.withValues(alpha: 0.22), blurRadius: 14, offset: const Offset(0, 4))],
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < tabs.length; i++)
                          Expanded(
                            child: _TabButton(tab: tabs[i], selected: i == tab, onTap: () => go(i)),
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
    );
  }
}

/// Bright sky blue for the selected tab.
const _sky = Color(0xFF229CEB);

class _TabButton extends StatelessWidget {
  const _TabButton({required this.tab, required this.selected, required this.onTap});
  final (IconData, IconData, String) tab;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: t(tab.$3),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: selected ? _sky : XC.ink2),
              duration: const Duration(milliseconds: 240),
              builder: (_, c, _) => AnimatedScale(
                scale: selected ? 1.08 : 1,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                child: Icon(selected ? tab.$2 : tab.$1, size: 23, color: c),
              ),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 240),
              style: TextStyle(fontSize: 11, fontWeight: selected ? FontWeight.w600 : FontWeight.w500, color: selected ? _sky : XC.ink2),
              child: Text(t(tab.$3), maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    ),
  );
}
