import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/state.dart';
import '../../core/analysis.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import 'report_sheet.dart';

export 'report_sheet.dart' show ReportSheet;

/// Sheet geometry: A4 proportions, exported at 2480×3508 px (A4 at 300 dpi)
/// so text stays sharp when zoomed or printed. The sheet is all vectors.
const _sheetW = ReportSheet.width;
const _exportWidthPx = 2480.0;

class ShareScreen extends ConsumerStatefulWidget {
  const ShareScreen({super.key, required this.report});
  final BodyReport report;

  @override
  ConsumerState<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends ConsumerState<ShareScreen> {
  final _key = GlobalKey();
  final _zoom = TransformationController();
  TapDownDetails? _doubleTap;
  bool _busy = false;

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  /// Double tap toggles between fit-to-screen and 3× around the tapped point.
  void _toggleZoom() {
    if (_zoom.value.getMaxScaleOnAxis() > 1.01) {
      _zoom.value = Matrix4.identity();
      return;
    }
    final p = _doubleTap?.localPosition ?? Offset.zero;
    const s = 3.0;
    _zoom.value = Matrix4.identity()
      ..translateByDouble(-p.dx * (s - 1), -p.dy * (s - 1), 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final boundary = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: _exportWidthPx / _sheetW);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      final dir = await getTemporaryDirectory();
      final t = widget.report.measurement.takenAt;
      final file = File('${dir.path}/informe_${t.year}${t.month.toString().padLeft(2, '0')}${t.day.toString().padLeft(2, '0')}.png');
      await file.writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          subject: 'Informe de composición corporal',
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Measurements with composition up to this one, oldest first (max 8).
  List<BodyReport> _history() {
    final r = widget.report;
    final id = r.profile.id;
    final all = id == null ? const <BodyReport>[] : (ref.watch(reportsProvider(id)).value ?? const <BodyReport>[]);
    final upTo = all.where((x) => x.hasComposition && !x.measurement.takenAt.isAfter(r.measurement.takenAt)).take(8).toList().reversed.toList();
    if (upTo.isEmpty || upTo.last.measurement.takenAt != r.measurement.takenAt) upTo.add(r);
    return upTo.length > 8 ? upTo.sublist(upTo.length - 8) : upTo;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final history = _history();
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(Space.l),
              child: Row(
                children: [
                  RoundIconButton(icon: Icons.close_rounded, label: 'Cerrar', onPressed: () => Navigator.of(context).pop()),
                  const SizedBox(width: Space.m),
                  Text('Informe para compartir', style: Type.label),
                ],
              ),
            ),
            Expanded(
              child: GestureDetector(
                onDoubleTapDown: (d) => _doubleTap = d,
                onDoubleTap: _toggleZoom,
                child: InteractiveViewer(
                  transformationController: _zoom,
                  minScale: 1,
                  maxScale: 8,
                  clipBehavior: Clip.hardEdge,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.l),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(Radii.control),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 24)],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(Radii.control),
                          child: FittedBox(
                            child: RepaintBoundary(
                              key: _key,
                              child: Theme(
                                data: buildTheme(Brightness.light),
                                child: Builder(
                                  builder: (context) => ReportSheet(report: widget.report, history: history),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, 0),
              child: Text('Pellizca o toca dos veces para ampliar', style: Type.caption.copyWith(color: c.textTertiary)),
            ),
            Padding(
              padding: const EdgeInsets.all(Space.l),
              child: SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  label: _busy ? 'Generando…' : 'Compartir imagen',
                  icon: Icon(Icons.ios_share_rounded, color: c.onPrimaryButton),
                  onPressed: _busy ? null : _share,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
