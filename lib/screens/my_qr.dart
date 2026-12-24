import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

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
      final image = await (_card.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      const name = 'my-qr-code.png';
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(png!.buffer.asUint8List(), name: name, mimeType: 'image/png')],
          fileNameOverrides: const [name],
          sharePositionOrigin: origin,
        ),
      );
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final me = st.me;
    final company = st.isEmployer ? st.company?.name : null;
    return Scaffold(
      backgroundColor: XC.bg,
      appBar: AppBar(backgroundColor: XC.bg, surfaceTintColor: Colors.transparent, centerTitle: true, title: Text(t('My QR code'), style: tH2)),
      body: me == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
              children: [
                RepaintBoundary(
                  key: _card,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(24, 26, 24, 26),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const MyAvatar(size: 54, border: 0),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(me.displayName, maxLines: 2, overflow: TextOverflow.ellipsis, style: tH2),
                                  for (final line in [?company, ?me.phone, me.email])
                                    if (line.isNotEmpty) Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: tSmall),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 270),
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: QrImageView(
                              data: contactCard(name: me.displayName, phone: me.phone, email: me.email, company: company),
                              padding: EdgeInsets.zero,
                              errorCorrectionLevel: QrErrorCorrectLevel.M,
                              eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: XC.ink),
                              dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: XC.ink),
                              semanticsLabel: t('My QR code'),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          t('Anyone who scans this can save the contact details shown here.'),
                          textAlign: TextAlign.center,
                          style: tSub,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Builder(
                  builder: (button) =>
                      PrimaryButton(label: t('Save or share image'), icon: Icons.ios_share_rounded, busy: busy, onPressed: () => _share(button)),
                ),
              ],
            ),
    );
  }
}
