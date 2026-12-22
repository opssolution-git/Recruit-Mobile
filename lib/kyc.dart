import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kyc_flow/kyc_flow.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'i18n.dart';
import 'live_notifications.dart';
import 'notifications.dart';
import 'theme.dart';
import 'widgets.dart';

/// Where the candidate's identity verification (OPS KYC) stands, as our server tells it.
class CandidateKyc {
  CandidateKyc({required this.configured, required this.status, this.sandbox = false, this.canStart = false});

  /// False when the server has no KYC, or OPS switched it off: the card is hidden.
  final bool configured;

  /// not_started, pending, verified, manual_review, rejected, expired or technical_error.
  final String status;
  final bool sandbox, canStart;

  factory CandidateKyc.fromJson(Map<String, dynamic> j) => CandidateKyc(
    configured: j['configured'] == true,
    status: '${j['status'] ?? 'not_started'}',
    sandbox: j['sandbox'] == true,
    canStart: j['canStart'] == true,
  );

  String get label => switch (status) {
    'pending' => t('In progress'),
    'verified' => t('Verified'),
    'manual_review' => t('Under review'),
    'expired' => t('Expired'),
    'technical_error' => t('Could not finish'),
    _ => t('Not verified'),
  };

  String get help => switch (status) {
    'pending' => t('Some steps are not finished yet. Tap the button to continue.'),
    'verified' => t('Your identity is verified.'),
    'manual_review' => t('A reviewer is checking your verification. We will update this when it is done.'),
    'rejected' => t('We could not verify your identity. Check your ID card is valid and readable, then try again.'),
    'expired' => t('The verification link expired before it was finished.'),
    'technical_error' => t('Something went wrong during verification. Please try again.'),
    _ => t('Verify your identity once with your ID card and a quick selfie. Employers see only that you are verified, never your documents.'),
  };

  Color get color => switch (status) {
    'verified' => XC.green,
    'pending' => XC.primary,
    'manual_review' => XC.orange,
    'rejected' || 'technical_error' => XC.red,
    _ => XC.ink2,
  };
}

/// Opens the KYC screens (ID card, selfie, face check) in the app; see [startKycFlow].
typedef KycScreens = Future<KycFlowOutcome> Function(BuildContext context, {required Uri link, String locale, Future<Uri?> Function()? renewLink});

/// Opens KYC's page in the phone's own secure browser, for a verification the app's screens cannot do.
Future<bool> openKycPage(Uri page) => launchUrl(page, mode: LaunchMode.inAppBrowserView).catchError((_) => false);

/// Closes that page. Only iOS allows it; on Android the person closes it.
Future<void> closeKycPage() async {
  try {
    if (await supportsCloseForLaunchMode(LaunchMode.inAppBrowserView)) await closeInAppWebView();
  } catch (_) {}
}

/// "Identity verification" on the candidate's profile. The app holds no KYC key and never decides the result: our
/// server gives a link that works for a short time and, after KYC tells it, the status.
class KycCard extends StatefulWidget {
  const KycCard({super.key, required this.api, this.screens = startKycFlow, this.open = openKycPage, this.close = closeKycPage});
  final Api api;
  final KycScreens screens;
  final Future<bool> Function(Uri page) open;
  final Future<void> Function() close;
  @override
  State<KycCard> createState() => _KycCardState();
}

class _KycCardState extends State<KycCard> with WidgetsBindingObserver {
  /// After the photos are sent, or while the page is open, ask for news this often, for as long as a link can last.
  static const _every = Duration(seconds: 4);
  static const _limit = 150;

  CandidateKyc? kyc;
  bool opening = false;

  /// Everything was sent, and the server has no answer yet.
  bool checking = false;
  bool _loading = false;
  Timer? _poll;
  StreamSubscription<List<AppNotification>>? _live;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The result arrived while the app is open: show it here too.
    _live = LiveNotifications.instance.items.listen((items) {
      if (items.any((n) => n.kind.startsWith('cand.kyc_'))) _load();
    });
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _live?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final next = await widget.api.candidateKyc();
      if (!mounted) return;
      setState(() {
        kyc = next;
        if (next.status != 'pending') checking = false;
      });
      if (next.status != 'pending' && _poll != null) {
        _poll!.cancel();
        _poll = null;
        await widget.close();
      }
    } catch (_) {
      // Keep what is shown; the next check catches up.
    } finally {
      _loading = false;
    }
  }

  Future<void> _start() async {
    if (opening) return;
    setState(() => opening = true);
    await guard(context, () async {
      final locale = lang.lang == Lang.km ? 'km' : 'en';
      Future<Uri?> link() async => Uri.tryParse(await widget.api.startKyc(locale));
      final page = await link();
      if (!mounted) return;
      if (page == null || page.scheme != 'https') {
        toast(context, t('Couldn’t open the link.'));
        return;
      }
      final outcome = await widget.screens(context, link: page, locale: locale, renewLink: link);
      if (!mounted) return;
      if (outcome == KycFlowOutcome.unsupported) {
        final opened = await widget.open(page);
        if (!mounted) return;
        if (!opened) {
          toast(context, t('Couldn’t open the link.'));
          return;
        }
      } else {
        setState(() => checking = outcome == KycFlowOutcome.submitted);
        await _load();
        if (!checking) return;
      }
      _watch();
    });
    if (mounted) setState(() => opening = false);
  }

  void _watch() {
    _poll?.cancel();
    _poll = Timer.periodic(_every, (timer) {
      if (timer.tick > _limit) {
        timer.cancel();
        _poll = null;
        setState(() => checking = false);
      } else {
        _load();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = kyc;
    if (k == null || !k.configured) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: XC.card,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: const Color(0xFF1E3A8A).withValues(alpha: 0.05), blurRadius: 16, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(k.status == 'verified' ? Icons.verified_rounded : Icons.verified_user_outlined, color: k.color, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t('Identity verification'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: XC.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 6, children: [_Pill(k.label, k.color), if (k.sandbox) _Pill(t('Test mode'), XC.orange)]),
          const SizedBox(height: 10),
          Text(checking ? t('Your photos were sent. We are checking them now, usually in under a minute.') : k.help, style: tSub),
          if (k.canStart && !checking && k.status != 'verified' && (k.status != 'manual_review' || k.sandbox)) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: PrimaryButton(
                label: switch (k.status) {
                  'not_started' => t('Verify identity'),
                  'pending' => t('Continue verification'),
                  _ => t('Try again'),
                },
                busy: opening,
                onPressed: _start,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, this.color);
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
    child: Text(
      text,
      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color),
    ),
  );
}
