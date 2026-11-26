// iComon "WeightGeneral" BLE protocol (ICBleProtocolVerWeightGeneral, device
// type 0x28: 8-electrode fat scale, connect mode). Reverse engineered from
// libICBleProtocol.so (ICBleScaleGeneralProtocol) and checked against live
// captures of the user's scale. Pure Dart: no Bluetooth dependency.
//
// Frame (20 bytes, both directions):
//   [0] package index  [1] payload length  [2] frame index  [3..18] payload chunk
//   [19] (unit << 5) | (sum(chunk) & 0x1F)
// All multi-byte fields are big-endian.

import 'dart:typed_data';

const String kServiceUuid = '0000ffb0-0000-1000-8000-00805f9b34fb';
const String kWriteUuid = '0000ffb1-0000-1000-8000-00805f9b34fb';
const String kNotifyLiveUuid = '0000ffb2-0000-1000-8000-00805f9b34fb';
const String kNotifyDataUuid = '0000ffb3-0000-1000-8000-00805f9b34fb';

const int kFrameSize = 20;
const int kChunkSize = 16;

/// Commands from the scale.
abstract final class ScaleCmd {
  static const reply = 0xA0;
  static const deviceInfo = 0xA1;
  static const liveWeight = 0xA2;
  static const stableResult = 0xA3;
  static const history = 0xA4;
  static const upload = 0xA5;
  static const uploadWithUser = 0xA7;

  /// Packets the official app acknowledges with B0.
  static const acked = {deviceInfo, stableResult, history, upload, uploadWithUser};
}

/// Commands to the scale.
abstract final class AppCmd {
  static const ack = 0xB0;
  static const userProfile = 0xBA;
}

int checksum(List<int> chunk) => chunk.fold<int>(0, (a, b) => a + b) & 0x1F;

/// Splits a payload into 20-byte frames.
List<Uint8List> encodeFrames(List<int> payload, {required int packageIndex, int unit = 0}) {
  final count = payload.isEmpty ? 1 : (payload.length + kChunkSize - 1) ~/ kChunkSize;
  return List.generate(count, (i) {
    final chunk = Uint8List(kChunkSize);
    final start = i * kChunkSize;
    final end = (start + kChunkSize).clamp(0, payload.length);
    chunk.setRange(0, end - start, payload.sublist(start, end));
    return Uint8List.fromList([packageIndex & 0xFF, payload.length, i, ...chunk, ((unit & 7) << 5) | checksum(chunk)]);
  });
}

class Packet {
  const Packet(this.packageIndex, this.payload, this.characteristic);
  final int packageIndex;
  final Uint8List payload;
  final String characteristic;
  int get command => payload.isEmpty ? -1 : payload[0];
}

/// Reassembles multi-frame packages per characteristic.
class FrameAssembler {
  final Map<String, Map<int, Uint8List>> _pending = {};

  /// Returns a complete packet, or null while waiting for more frames.
  /// Throws [FormatException] on a corrupt frame.
  Packet? add(String characteristic, List<int> frame) {
    if (frame.length != kFrameSize) {
      throw FormatException('frame of ${frame.length} bytes');
    }
    final pkg = frame[0], length = frame[1], index = frame[2];
    final chunk = Uint8List.fromList(frame.sublist(3, 19));
    if (checksum(chunk) != (frame[19] & 0x1F)) {
      throw const FormatException('checksum mismatch');
    }
    final key = '$characteristic/$pkg';
    final parts = _pending.putIfAbsent(key, () => {});
    parts[index] = chunk;
    final needed = length == 0 ? 1 : (length + kChunkSize - 1) ~/ kChunkSize;
    if (parts.length < needed) return null;
    _pending.remove(key);
    final all = BytesBuilder();
    for (var i = 0; i < needed; i++) {
      final p = parts[i];
      if (p == null) return null;
      all.add(p);
    }
    return Packet(pkg, Uint8List.fromList(all.toBytes().sublist(0, length)), characteristic);
  }

  void reset() => _pending.clear();
}

// ---------------------------------------------------------------------------
// Decoded messages

sealed class ScaleMessage {
  const ScaleMessage(this.packageIndex);
  final int packageIndex;
}

class ReplyMessage extends ScaleMessage {
  const ReplyMessage(super.packageIndex, {required this.repliedPackage, required this.state});
  final int repliedPackage;
  final int state;
  bool get ok => state == 0;
}

class DeviceInfo extends ScaleMessage {
  const DeviceInfo(
    super.packageIndex, {
    required this.flags,
    required this.battery,
    required this.algorithmType,
    required this.algorithmType2,
    required this.protocolVersion,
    required this.functionFlags,
  });

  final int flags;
  final int battery;
  final int algorithmType;
  final int algorithmType2;
  final int protocolVersion;
  final int functionFlags;

  int get kgDivision => flags & 7;
  int get maxUsers => (flags >> 13) & 0x1F;
  bool get eightElectrodes => (flags >> 24) & 1 == 1;
  int get frequencyCount => ((flags >> 25) & 7) + 1;
  bool get impedanceTenths => (flags >> 28) & 1 == 1;
}

/// Weight word: bits 0-17 grams, 18-20 kg precision, 21-23 lb precision.
double _gramsToKg(int word) => (word & 0x3FFFF) / 1000.0;

class LiveWeight extends ScaleMessage {
  const LiveWeight(super.packageIndex, {required this.state, required this.weightKg});

  /// 1 = weighing, 3 = measuring impedance (weight locked).
  final int state;
  final double weightKg;
  bool get measuringImpedance => state == 3;
}

class Measurement extends ScaleMessage {
  const Measurement(super.packageIndex, {required this.weightKg, required this.heartRate, required this.impedances, this.timestamp});

  final double weightKg;
  final int heartRate;

  /// Ohms: [trunk, L arm, R arm, L leg, R leg] × (20 kHz, 100 kHz).
  final List<double> impedances;

  /// Set for offline history records (A4); null for a live result (A3).
  final DateTime? timestamp;

  bool get isHistory => timestamp != null;
  bool get hasImpedance => impedances.length == 10 && impedances.every((z) => z > 0);
}

class UnknownMessage extends ScaleMessage {
  const UnknownMessage(super.packageIndex, this.payload);
  final Uint8List payload;
}

int _u32(Uint8List b, int o) => ByteData.sublistView(b).getUint32(o);
int _u16(Uint8List b, int o) => ByteData.sublistView(b).getUint16(o);

List<double> _impedances(Uint8List p, int offset, {bool tenths = true}) => [for (var o = offset; o + 2 <= p.length; o += 2) _u16(p, o) / (tenths ? 10.0 : 1.0)];

ScaleMessage decodePacket(Packet packet, {bool impedanceTenths = true}) {
  final p = packet.payload;
  final idx = packet.packageIndex;
  switch (packet.command) {
    case ScaleCmd.reply when p.length >= 3:
      return ReplyMessage(idx, repliedPackage: p[1], state: p[2]);
    case ScaleCmd.deviceInfo when p.length >= 8:
      return DeviceInfo(
        idx,
        flags: _u32(p, 1),
        battery: p[5],
        algorithmType: p[6],
        functionFlags: p[7],
        algorithmType2: p.length > 8 ? p[8] : 0,
        protocolVersion: p.length > 9 ? p[9] : 0,
      );
    case ScaleCmd.liveWeight when p.length >= 6:
      return LiveWeight(idx, state: p[1], weightKg: _gramsToKg(_u32(p, 2)));
    case ScaleCmd.stableResult || ScaleCmd.uploadWithUser when p.length >= 6:
      return Measurement(
        idx,
        weightKg: _gramsToKg(_u32(p, 1)),
        heartRate: p[5],
        impedances: _impedances(p, 6, tenths: impedanceTenths),
      );
    case ScaleCmd.history when p.length >= 10:
      return Measurement(
        idx,
        timestamp: DateTime.fromMillisecondsSinceEpoch(_u32(p, 1) * 1000, isUtc: true).toLocal(),
        weightKg: _gramsToKg(_u32(p, 5)),
        heartRate: p[9],
        impedances: _impedances(p, 10, tenths: impedanceTenths),
      );
    default:
      return UnknownMessage(idx, p);
  }
}

// ---------------------------------------------------------------------------
// Outgoing payloads

Uint8List ackPayload(int repliedPackage, {bool ok = true}) => Uint8List.fromList([AppCmd.ack, repliedPackage & 0xFF, ok ? 0 : 1]);

/// Flags enabling scale functions in the BA profile.
class ProfileFunctions {
  const ProfileFunctions({
    this.impedance = true,
    this.balance = false,
    this.heartRate = false,
    this.gravity = false,
    this.babyMode = false,
    this.smallThing = false,
  });
  final bool impedance, balance, heartRate, gravity, babyMode, smallThing;

  int get bits => (impedance ? 1 : 0) | (balance ? 2 : 0) | (heartRate ? 4 : 0) | (gravity ? 8 : 0) | (babyMode ? 16 : 0) | (smallThing ? 32 : 0);
}

/// BA user profile (encodeUserInfo_BA). The scale uses it to show body
/// composition on its own display and to key its per-user impedance cache.
Uint8List profilePayload({
  required DateTime now,
  required int userId,
  required int heightCm,
  required double weightKg,
  required int age,
  required bool male,
  bool athlete = false,
  ProfileFunctions functions = const ProfileFunctions(),
}) {
  final b = ByteData(16);
  final offsetMin = now.timeZoneOffset.inMinutes;
  b.setUint8(0, AppCmd.userProfile);
  b.setUint32(1, now.millisecondsSinceEpoch ~/ 1000);
  b.setUint16(5, offsetMin.abs() | (offsetMin < 0 ? 0x8000 : 0));
  b.setUint32(7, userId);
  b.setUint8(11, heightCm.clamp(0, 255));
  b.setUint16(12, (weightKg * 100).round().clamp(0, 0x7FFF) | (athlete ? 0x8000 : 0));
  b.setUint8(14, age.clamp(0, 127) | (male ? 0x80 : 0));
  b.setUint8(15, functions.bits);
  return b.buffer.asUint8List();
}

/// Detects an iComon scale from BLE manufacturer data (company-id map as given
/// by the platform, little-endian id: low byte 0xAC/0xCA, high byte = type).
int? icomonDeviceType(Map<int, List<int>> manufacturerData) {
  for (final id in manufacturerData.keys) {
    final lo = id & 0xFF;
    if (lo == 0xAC || lo == 0xCA) return (id >> 8) & 0xFF;
  }
  return null;
}
