import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'protocol.dart';

enum SessionPhase { idle, scanning, connecting, waitingForStep, weighing, measuringImpedance, done, failed }

sealed class ScaleEvent {
  const ScaleEvent();
}

class PhaseChanged extends ScaleEvent {
  const PhaseChanged(this.phase, [this.error]);
  final SessionPhase phase;
  final Object? error;
}

class DeviceInfoReceived extends ScaleEvent {
  const DeviceInfoReceived(this.info, this.deviceName);
  final DeviceInfo info;
  final String deviceName;
}

class LiveWeightReceived extends ScaleEvent {
  const LiveWeightReceived(this.weight);
  final LiveWeight weight;
}

class ResultReceived extends ScaleEvent {
  const ResultReceived(this.measurement);
  final Measurement measurement;
}

class HistoryReceived extends ScaleEvent {
  const HistoryReceived(this.measurement);
  final Measurement measurement;
}

/// The user profile the scale needs to compute and display composition.
class ScaleProfile {
  const ScaleProfile({required this.userId, required this.heightCm, required this.weightKg, required this.age, required this.male});
  final int userId, heightCm, age;
  final double weightKg;
  final bool male;
}

/// One measuring session: scan → connect → handshake (B0 + BA) → stream live
/// weight → stable result (acked) → offline history (acked) → disconnect.
class ScaleSession {
  ScaleSession({this.knownDeviceId});

  /// Remote id remembered from a previous session, to skip unrelated devices.
  final String? knownDeviceId;

  final _events = StreamController<ScaleEvent>.broadcast();
  Stream<ScaleEvent> get events => _events.stream;

  final _asm = FrameAssembler();
  final _subs = <StreamSubscription<dynamic>>[];
  BluetoothDevice? _device;
  BluetoothCharacteristic? _write;
  int _pkg = 0;
  bool _profileSent = false;
  bool _impedanceTenths = true;
  SessionPhase _phase = SessionPhase.idle;
  Timer? _finishTimer;

  String? get deviceId => _device?.remoteId.str;

  void _setPhase(SessionPhase p, [Object? error]) {
    if (_phase == p && error == null) return;
    _phase = p;
    _events.add(PhaseChanged(p, error));
  }

  Future<void> start(ScaleProfile profile, {Duration scanTimeout = const Duration(seconds: 45)}) async {
    try {
      if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
        await FlutterBluePlus.adapterState.where((s) => s == BluetoothAdapterState.on).first.timeout(const Duration(seconds: 10));
      }
      _setPhase(SessionPhase.scanning);
      final found = Completer<ScanResult>();
      _subs.add(
        FlutterBluePlus.scanResults.listen((results) {
          for (final r in results) {
            if (found.isCompleted) return;
            if (knownDeviceId != null && r.device.remoteId.str != knownDeviceId) continue;
            final type = icomonDeviceType(r.advertisementData.manufacturerData);
            // 0x2X with bit 7 clear = fat scale in connect mode.
            if (type != null && (type & 0xF0) == 0x20) found.complete(r);
          }
        }),
      );
      await FlutterBluePlus.startScan(timeout: scanTimeout, androidScanMode: AndroidScanMode.lowLatency);
      final result = await found.future.timeout(scanTimeout);
      await FlutterBluePlus.stopScan();

      _setPhase(SessionPhase.connecting);
      final device = _device = result.device;
      await device.connect(license: License.nonprofit, mtu: null, timeout: const Duration(seconds: 20));
      _subs.add(
        device.connectionState.listen((s) {
          if (s == BluetoothConnectionState.disconnected) _onDisconnected();
        }),
      );

      final services = await device.discoverServices();
      final svc = services.firstWhere((s) => s.uuid.str128.toLowerCase() == kServiceUuid);
      BluetoothCharacteristic ch(String uuid) => svc.characteristics.firstWhere((c) => c.uuid.str128.toLowerCase() == uuid);
      _write = ch(kWriteUuid);
      final data = ch(kNotifyDataUuid), live = ch(kNotifyLiveUuid);
      _subs.add(data.onValueReceived.listen((v) => _onFrame('FFB3', v, profile, result.device.platformName)));
      _subs.add(live.onValueReceived.listen((v) => _onFrame('FFB2', v, profile, result.device.platformName)));
      device.cancelWhenDisconnected(_subs.last);
      // Same order as the official app: data (indicate) first, then live weight.
      await data.setNotifyValue(true);
      await live.setNotifyValue(true);
      _setPhase(SessionPhase.waitingForStep);
    } catch (e) {
      await FlutterBluePlus.stopScan();
      _setPhase(SessionPhase.failed, e);
      await stop();
    }
  }

  void _onFrame(String ch, List<int> frame, ScaleProfile profile, String name) {
    final Packet? packet;
    try {
      packet = _asm.add(ch, frame);
    } on FormatException {
      return; // corrupt frame: the scale resends unacked packets
    }
    if (packet == null) return;
    final msg = decodePacket(packet, impedanceTenths: _impedanceTenths);
    if (ScaleCmd.acked.contains(packet.command)) {
      unawaited(_send(ackPayload(packet.packageIndex)));
    }
    switch (msg) {
      case DeviceInfo info:
        _impedanceTenths = info.impedanceTenths;
        _events.add(DeviceInfoReceived(info, name));
        if (!_profileSent) {
          _profileSent = true;
          unawaited(
            _send(
              profilePayload(
                now: DateTime.now(),
                userId: profile.userId,
                heightCm: profile.heightCm,
                weightKg: profile.weightKg,
                age: profile.age,
                male: profile.male,
              ),
            ),
          );
        }
      case LiveWeight w:
        _setPhase(w.measuringImpedance ? SessionPhase.measuringImpedance : SessionPhase.weighing);
        _events.add(LiveWeightReceived(w));
      case Measurement m when m.isHistory:
        _events.add(HistoryReceived(m));
      case Measurement m:
        _events.add(ResultReceived(m));
        _setPhase(SessionPhase.done);
        // Leave time for queued history records, then release the scale.
        _finishTimer?.cancel();
        _finishTimer = Timer(const Duration(seconds: 4), stop);
      case ReplyMessage() || UnknownMessage():
        break;
    }
  }

  Future<void> _send(List<int> payload) async {
    final w = _write;
    if (w == null) return;
    for (final f in encodeFrames(payload, packageIndex: _pkg)) {
      await w.write(f);
    }
    _pkg = (_pkg + 1) & 0xFF;
  }

  void _onDisconnected() {
    if (_phase != SessionPhase.done && _phase != SessionPhase.failed && _phase != SessionPhase.idle) {
      _setPhase(SessionPhase.failed, StateError('La báscula se desconectó'));
    }
  }

  Future<void> stop() async {
    _finishTimer?.cancel();
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    _asm.reset();
    try {
      await _device?.disconnect();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await stop();
    await _events.close();
  }
}
