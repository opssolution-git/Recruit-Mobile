import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'i18n.dart';
import 'live_notifications.dart';
import 'notifications.dart';
import 'push.dart';
import 'screens/notifications.dart';
import 'tab_bar.dart';
import 'theme.dart';
import 'widgets.dart';

/// For notifications that arrive outside any screen (live banner, opened push).
final appNavigator = GlobalKey<NavigatorState>();
final appMessenger = GlobalKey<ScaffoldMessengerState>();

/// Live updates, push and the in-app banner, shared by the job seeker and employer shells.
mixin NotificationHost<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  StreamSubscription<List<AppNotification>>? _live;
  StreamSubscription<({String id, String link})>? _opened;

  /// Opened from a push, or "View" on the banner. [link] is the notification's website link.
  void openFromNotification(String link) => openNotificationList();

  /// New notifications arrived while the app is open.
  void onNewNotifications(List<AppNotification> items) {}

  /// Back from the background.
  void onResumed() {}

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final api = context.read<AppState>().api;
    api.refreshUnread();
    LiveNotifications.instance.start(api);
    Push.instance.register(api);
    _live = LiveNotifications.instance.items.listen((items) {
      onNewNotifications(items);
      _announce(items);
    });
    _opened = Push.instance.opened.stream.listen((n) => _open(n.id, n.link));
  }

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
      onResumed();
    } else if (state == AppLifecycleState.paused) {
      LiveNotifications.instance.stop();
    }
  }

  /// Opening a notification anywhere marks it read, so the badge goes down.
  void _open(String id, String link) {
    if (id.isNotEmpty) context.read<AppState>().api.markNotificationRead(id).catchError((_) {});
    openFromNotification(link);
  }

  void openNotificationList() {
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
          action: SnackBarAction(label: t('View'), onPressed: () {
              if (mounted) _open(n.id, n.link ?? '');
            }),
        ),
      );
  }
}

/// Pages under the floating glass tab bar.
class TabShell extends StatelessWidget {
  const TabShell({super.key, required this.tabs, required this.pages, required this.tab, required this.onChanged, this.floatingActionButton});
  final List<(IconData, IconData, String)> tabs;
  final List<Widget> pages;
  final int tab;
  final ValueChanged<int> onChanged;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: true,
    floatingActionButton: floatingActionButton,
    floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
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
                // The first tab draws its own blue header under the status bar.
                veil: XC.bg,
                child: i == 0 ? pages[i] : SafeArea(bottom: false, child: pages[i]),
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
              child: TabBarTouch(tabs: tabs, tab: tab, onChanged: onChanged),
            ),
          ),
        ),
      ),
    ),
  );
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
