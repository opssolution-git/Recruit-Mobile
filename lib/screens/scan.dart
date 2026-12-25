import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../i18n.dart';
import '../qr.dart';
import '../scan_sound.dart';
import '../theme.dart';
import '../widgets.dart';
import 'my_qr.dart';
import 'qr_confirm.dart';

/// Full-screen QR scanner: website sign-in codes and other people's "My QR code".
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode]);

  /// A code is being handled, or another page is open: ignore what the camera sees.
  bool _paused = false;
  String? _refused;
  DateTime _refusedAt = DateTime(0);

  @override
  void initState() {
    super.initState();
    unawaited(ScanSound.prepare());
  }

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _detected(BarcodeCapture capture) {
    if (_paused || !mounted) return;
    final values = [for (final b in capture.barcodes) ?b.rawValue];
    if (values.isNotEmpty) _open(values);
  }

  Future<void> _open(List<String> values) async {
    final code = values.map(readCode).nonNulls.firstOrNull;
    switch (code) {
      case LoginCode():
        _paused = true;
        HapticFeedback.mediumImpact();
        unawaited(ScanSound.play());
        // Replaces this page, so the camera is off while the person confirms.
        unawaited(Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => QrConfirmScreen(token: code.token))));
      case ContactCode():
        _paused = true;
        HapticFeedback.mediumImpact();
        unawaited(ScanSound.play());
        await showAppSheet<void>(context, builder: (_) => _ContactSheet(contact: code));
        _paused = false;
      case null:
        // The camera reports the same code many times a second: say it once in a while.
        final now = DateTime.now();
        if (values.first == _refused && now.difference(_refusedAt).inSeconds < 4) return;
        _refused = values.first;
        _refusedAt = now;
        toast(context, t('This is not a sign-in code. Scan the QR code on our website’s sign-in page.'));
    }
  }

  Future<void> _fromPhotos() async {
    if (_paused) return;
    _paused = true;
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final found = await _camera.analyzeImage(file.path, formats: const [BarcodeFormat.qrCode]);
      if (!mounted) return;
      final values = [for (final b in found?.barcodes ?? const <Barcode>[]) ?b.rawValue];
      if (values.isEmpty) {
        toast(context, t('No QR code found in this photo.'));
      } else {
        _refused = null;
        await _open(values);
      }
    } catch (_) {
      if (mounted) toast(context, t('Couldn’t read this photo.'));
    } finally {
      // After a sign-in code this page is closing, and must not read another one.
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) _paused = false;
    }
  }

  Future<void> _myCode() async {
    _paused = true;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyQrScreen()));
    _paused = false;
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _camera,
            onDetect: _detected,
            placeholderBuilder: (_) => const ColoredBox(color: Colors.black),
            errorBuilder: (_, error) => _CameraProblem(error: error, onRetry: _camera.start),
          ),
          // Darker at the top and bottom, so white text is readable over any picture.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x66000000), Color(0x00000000), Color(0x00000000), Color(0xB3000000)],
                  stops: [0, 0.2, 0.6, 1],
                ),
              ),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: _camera,
            builder: (_, state, _) => state.isRunning ? const IgnorePointer(child: ScanLine()) : const SizedBox.shrink(),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _RoundButton(
                        icon: Icons.arrow_back_ios_new_rounded,
                        label: t('Back'),
                        color: Colors.white,
                        iconColor: XC.ink,
                        onTap: () => Navigator.maybePop(context),
                      ),
                      ValueListenableBuilder(
                        valueListenable: _camera,
                        builder: (_, state, _) => state.torchState == TorchState.unavailable || !state.isRunning
                            ? const SizedBox.shrink()
                            : _RoundButton(
                                icon: state.torchState == TorchState.on ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                                label: t('Flashlight'),
                                onTap: _camera.toggleTorch,
                              ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    t('Scan the QR code on the website to sign in'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.4),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(child: _myCodeButton()),
                      const SizedBox(width: 14),
                      _RoundButton(icon: Icons.photo_outlined, label: t('Choose from photos'), size: 64, onTap: _fromPhotos),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _myCodeButton() => Material(
    color: const Color(0x8C3A3F47),
    borderRadius: BorderRadius.circular(32),
    child: InkWell(
      borderRadius: BorderRadius.circular(32),
      onTap: _myCode,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.qr_code_rounded, color: Colors.white, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('My QR code'),
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  Text(t('Share your contact details'), style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = 44,
    this.color = const Color(0x8C3A3F47),
    this.iconColor = Colors.white,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double size;
  final Color color, iconColor;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Material(
      color: color,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: iconColor, size: size * 0.42),
        ),
      ),
    ),
  );
}

/// The glowing line that moves down the camera picture.
class ScanLine extends StatefulWidget {
  const ScanLine({super.key});
  @override
  State<ScanLine> createState() => _ScanLineState();
}

class _ScanLineState extends State<ScanLine> with SingleTickerProviderStateMixin {
  late final _move = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _move,
    builder: (_, child) {
      final v = _move.value;
      // Fades in at the top and out at the bottom.
      final opacity = (v < 0.15 ? v / 0.15 : (1 - v) / 0.25).clamp(0.0, 1.0);
      return Align(
        alignment: Alignment(0, -0.65 + 1.0 * Curves.easeInOut.transform(v)),
        child: Opacity(opacity: opacity, child: child),
      );
    },
    child: Container(
      height: 72,
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.bottomCenter,
          radius: 2.6,
          colors: [Color(0xCC5B9BFF), Color(0x005B9BFF)],
        ),
      ),
    ),
  );
}

/// Shown instead of the camera picture when it cannot start.
class _CameraProblem extends StatelessWidget {
  const _CameraProblem({required this.error, required this.onRetry});
  final MobileScannerException error;
  final Future<void> Function() onRetry;
  @override
  Widget build(BuildContext context) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    final iosSettings = denied && defaultTargetPlatform == TargetPlatform.iOS;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(36, 0, 36, 120),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_outlined, color: Colors.white, size: 44),
              const SizedBox(height: 14),
              Text(
                denied
                    ? t('Allow the camera for OPS Talent in your phone’s settings, or choose a photo of the QR code.')
                    : t('The camera could not start. You can choose a photo of the QR code instead.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.5),
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: () => iosSettings ? openUrl(context, 'app-settings:') : onRetry(),
                child: Text(
                  iosSettings ? t('Open settings') : t('Try again'),
                  style: const TextStyle(color: Color(0xFF8DB8FF), fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Someone else's "My QR code": call or email them.
class _ContactSheet extends StatelessWidget {
  const _ContactSheet({required this.contact});
  final ContactCode contact;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(contact.name, textAlign: TextAlign.center, style: tTitle),
      if (contact.company != null) Text(contact.company!, textAlign: TextAlign.center, style: tSub),
      const SizedBox(height: 14),
      if (contact.phone != null)
        ListTile(
          leading: const Icon(Icons.call_outlined, color: XC.primary),
          title: Text(contact.phone!),
          onTap: () => openUrl(context, Uri(scheme: 'tel', path: contact.phone!.replaceAll(RegExp(r'[^0-9+]'), '')).toString()),
        ),
      if (contact.email != null)
        ListTile(
          leading: const Icon(Icons.mail_outline_rounded, color: XC.primary),
          title: Text(contact.email!),
          onTap: () => openUrl(context, Uri(scheme: 'mailto', path: contact.email).toString()),
        ),
    ],
  );
}
