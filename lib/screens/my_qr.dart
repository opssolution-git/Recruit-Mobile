import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../app_state.dart';
import '../i18n.dart';
import '../qr.dart';
import '../theme.dart';
import '../widgets.dart';

/// The person's contact details as a QR code. It is made on the phone and only shows what is written under it.
/// It never signs anyone in.
class MyQrScreen extends StatefulWidget {
  const MyQrScreen({super.key});
  @override
  State<MyQrScreen> createState() => _MyQrScreenState();
}

class _MyQrScreenState extends State<MyQrScreen> {
  final _card = GlobalKey();
  bool busy = false;

  Future<void> _share(BuildContext button) async {
    if (busy) return;
    setState(() => busy = true);
    await guard(context, () async {
      final box = button.findRenderObject() as RenderBox?;
      final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
      final png = await _picture();
      const name = 'my-qr-code.png';
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(png, name: name, mimeType: 'image/png')],
          fileNameOverrides: const [name],
          sharePositionOrigin: origin,
        ),
      );
    });
    if (mounted) setState(() => busy = false);
  }

  /// The card on the same blue background as the page.
  Future<Uint8List> _picture() async {
    const scale = 3.0, margin = 24.0;
    final boundary = _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final size = Size(boundary.size.width + margin * 2, boundary.size.height + margin * 2);
    final card = await boundary.toImage(pixelRatio: scale);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    const _BackdropPainter().paint(canvas, size);
    canvas
      ..scale(1 / scale)
      ..drawImage(card, const Offset(margin * scale, margin * scale), Paint());
    final picture = recorder.endRecording();
    final image = await picture.toImage((size.width * scale).ceil(), (size.height * scale).ceil());
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    card.dispose();
    picture.dispose();
    image.dispose();
    return png!.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final me = st.me;
    final company = st.isEmployer ? st.company?.name : null;
    return Scaffold(
      backgroundColor: XC.primaryDark,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        centerTitle: true,
        title: Text(t('My QR code'), style: tH2.copyWith(color: Colors.white)),
      ),
      body: CustomPaint(
        painter: const _BackdropPainter(),
        child: SizedBox.expand(
          child: me == null
              ? null
              : SafeArea(
                  bottom: false,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                    children: [
                      RepaintBoundary(
                        key: _card,
                        child: _ContactCard(me: me, company: company),
                      ),
                      const SizedBox(height: 22),
                      Builder(
                        builder: (button) => PrimaryButton(
                          label: t('Save or share image'),
                          icon: Icons.ios_share_rounded,
                          color: Colors.white,
                          foreground: XC.primaryDark,
                          busy: busy,
                          onPressed: () => _share(button),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// White card with the photo standing half out of its top edge.
class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.me, this.company});
  final Me me;
  final String? company;

  static const _photo = 84.0;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.topCenter,
    children: [
      Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: _photo / 2),
        padding: const EdgeInsets.fromLTRB(24, _photo / 2 + 12, 24, 24),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
        child: Column(
          children: [
            Text(
              me.displayName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: tH2.copyWith(fontSize: 20, color: XC.ink),
            ),
            const SizedBox(height: 2),
            for (final line in [?company, ?me.phone, me.email])
              if (line.isNotEmpty) Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: tSmall.copyWith(fontSize: 13)),
            const SizedBox(height: 18),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 270),
              child: AspectRatio(
                aspectRatio: 1,
                child: _LogoQr(
                  data: contactCard(name: me.displayName, phone: me.phone, email: me.email, company: company),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(t('Anyone who scans this can save the contact details shown here.'), textAlign: TextAlign.center, style: tSub),
          ],
        ),
      ),
      Container(
        padding: const EdgeInsets.all(4),
        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        child: const MyAvatar(size: _photo - 8, border: 0),
      ),
    ],
  );
}

/// The code with the OPS logo in the middle. The logo hides about 5% of the squares;
/// error correction Q can restore up to 25%, so keep the logo small and the level at Q or H.
class _LogoQr extends StatelessWidget {
  const _LogoQr({required this.data});
  final String data;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final side = box.maxWidth;
      return Stack(
        alignment: Alignment.center,
        children: [
          QrImageView(
            data: data,
            padding: EdgeInsets.zero,
            errorCorrectionLevel: QrErrorCorrectLevel.Q,
            eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: XC.navy),
            dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: XC.navy),
            semanticsLabel: t('My QR code'),
          ),
          Container(
            width: side * 0.32,
            height: side * 0.15,
            padding: EdgeInsets.all(side * 0.018),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(side * 0.03)),
            child: Image.asset('assets/images/ops-logo.png', fit: BoxFit.contain, excludeFromSemantics: true),
          ),
        ],
      );
    },
  );
}

/// Blue background with large, faint tiles shaped like the ones in the OPS logo.
class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(area)
      ..drawRect(
        area,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [XC.navy, XC.primaryDark, Color(0xFF1E9BE0)],
            stops: [0, 0.55, 1],
          ).createShader(area),
      );
    final w = size.width, h = size.height;
    void tile(double x, double y, double side, double opacity) {
      canvas
        ..save()
        ..translate(x, y)
        ..skew(-0.27, 0)
        ..drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, side, side), Radius.circular(side * 0.08)),
          Paint()..color = Colors.white.withValues(alpha: opacity),
        )
        ..restore();
    }

    tile(w * 0.72, h * 0.03, w * 0.42, 0.07);
    tile(w * 0.50, h * 0.12, w * 0.18, 0.05);
    tile(w * 0.02, h * 0.74, w * 0.46, 0.06);
    tile(w * 0.52, h * 0.80, w * 0.22, 0.08);
    tile(w * 0.46, h * 0.80 + w * 0.26, w * 0.44, 0.05);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) => false;
}
