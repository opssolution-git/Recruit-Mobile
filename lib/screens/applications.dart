import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../app_state.dart';
import '../candidate.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'my_profile.dart';

/// "My applications": every job applied to, where it stands, interviews and offers.
class ApplicationsScreen extends StatefulWidget {
  const ApplicationsScreen({super.key});
  @override
  State<ApplicationsScreen> createState() => _ApplicationsScreenState();
}

class _ApplicationsScreenState extends State<ApplicationsScreen> {
  List<Application>? list;
  List<AiInterview> interviews = const [];
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final api = context.read<AppState>().api;
      // A problem with interviews must not hide the applications.
      final (l, iv) = await (api.applications(), api.aiInterviews().catchError((_) => interviews)).wait;
      if (mounted) {
        setState(() {
          list = l;
          interviews = iv;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final l = list;
    return Scaffold(
      backgroundColor: XC.bg,
      body: Stack(
        children: [
          if (l == null && error == null)
            const Center(child: CircularProgressIndicator(strokeWidth: 2.4))
          else if (l == null)
            EmptyState(
              icon: Icons.wifi_off_rounded,
              title: t('Couldn’t load your applications'),
              body: error,
              action: OutlinedButton(onPressed: _load, child: Text(t('Try again'))),
            )
          else if (l.isEmpty && interviews.isEmpty)
            EmptyState(icon: Icons.assignment_outlined, title: t('No applications yet'), body: t('Jobs you apply for will show here.'))
          else
            RefreshIndicator(
              onRefresh: _load,
              edgeOffset: top + 60,
              child: ListView.separated(
                padding: EdgeInsets.fromLTRB(16, top + 72, 16, 40),
                itemCount: interviews.length + l.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) =>
                    i < interviews.length ? _AiInterviewCard(interviews[i]) : _AppCard(app: l[i - interviews.length], onChanged: _load),
              ),
            ),
          // Soft fade under the floating header so content never shows through the title.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: top + 76,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [XC.bg, XC.bg.withValues(alpha: 0.94), XC.bg.withValues(alpha: 0)],
                    stops: const [0, 0.75, 1],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            top: top + 8,
            right: 16,
            child: LiquidGlassLayer(
              settings: LiquidGlassSettings.ios27RegularLight(),
              child: Row(
                children: [
                  LightGlassButton(icon: Icons.arrow_back_ios_new_rounded, tooltip: t('Back'), onTap: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 12),
                  Text(t('My applications'), style: tH2),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const _steps = ['received', 'in_review', 'interview', 'offer', 'hired'];
const _statusLabel = {
  'received': 'Applied',
  'in_review': 'In review',
  'interview': 'Interview',
  'offer': 'Offer',
  'hired': 'Hired',
  'not_selected': 'Not selected',
  'withdrawn': 'Withdrawn',
};

const _aiStatusLabel = {'invited': 'Invited', 'in_progress': 'In progress', 'completed': 'Completed', 'expired': 'Expired'};

/// An AI interview to do. It only runs on a computer, so an open one offers its link to send there.
class _AiInterviewCard extends StatelessWidget {
  const _AiInterviewCard(this.iv);
  final AiInterview iv;
  @override
  Widget build(BuildContext context) => PCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.mic_none_rounded, color: XC.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('AI interview'), style: tSmall),
                  Text(iv.jobTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(iv.companyName, style: tSub),
                ],
              ),
            ),
            Tag(t(_aiStatusLabel[iv.status] ?? iv.status), fg: iv.open ? XC.orange : XC.ink2, bg: iv.open ? XC.orangeSoft : XC.bg),
          ],
        ),
        if (iv.open) ...[
          const SizedBox(height: 10),
          if (iv.dueAt != null) Text(t('Complete by {date}', {'date': formatDate(iv.dueAt!)}), style: tSmall),
          Text(t('Do this interview on a computer with a microphone.'), style: tSub),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => SharePlus.instance.share(ShareParams(text: iv.url)),
              icon: const Icon(Icons.ios_share_rounded, size: 18),
              label: Text(t('Send the link')),
            ),
          ),
        ],
      ],
    ),
  );
}

class _AppCard extends StatelessWidget {
  const _AppCard({required this.app, required this.onChanged});
  final Application app;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final closed = app.status == 'not_selected' || app.status == 'withdrawn';
    final hired = app.status == 'hired';
    final color = closed ? XC.ink2 : (hired ? XC.green : kSky);
    // Only offers the candidate has actually received.
    final offer = app.offers.where((o) => const {'sent', 'accepted', 'declined'}.contains(o.status)).firstOrNull;
    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CompanyLogo(
                company: Company(name: app.companyName, slug: '', logoUrl: absUrl(app.companyLogo)),
                size: 46,
                badge: false,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      app.jobTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    Text(app.companyName, maxLines: 1, overflow: TextOverflow.ellipsis, style: tSub),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Tag(t(_statusLabel[app.status] ?? app.status), fg: color, bg: color.withValues(alpha: 0.1)),
            ],
          ),
          const SizedBox(height: 14),
          // Where the application stands.
          if (!closed)
            Row(
              children: [
                for (var i = 0; i < _steps.length; i++)
                  Expanded(
                    child: Container(
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(color: i <= _steps.indexOf(app.status) ? color : XC.line, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          if (app.appliedAt != null)
            Row(
              children: [
                const Icon(Icons.schedule_rounded, size: 15, color: XC.ink2),
                const SizedBox(width: 6),
                Text(t('Applied {date}', {'date': formatDate(app.appliedAt!)}), style: tSmall),
              ],
            ),
          if (app.location != null && app.location!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(Icons.place_outlined, size: 15, color: XC.ink2),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(app.location!, maxLines: 2, overflow: TextOverflow.ellipsis, style: tSmall),
                ),
              ],
            ),
          ],
          for (final iv in app.interviews) _Interview(iv),
          if (offer != null) ...[const SizedBox(height: 12), _OfferCard(offer: offer, onChanged: onChanged)],
          if (!closed && !hired && offer == null) ...[
            const Padding(
              padding: EdgeInsets.only(top: 12, bottom: 4),
              child: Divider(height: 1, color: XC.line),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.undo_rounded, size: 17, color: XC.red),
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () async {
                  if (await confirm(context, t('Withdraw this application?'), t('Withdraw')) != true || !context.mounted) return;
                  try {
                    await context.read<AppState>().api.withdraw(app.id);
                    onChanged();
                  } catch (e) {
                    if (context.mounted) toast(context, '$e');
                  }
                },
                label: Text(
                  t('Withdraw'),
                  style: const TextStyle(color: XC.red, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Interview extends StatelessWidget {
  const _Interview(this.iv);
  final Map<String, dynamic> iv;
  @override
  Widget build(BuildContext context) {
    final at = DateTime.tryParse('${iv['scheduledAt']}')?.toLocal();
    final url = iv['meetingUrl'] as String?;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: XC.primarySoft, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          const Icon(Icons.event_rounded, color: XC.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('Interview'),
                  style: const TextStyle(fontWeight: FontWeight.w700, color: XC.primary),
                ),
                if (at != null)
                  Text('${formatDate(at)} · ${'${at.hour}'.padLeft(2, '0')}:${'${at.minute}'.padLeft(2, '0')}', style: const TextStyle(fontSize: 14)),
                if (iv['location'] != null) Text('${iv['location']}', style: tSmall),
              ],
            ),
          ),
          if (url != null) TextButton(onPressed: () => openUrl(context, url), child: Text(t('Join'))),
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.offer, required this.onChanged});
  final Offer offer;
  final VoidCallback onChanged;

  Future<void> _answer(BuildContext context, String answer) async {
    final accept = answer == 'accepted';
    if (await confirm(context, accept ? t('Accept this offer?') : t('Decline this offer?'), accept ? t('Accept') : t('Decline')) != true || !context.mounted) {
      return;
    }
    try {
      await context.read<AppState>().api.respondToOffer(offer.id, answer);
      onChanged();
    } catch (e) {
      if (context.mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiting = offer.status == 'sent';
    final accepted = offer.status == 'accepted';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                t('YOU HAVE AN OFFER'),
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: XC.green, letterSpacing: 0.6),
              ),
              const Spacer(),
              if (!waiting) Tag(t(accepted ? 'Accepted' : 'Declined'), fg: accepted ? XC.green : XC.ink2, bg: Colors.white),
            ],
          ),
          const SizedBox(height: 4),
          Text(offer.positionTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Row(
            children: [
              if (offer.salary != null)
                Expanded(
                  child: _Fact(
                    Icons.payments_outlined,
                    t('Monthly salary'),
                    '${offer.currency == 'USD' ? 'US\$' : '${offer.currency} '}${formatMoney(offer.salary!)}',
                  ),
                ),
              if (offer.startDate != null) ...[
                const SizedBox(width: 8),
                Expanded(child: _Fact(Icons.event_outlined, t('Start date'), formatMonth(offer.startDate!))),
              ],
            ],
          ),
          if (offer.letterBody.isNotEmpty)
            TextButton.icon(
              onPressed: () => showAppSheet<void>(
                context,
                builder: (c) => SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t('Offer letter'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      SelectableText(offer.letterBody, style: const TextStyle(fontSize: 14.5, height: 1.6)),
                    ],
                  ),
                ),
              ),
              icon: const Icon(Icons.description_outlined, size: 18),
              label: Text(t('Read the offer letter')),
            ),
          if (waiting)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _answer(context, 'declined'),
                    style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                    child: Text(t('Decline')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PrimaryButton(label: t('Accept'), color: XC.green, onPressed: () => _answer(context, 'accepted')),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.label, this.value);
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
    child: Row(
      children: [
        Icon(icon, size: 20, color: XC.green),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: tSmall),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ],
    ),
  );
}
