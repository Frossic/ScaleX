import 'dart:convert';
import 'dart:io';

import 'package:bodyscale/core/algorithms/wla37.dart';
import 'package:flutter_test/flutter_test.dart';

/// Vectors produced by running the original libICBodyFatAlgorithms.so
/// (Fitdays 1.28.0, algType WLA37) under a CPU emulator.
void main() {
  final vectors = jsonDecode(File('test/fixtures/wla37_vectors.json').readAsStringSync()) as List;

  test('WLA37 matches the native library on ${vectors.length} vectors', () {
    final failures = <String>[];
    for (final vec in vectors) {
      final input = vec['in'] as List;
      final r = calculateWla37(
        Wla37Input(
          weightKg: (input[0] as num).toDouble(),
          heightCm: input[1] as int,
          sex: input[2] == 1 ? Sex.male : Sex.female,
          age: input[3] as int,
          impedances: [for (final x in input[4] as List) (x as num).toDouble()],
        ),
      );
      (vec['out'] as Map<String, dynamic>).forEach((key, expected) {
        final actual = (r[key].toDouble() * 10000).round() / 10000;
        if ((actual - (expected as num)).abs() > 1e-3) {
          failures.add('$input $key: expected $expected, got $actual');
        }
      });
    }
    expect(failures, isEmpty, reason: failures.take(20).join('\n'));
  });
}
