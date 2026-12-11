import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../notifications.dart';
import '../screens/profile.dart' show confirmSignOut;
import '../tab_shell.dart';
import '../theme.dart';
import '../widgets.dart';
import 'account.dart';
import 'applicants.dart';
import 'employer_api.dart';
import 'home.dart';
import 'interviews.dart';
import 'jobs.dart';
import 'job_create.dart';
import 'links.dart';

/// The employer side of the app: loads the person's companies, then opens the tabs.
class EmployerRoot extends StatelessWidget {
  const EmployerRoot({super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final company = st.company;
    if (company != null) return EmployerShell(company: company);
    if (st.companies == null && st.companiesError == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // No company yet: still being checked, or the person was removed from it.
    final failed = st.companiesError != null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: EmptyState(
              icon: failed ? Icons.cloud_off_rounded : Icons.apartment_rounded,
              title: failed ? t('Couldn’t load this page') : t('No company yet'),
              body: st.companiesError ?? t('Your company may still be under review, or your access was removed. Check on the website or ask your company admin.'),
              action: Column(
                children: [
                  PrimaryButton(label: t('Try again'), onPressed: st.loadCompanies),
                  const SizedBox(height: 8),
                  TextButton(onPressed: () => openUrl(context, '$apiBase/dashboard'), child: Text(t('Open the website'))),
                  TextButton(
                    onPressed: () => confirmSignOut(context, st),
                    child: Text(t('Sign out'), style: const TextStyle(color: XC.red)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EmployerShell extends StatefulWidget {
  const EmployerShell({super.key, required this.company});
  final EmployerCompany company;
  @override
  State<EmployerShell> createState() => _EmployerShellState();
}

class _EmployerShellState extends State<EmployerShell> with WidgetsBindingObserver, NotificationHost {
  int tab = 0;

  static const tabs = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.people_outline_rounded, Icons.people_rounded, 'Candidates'),
    (Icons.event_outlined, Icons.event_rounded, 'Interviews'),
    (Icons.work_outline_rounded, Icons.work_rounded, 'Jobs'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Account'),
  ];

  void _reload() => context.read<AppState>().employerChanges.value++;

  @override
  void onNewNotifications(List<AppNotification> items) => _reload();

  @override
  void onResumed() => _reload();

  @override
  void openFromNotification(String link) {
    final page = appNavigator.currentContext;
    if (page == null || !link.startsWith('/dashboard')) return openNotificationList();
    openEmployerLink(page, link);
  }

  void go(int i) {
    if (i != tab) {
      HapticFeedback.selectionClick();
      FocusManager.instance.primaryFocus?.unfocus();
    }
    setState(() => tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.company;
    // Switching company or language starts every tab fresh: job titles and stage names come from the server in that language.
    Key key(String tab) => ValueKey('$tab-${c.id}-${lang.lang.name}');
    return TabShell(
      floatingActionButton: tab == 0 && c.canManageJobs
          ? SizedBox(
              height: 48,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF2864F0), Color(0xFF153DB8)],
                  ),
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: const [BoxShadow(color: Color(0x402047C7), blurRadius: 16, offset: Offset(0, 6))],
                ),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    shadowColor: Colors.transparent,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.22))),
                  ),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(t('Post job'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreateJobScreen(company: c))),
                ),
              ),
            )
          : null,
      tabs: tabs,
      tab: tab,
      onChanged: (i) => setState(() => tab = i),
      pages: [
        EmployerHome(key: key('home'), company: c, goTab: go),
        ApplicantList(key: key('applicants'), company: c),
        InterviewsTab(key: key('interviews'), company: c),
        JobsTab(key: key('jobs'), company: c),
        EmployerAccount(company: c),
      ],
    );
  }
}
