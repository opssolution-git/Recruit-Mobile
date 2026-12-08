import 'package:flutter/material.dart';

import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';

/// Notifications. The server has no mobile notification feed yet, so this shows the empty state.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: XC.bg, surfaceTintColor: Colors.transparent, title: Text(t('Notifications'), style: tH2)),
        body: Center(
          child: EmptyState(
            icon: Icons.notifications_none_rounded,
            title: t('No notifications yet'),
            body: t('Application updates and interview invitations will show here.'),
          ),
        ),
      );
}
