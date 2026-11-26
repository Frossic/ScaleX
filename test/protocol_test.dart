import 'package:bodyscale/core/scale/protocol.dart';
import 'package:flutter_test/flutter_test.dart';

/// Frames in the format of an iComon 8-electrode scale (MY_SCALE, FG2015B-A, fw A1.0.2),
/// with fictitious values (weights, impedances, dates) and valid checksums.
List<int> hex(String s) => [for (final b in s.trim().split(' ')) int.parse(b, radix: 16)];

void main() {
  late FrameAssembler asm;
  setUp(() => asm = FrameAssembler());

  ScaleMessage feed(String ch, List<String> frames) {
    Packet? p;
    for (final f in frames) {
      p = asm.add(ch, hex(f));
    }
    return decodePacket(p!);
  }

  test('device info (A1)', () {
    final m = feed('FFB3', ['00 0a 00 a1 b3 71 16 23 64 25 01 0a 25 00 00 00 00 00 00 17']) as DeviceInfo;
    expect(m.battery, 100);
    expect(m.algorithmType, 37);
    expect(m.algorithmType2, 10);
    expect(m.eightElectrodes, isTrue);
    expect(m.frequencyCount, 2);
    expect(m.impedanceTenths, isTrue);
  });

  test('live weight (A2)', () {
    final m = feed('FFB2', ['00 07 00 a2 01 25 01 1b 02 00 00 00 00 00 00 00 00 00 00 06']) as LiveWeight;
    expect(m.weightKg, 72.45);
    expect(m.measuringImpedance, isFalse);
  });

  test('stable result (A3) across two frames', () {
    final m =
        feed('FFB3', ['00 1a 00 a3 25 01 1a d0 00 00 f5 0b 54 0b 89 09 c5 0a 44 17', '00 1a 01 00 b0 09 ee 0a 1e 08 a6 09 23 00 00 00 00 00 00 09'])
            as Measurement;
    expect(m.weightKg, 72.40);
    expect(m.heartRate, 0);
    expect(m.impedances, [24.5, 290.0, 295.3, 250.1, 262.8, 17.6, 254.2, 259.0, 221.4, 233.9]);
    expect(m.isHistory, isFalse);
  });

  test('offline history (A4) with timestamp', () {
    final m =
        feed('FFB3', ['01 1e 00 a4 67 d5 48 98 25 01 1b ac 00 00 f6 0b 54 0b 89 16', '01 1e 01 09 c5 0a 44 00 b0 09 ee 0a 1e 08 a6 09 23 00 00 05'])
            as Measurement;
    expect(m.timestamp!.toUtc(), DateTime.utc(2025, 3, 15, 9, 30));
    expect(m.weightKg, 72.62);
    expect(m.impedances.first, 24.6);
    expect(m.hasImpedance, isTrue);
  });

  test('scale reply (A0)', () {
    final m = feed('FFB3', ['00 03 00 a0 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01']) as ReplyMessage;
    expect(m.repliedPackage, 1);
    expect(m.ok, isTrue);
  });

  test('corrupt checksum is rejected', () {
    expect(() => asm.add('FFB2', hex('00 07 00 a2 01 25 01 31 32 00 00 00 00 00 00 00 00 00 00 0d')), throwsFormatException);
  });

  test('ACK (B0) matches what the scale accepted', () {
    final f = encodeFrames(ackPayload(0), packageIndex: 0);
    expect(f.single, hex('00 03 00 b0 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 10'));
  });

  test('profile (BA) encodes height, weight, age and sex', () {
    final payload = profilePayload(
      now: DateTime.fromMillisecondsSinceEpoch(0x67d54fa0 * 1000, isUtc: true),
      userId: 1,
      heightCm: 175,
      weightKg: 72.40,
      age: 30,
      male: true,
      functions: const ProfileFunctions(heartRate: true),
    );
    // Timezone offset bytes depend on the test machine; compare everything else.
    final frame = encodeFrames(payload, packageIndex: 1).single;
    final expected = hex('01 10 00 ba 67 d5 4f a0 00 b4 00 00 00 01 af 1c 48 9e 05 10');
    expect(frame.sublist(0, 8), expected.sublist(0, 8));
    expect(frame.sublist(10, 19), expected.sublist(10, 19));
  });

  test('detects iComon type byte from manufacturer data', () {
    expect(
      icomonDeviceType({
        0x28AC: [0x1a, 0xd9],
      }),
      0x28,
    );
    expect(
      icomonDeviceType({
        0x004C: [1],
      }),
      isNull,
    );
  });
}
