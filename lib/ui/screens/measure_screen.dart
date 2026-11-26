import 'dart:async';
import 'dart:math' as math;

import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../app/state.dart';
import '../../core/algorithms/wla37.dart';
import '../../core/analysis.dart';
import '../../core/scale/scale_session.dart';
import '../../data/models.dart';
import '../format.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import 'result_screen.dart';

class MeasureScreen extends ConsumerStatefulWidget {
  const MeasureScreen({super.key});

  @override
  ConsumerState<MeasureScreen> createState() => _MeasureScreenState();
}

class _MeasureScreenState extends ConsumerState<MeasureScreen> {
  ScaleSession? _session;
  StreamSubscription<ScaleEvent>? _sub;
  SessionPhase _phase = SessionPhase.idle;
  Object? _error;
  double? _weight;
  int? _battery;
  int _historySaved = 0;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    setState(() {
      _phase = SessionPhase.idle;
      _error = null;
      _weight = null;
    });
    final granted = await _permissions();
    if (!granted) {
      setState(() {
        _phase = SessionPhase.failed;
        _error = 'Necesito permiso de Bluetooth para hablar con la báscula.';
      });
      return;
    }
    if (!await _ensureBluetoothOn()) {
      setState(() {
        _phase = SessionPhase.failed;
        _error = _bluetoothOff;
      });
      return;
    }
    final profile = ref.read(activeProfileProvider)!;
    final last = (await ref.read(measurementsProvider(profile.id!).future)).cast<StoredMeasurement?>().firstWhere((_) => true, orElse: () => null);
    final session = _session = ScaleSession();
    _sub = session.events.listen((e) => _onEvent(e, profile));
    await session.start(
      ScaleProfile(
        userId: profile.scaleUserId,
        heightCm: profile.heightCm,
        weightKg: last?.weightKg ?? 70,
        age: profile.ageAt(DateTime.now()),
        male: profile.sex == Sex.male,
      ),
    );
  }

  static const _bluetoothOff = 'El Bluetooth está apagado. Actívalo para conectarte a la báscula.';

  /// Asks the system to turn Bluetooth on (Android shows its own dialog).
  Future<bool> _ensureBluetoothOn() async {
    if (await FlutterBluePlus.adapterState.first == BluetoothAdapterState.on) return true;
    if (Platform.isAndroid) {
      try {
        await FlutterBluePlus.turnOn(timeout: 30);
      } catch (_) {
        return false;
      }
    }
    try {
      await FlutterBluePlus.adapterState.where((s) => s == BluetoothAdapterState.on).first.timeout(const Duration(seconds: 8));
      return true;
    } on TimeoutException {
      return false;
    }
  }

  Future<bool> _permissions() async {
    final res = await [Permission.bluetoothScan, Permission.bluetoothConnect, Permission.locationWhenInUse].request();
    return (res[Permission.bluetoothScan]?.isGranted ?? false) && (res[Permission.bluetoothConnect]?.isGranted ?? false) ||
        (res[Permission.locationWhenInUse]?.isGranted ?? false);
  }

  Future<void> _onEvent(ScaleEvent e, Profile profile) async {
    switch (e) {
      case PhaseChanged(:final phase, :final error):
        if (!mounted) return;
        if (phase == SessionPhase.measuringImpedance && _phase != phase) HapticFeedback.lightImpact();
        setState(() {
          _phase = phase;
          _error = error;
        });
      case LiveWeightReceived(:final weight):
        if (mounted) setState(() => _weight = weight.weightKg);
      case DeviceInfoReceived(:final info):
        if (mounted) setState(() => _battery = info.battery);
      case HistoryReceived(:final measurement):
        final saved = await ref.read(measurementRecorderProvider).record(profile, measurement);
        if (saved != null && mounted) setState(() => _historySaved++);
      case ResultReceived(:final measurement):
        // The scale may resend the same result; handle it once.
        if (_navigated) return;
        _navigated = true;
        final recorder = ref.read(measurementRecorderProvider);
        final db = await ref.read(databaseProvider.future);
        final previous = (await db.measurements(
          profile.id!,
          limit: 10,
        )).where((m) => m.hasImpedance).cast<StoredMeasurement?>().firstWhere((_) => true, orElse: () => null);
        final saved = await recorder.record(profile, measurement);
        if (saved == null || !mounted) return;
        HapticFeedback.heavyImpact();
        final report = BodyReport.build(profile, saved, previous: previous);
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ResultScreen(report: report, fresh: true)));
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _session?.dispose();
    super.dispose();
  }

  int get _step => switch (_phase) {
    SessionPhase.measuringImpedance => 1,
    SessionPhase.done => 2,
    _ => 0,
  };

  (String, String) get _copy => switch (_phase) {
    SessionPhase.idle || SessionPhase.scanning => ('Buscando tu báscula', 'Súbete para encenderla. Mantén el Bluetooth activo y la app abierta.'),
    SessionPhase.connecting => ('Conectando', 'Enviando tu perfil a la báscula…'),
    SessionPhase.waitingForStep => ('Súbete a la báscula', 'Descalzo, con los pies sobre los electrodos.'),
    SessionPhase.weighing => ('Pesando', 'Quédate quieto hasta que el número se estabilice.'),
    SessionPhase.measuringImpedance => ('Midiendo composición', 'Sujeta los mangos con las palmas y quédate quieto. No hables ni te muevas.'),
    SessionPhase.done => ('Listo', 'Procesando tu resultado…'),
    SessionPhase.failed => ('No se pudo medir', _errorText),
  };

  String get _errorText {
    final e = _error;
    if (e is String) return e;
    if (e is TimeoutException) return 'No encontré la báscula. Súbete para encenderla y acerca el teléfono.';
    return 'La conexión se interrumpió. Intenta de nuevo.';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final profile = ref.watch(activeProfileProvider)!;
    final (title, body) = _copy;
    final failed = _phase == SessionPhase.failed;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, 0),
              child: Row(
                children: [
                  RoundIconButton(icon: Icons.close_rounded, label: 'Cancelar medición', onPressed: () => Navigator.of(context).pop()),
                  const Spacer(),
                  Container(
                    height: 44,
                    padding: const EdgeInsets.fromLTRB(6, 0, Space.l, 0),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: c.lineStrong),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: c.signal.withValues(alpha: 0.15),
                          child: Text(
                            profile.initials,
                            style: Type.caption.copyWith(color: c.signalText, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: Space.s),
                        Text(profile.name.split(' ').first, style: Type.body),
                      ],
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 44,
                    child: _battery == null
                        ? null
                        : Text(
                            '${_battery!}%',
                            textAlign: TextAlign.center,
                            style: Type.num(13, strong: false).copyWith(color: c.textSecondary),
                          ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.xl, Space.l, Space.xl, 0),
              child: _Steps(step: _step),
            ),
            const SizedBox(height: Space.xxxl),
            Text('PESO', style: Type.overline.copyWith(color: c.textSecondary)),
            const SizedBox(height: Space.s),
            TweenAnimationBuilder<double>(
              tween: Tween(end: _weight ?? 0),
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              builder: (context, w, _) => Column(
                children: [
                  Semantics(
                    liveRegion: true,
                    label: _weight == null ? 'Esperando peso' : '${fmt(_weight!, 2)} kilos',
                    child: NumText(_weight == null ? '—' : fmt(w, 2), unit: 'kg', size: 80),
                  ),
                  const SizedBox(height: Space.xl),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.l),
                    child: SizedBox(
                      height: 48,
                      child: _WeightRuler(value: w, active: _weight != null),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.xxl),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.l),
              child: OhmCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(title, style: Type.label.copyWith(color: failed ? c.critical : c.text)),
                        ),
                        if (!failed && _phase != SessionPhase.done)
                          SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: c.signal)),
                      ],
                    ),
                    const SizedBox(height: Space.s),
                    Text(body, style: Type.body.copyWith(color: c.textSecondary)),
                    if (_phase == SessionPhase.measuringImpedance) ...[const SizedBox(height: Space.xl), const Center(child: _ElectrodeMap())],
                    if (failed) ...[
                      const SizedBox(height: Space.xl),
                      PrimaryButton(label: _error == _bluetoothOff ? 'Activar Bluetooth' : 'Reintentar', height: 52, onPressed: _start),
                    ],
                    if (_historySaved > 0) ...[
                      const SizedBox(height: Space.l),
                      Text('Se recuperaron $_historySaved mediciones guardadas en la báscula.', style: Type.caption.copyWith(color: c.signalText)),
                    ],
                  ],
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xl),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 20, color: c.textSecondary),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Text(
                      'Para comparar en el tiempo, mide siempre a la misma hora, en ayunas y con los pies secos.',
                      style: Type.caption.copyWith(color: c.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    const names = ['Peso', 'Bioimpedancia', 'Resultado'];
    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: Space.s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 4,
                  decoration: BoxDecoration(color: i <= step ? c.signal : c.lineStrong, borderRadius: BorderRadius.circular(2)),
                ),
                const SizedBox(height: Space.s),
                Text('${i + 1} · ${names[i]}', style: Type.caption.copyWith(color: i == step ? c.text : (i < step ? c.textSecondary : c.textTertiary))),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _WeightRuler extends StatelessWidget {
  const _WeightRuler({required this.value, required this.active});
  final double value;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      excludeSemantics: true,
      child: CustomPaint(
        painter: _RulerPainter(value: value, minor: c.lineStrong, major: c.textTertiary, marker: active ? c.signal : c.lineStrong, text: c.textTertiary),
        size: Size.infinite,
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  _RulerPainter({required this.value, required this.minor, required this.major, required this.marker, required this.text});
  final double value;
  final Color minor, major, marker, text;

  @override
  void paint(Canvas canvas, Size size) {
    const pxPerKg = 70.0;
    final cx = size.width / 2;
    final from = (value - cx / pxPerKg).floorToDouble();
    final to = value + cx / pxPerKg;
    final p = Paint()..strokeWidth = 1;
    for (var k = (from * 5).floor(); k <= to * 5; k++) {
      final kg = k / 5;
      final x = cx + (kg - value) * pxPerKg;
      final isMajor = k % 5 == 0;
      final fade = (1 - ((x - cx).abs() / cx)).clamp(0.0, 1.0);
      p.color = (isMajor ? major : minor).withValues(alpha: fade);
      canvas.drawLine(Offset(x, 0), Offset(x, isMajor ? 24 : 12), p);
      if (isMajor && kg >= 0) {
        final tp = TextPainter(
          text: TextSpan(
            text: kg.toStringAsFixed(0),
            style: Type.num(13, strong: false).copyWith(color: text.withValues(alpha: fade)),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x - tp.width / 2, 28));
      }
    }
    canvas.drawRRect(
      RRect.fromLTRBR(cx - 1, 0, cx + 1, 30, const Radius.circular(1)),
      Paint()
        ..color = marker
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3),
    );
  }

  @override
  bool shouldRepaint(_RulerPainter old) => old.value != value || old.marker != marker;
}

/// Hands and feet electrodes pulsing while impedance is measured.
class _ElectrodeMap extends StatefulWidget {
  const _ElectrodeMap();

  @override
  State<_ElectrodeMap> createState() => _ElectrodeMapState();
}

class _ElectrodeMapState extends State<_ElectrodeMap> with SingleTickerProviderStateMixin {
  late final AnimationController _ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final reduce = MediaQuery.of(context).disableAnimations;
    return Semantics(
      label: 'Midiendo a través de los 8 electrodos',
      child: AnimatedBuilder(
        animation: _ac,
        builder: (context, _) => CustomPaint(
          size: const Size(120, 140),
          painter: _ElectrodePainter(t: reduce ? 0.5 : _ac.value, body: c.lineStrong, dot: c.signal),
        ),
      ),
    );
  }
}

class _ElectrodePainter extends CustomPainter {
  _ElectrodePainter({required this.t, required this.body, required this.dot});
  final double t;
  final Color body, dot;

  @override
  void paint(Canvas canvas, Size size) {
    final s = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = body;
    canvas.drawCircle(const Offset(60, 12), 11, s);
    canvas.drawRRect(RRect.fromLTRBR(40, 28, 80, 88, const Radius.circular(14)), s);
    canvas.drawRRect(RRect.fromLTRBR(44, 92, 58, 136, const Radius.circular(7)), s);
    canvas.drawRRect(RRect.fromLTRBR(62, 92, 76, 136, const Radius.circular(7)), s);
    const dots = [Offset(10, 72), Offset(22, 72), Offset(98, 72), Offset(110, 72), Offset(38, 136), Offset(50, 136), Offset(70, 136), Offset(82, 136)];
    for (var i = 0; i < dots.length; i++) {
      final phase = (t + i / dots.length) % 1.0;
      final a = 0.45 + 0.55 * (0.5 + 0.5 * math.cos(phase * 2 * math.pi));
      canvas.drawCircle(dots[i], 4.5, Paint()..color = dot.withValues(alpha: a));
    }
  }

  @override
  bool shouldRepaint(_ElectrodePainter old) => old.t != t;
}
