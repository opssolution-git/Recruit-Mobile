import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../notifications.dart';
import '../screens/notifications.dart';
import '../screens/profile.dart';
import '../screens/scan.dart';
import '../screens/security.dart';
import '../theme.dart';
import '../widgets.dart';
import 'approvals.dart';
import 'employer_api.dart';

/// Account tab: who is signed in, the company on screen, settings and sign out.
class EmployerAccount extends StatelessWidget {
  const EmployerAccount({super.key, required this.company});
  final EmployerCompany company;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final me = st.me;
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 130),
      children: [
        Text(t('Your account'), style: tTitle),
        const SizedBox(height: 16),
        MenuCard(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              const MyAvatar(size: 60),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      me?.displayName ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: XC.ink),
                    ),
                    Text(me?.email ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: tSmall),
                    const SizedBox(height: 6),
                    Tag(company.roleLabel, fg: XC.primaryDark, bg: XC.primarySoft),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        MenuCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              MenuRow(
                Icons.apartment_rounded,
                company.name,
                (st.companies?.length ?? 0) > 1 ? t('Switch company') : t('Your company'),
                onTap: (st.companies?.length ?? 0) > 1 ? () => showCompanyPicker(context) : () => openUrl(context, '$apiBase/companies/${company.slug}'),
              ),
              if (company.canApprove) MenuRow(Icons.fact_check_outlined, t('Approvals'), null, onTap: () => open(ApprovalsScreen(company: company))),
              ValueListenableBuilder<int>(
                valueListenable: unreadNotifications,
                builder: (_, unread, _) => MenuRow(
                  Icons.notifications_none_rounded,
                  t('Notifications'),
                  unread > 0 ? t('{n} unread', {'n': unread}) : null,
                  onTap: () => open(const NotificationsScreen()),
                ),
              ),
              MenuRow(Icons.qr_code_scanner_rounded, t('Scan QR code'), t('Sign in on the website'), onTap: () => open(const ScanScreen())),
              MenuRow(Icons.shield_outlined, t('Account and security'), null, onTap: () => open(const SecurityScreen())),
              MenuRow(Icons.language_rounded, t('Language'), lang.lang.label, onTap: () => showLanguagePicker(context)),
              MenuRow(
                Icons.public_rounded,
                t('Open the website'),
                t('Post jobs, reports, team and company settings'),
                onTap: () => openUrl(context, '$apiBase/dashboard'),
              ),
              MenuRow(Icons.info_outline_rounded, t('About OPS Talent'), null, onTap: () => showAbout(context), last: true),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SignOutButton(onTap: () => confirmSignOut(context, st)),
        const SizedBox(height: 10),
        const PoweredBy(),
      ],
    );
  }
}

/// Choose which company to work in.
Future<void> showCompanyPicker(BuildContext context) {
  final st = context.read<AppState>();
  return showAppSheet<void>(
    context,
    builder: (c) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(t('Switch company'), textAlign: TextAlign.center, style: tH2),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.5),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final company in st.companies ?? const <EmployerCompany>[])
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: CompanyLogo(company: company.brand, size: 42),
                  title: Text(company.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(company.roleLabel, style: tSmall),
                  trailing: company.id == st.company?.id ? const Icon(Icons.check_circle_rounded, color: XC.primary) : null,
                  onTap: () {
                    Navigator.pop(c);
                    st.switchCompany(company);
                  },
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
