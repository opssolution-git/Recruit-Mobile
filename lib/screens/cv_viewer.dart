import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../app_state.dart';
import '../candidate.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';

/// Shows a CV: PDF pages or the image, zoomable. The candidate's own by default;
/// employers pass [load] to read an applicant's.
/// Word files can't be drawn here, so they open in another app via the share sheet.
class CvViewer extends StatefulWidget {
  const CvViewer({super.key, required this.file, this.load});
  final CvFile file;
  final Future<Uint8List> Function()? load;

  static Future<void> open(BuildContext context, CvFile file, {Future<Uint8List> Function()? load}) =>
      Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => CvViewer(file: file, load: load)));

  @override
  State<CvViewer> createState() => _CvViewerState();
}

class _CvViewerState extends State<CvViewer> {
  Uint8List? bytes;
  PdfControllerPinch? pdf;
  String? error;
  int page = 1, pages = 0;

  bool get _isPdf => widget.file.mimeType == 'application/pdf';
  bool get _isImage => widget.file.mimeType.startsWith('image/');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => error = null);
    try {
      final b = await (widget.load?.call() ?? context.read<AppState>().api.cvBytes(widget.file.id));
      if (!mounted) return;
      setState(() {
        bytes = b;
        if (_isPdf) pdf = PdfControllerPinch(document: PdfDocument.openData(b));
      });
    } on ApiException catch (e) {
      // 404: the file is gone, or this server doesn't offer CV preview yet.
      if (mounted) setState(() => error = e.status == 404 ? t('This CV can’t be opened right now. Please try again later.') : e.message);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  /// Hand the file to iOS / Android: save to Files, open in Word, send, print...
  Future<void> _share() async {
    final b = bytes;
    if (b == null) return;
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(b, name: widget.file.fileName, mimeType: widget.file.mimeType)],
        fileNameOverrides: [widget.file.fileName.replaceAll(RegExp(r'[/\\]'), '_')],
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  @override
  void dispose() {
    pdf?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFE9EEF5),
    appBar: AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      leading: IconButton(tooltip: t('Close'), icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.of(context).pop()),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.file.fileName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          if (pages > 1) Text(t('Page {n} of {total}', {'n': page, 'total': pages}), style: tSmall),
        ],
      ),
      actions: [IconButton(tooltip: t('Share'), icon: const Icon(Icons.ios_share_rounded), onPressed: bytes == null ? null : _share)],
    ),
    body: _body(),
  );

  Widget _body() {
    if (error != null) {
      return EmptyState(
        icon: Icons.description_outlined,
        title: t('Couldn’t open this CV'),
        body: error,
        action: OutlinedButton(onPressed: _load, child: Text(t('Try again'))),
      );
    }
    final b = bytes;
    if (b == null) return const Center(child: CircularProgressIndicator(strokeWidth: 2.4));
    if (_isPdf) {
      return PdfViewPinch(
        controller: pdf!,
        padding: 12,
        backgroundDecoration: const BoxDecoration(color: Color(0xFFE9EEF5)),
        onDocumentLoaded: (d) => setState(() => pages = d.pagesCount),
        onPageChanged: (p) => setState(() => page = p),
        builders: PdfViewPinchBuilders<DefaultBuilderOptions>(options: const DefaultBuilderOptions(), errorBuilder: (_, _) => _cantShow()),
      );
    }
    if (_isImage) {
      return InteractiveViewer(
        maxScale: 5,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Image.memory(b, errorBuilder: (_, _, _) => _cantShow()),
          ),
        ),
      );
    }
    return _cantShow();
  }

  /// DOCX (or a broken file): explain, and offer to open it elsewhere.
  Widget _cantShow() => EmptyState(
    icon: Icons.description_outlined,
    title: t('No preview for this file'),
    body: t('Open it in another app, like Word or Files.'),
    action: FilledButton.icon(onPressed: _share, icon: const Icon(Icons.ios_share_rounded, size: 18), label: Text(t('Open in…'))),
  );
}
