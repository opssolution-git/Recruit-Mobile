import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../qr.dart';
import '../theme.dart';
import '../widgets.dart';
import 'scan.dart';

/// "Sign in on this computer?" after scanning the website's code. Leaving without confirming cancels it.
class QrConfirmScreen extends StatefulWidget {
  const QrConfirmScreen({super.key, required this.token});
  final String token;
  @override
  State<QrConfirmScreen> createState() => _QrConfirmScreenState();
}

class _QrConfirmScreenState extends State<QrConfirmScreen> {
  late final Api api = context.read<AppState>().api;
  QrComputer? computer;
  String? error;

  /// Why the last try did not reach the server; they can tap Sign in again.
  String? notice;
  bool busy = false, done = false;

  /// The website was told yes or no (or can no longer be told).
  bool decided = false;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  static String _message(Object e) => e is ApiException ? e.message : t('Something went wrong. Please try again.');

  Future<void> _scan() async {
    setState(() => error = null);
    try {
      final c = await api.qrScan(widget.token);
      if (!mounted) {
        // Left before the answer came: the website must not keep waiting.
        unawaited(api.qrDecide(widget.token, approve: false).catchError((_) {}));
        return;
      }
      setState(() => computer = c);
    } catch (e) {
      if (mounted) setState(() => error = _message(e));
    }
  }

  Future<void> _approve() async {
    if (busy) return;
    setState(() {
      busy = true;
      notice = null;
    });
    try {
      await api.qrDecide(widget.token, approve: true);
      decided = true;
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      setState(() => done = true);
      await Future<void>.delayed(const Duration(milliseconds: 1400));
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) Navigator.pop(context);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.status == null) {
        // No connection: the code may still be good, so stay here and let them try again.
        setState(() {
          busy = false;
          notice = e.message;
        });
      } else {
        decided = true;
        setState(() => error = e.message);
      }
    }
  }

  void _cancelled() {
    if (decided || computer == null) return;
    decided = true;
    unawaited(api.qrDecide(widget.token, approve: false).catchError((_) {}));
  }

  void _scanAgain() => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const ScanScreen()));

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy || done || error != null,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _cancelled();
    },
    child: Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        leading: busy && error == null ? null : const CloseButton(),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: error != null
              ? _error()
              : computer == null
              ? const Center(child: CircularProgressIndicator())
              : done
              ? _done()
              : _ask(computer!),
        ),
      ),
    ),
  );

  Widget _icon(IconData icon, Color color, Color background) => Container(
    width: 104,
    height: 104,
    decoration: BoxDecoration(color: background, shape: BoxShape.circle),
    child: Icon(icon, size: 50, color: color),
  );

  /// Scrolls when the text is large or the screen is small; the buttons stay at the bottom.
  Widget _page(List<Widget> content, List<Widget> buttons) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: Center(
          child: SingleChildScrollView(child: Column(children: content)),
        ),
      ),
      const SizedBox(height: 16),
      ...buttons,
    ],
  );

  Widget _ask(QrComputer c) {
    final me = context.read<AppState>().me;
    return _page(
      [
        _icon(Icons.computer_rounded, XC.primary, XC.primarySoft),
        const SizedBox(height: 22),
        Text(t('Sign in on the computer?'), textAlign: TextAlign.center, style: tTitle),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          decoration: BoxDecoration(color: XC.bg, borderRadius: BorderRadius.circular(20)),
          child: Column(
            children: [
              if (c.label != null) _Row(t('Computer'), c.label!),
              if (c.ip != null) _Row(t('IP address'), c.ip!),
              if (me != null) _Row(t('Account'), me.email),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          t('Only continue if you opened the sign-in page yourself. If someone sent you this code, tap Cancel.'),
          textAlign: TextAlign.center,
          style: tSub,
        ),
      ],
      [
        if (notice != null) ...[
          Text(notice!, textAlign: TextAlign.center, style: tSub.copyWith(color: XC.red)),
          const SizedBox(height: 12),
        ],
        PrimaryButton(label: t('Sign in'), busy: busy, onPressed: _approve),
        const SizedBox(height: 6),
        SizedBox(
          height: 50,
          child: TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: Text(t('Cancel'), style: const TextStyle(color: XC.ink2, fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ),
      ],
    );
  }

  Widget _done() => _page([
    _icon(Icons.check_rounded, XC.green, const Color(0xFFE8F7EE)),
    const SizedBox(height: 22),
    Text(t('Confirmed'), textAlign: TextAlign.center, style: tTitle),
    const SizedBox(height: 8),
    Text(t('Continue on your computer.'), textAlign: TextAlign.center, style: tSub),
  ], const []);

  Widget _error() => _page(
    [
      _icon(Icons.qr_code_rounded, XC.orange, XC.orangeSoft),
      const SizedBox(height: 22),
      Text(error!, textAlign: TextAlign.center, style: tH2),
    ],
    [PrimaryButton(label: t('Scan again'), icon: Icons.qr_code_scanner_rounded, onPressed: _scanAgain)],
  );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 2, child: Text(label, style: tSub)),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 14, height: 1.4, fontWeight: FontWeight.w600, color: XC.ink),
          ),
        ),
      ],
    ),
  );
}
