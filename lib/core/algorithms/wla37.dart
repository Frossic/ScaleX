// Re-implementation of iComon's WLA37 body-composition algorithm, the one the
// scale (alg_type 37) asks for. Ported from libICBodyFatAlgorithms.so
// (ICBodyFatAlgorithmWLA37::calc plus the ICBodyFatAlgorithm::calc dispatcher)
// and verified field-by-field against the native library: see
// test/wla37_test.dart. float32 steps of the original are reproduced with f32().
//
// Not ported on purpose: the waist-hip ratio "prediction" (calcWHR), which
// estimates a circumference from impedance alone and has no published basis.

import 'dart:math' as math;
import 'dart:typed_data';

import 'wla37_tables.dart';

enum Sex { male, female }

class Wla37Input {
  const Wla37Input({required this.weightKg, required this.heightCm, required this.sex, required this.age, required this.impedances, this.bmiStandard = 0});

  final double weightKg;
  final int heightCm;
  final Sex sex;
  final int age;

  /// 10 values in ohms, in the scale's order:
  /// [trunk, left arm, right arm, left leg, right leg] at 20 kHz, then the same at 100 kHz.
  final List<double> impedances;

  /// ICBMIStandard index; 0 = default (Fitdays default for 8-electrode scales).
  final int bmiStandard;
}

/// Why a measurement produced no body composition.
enum Wla37Status { ok, invalidImpedance, invalidTrunk }

class SegmentValues {
  const SegmentValues({required this.kg, required this.percentOfStandard});
  final double kg;
  final double percentOfStandard;
}

class Segments {
  const Segments({required this.leftArm, required this.rightArm, required this.trunk, required this.leftLeg, required this.rightLeg});
  final SegmentValues leftArm, rightArm, trunk, leftLeg, rightLeg;
}

class Range {
  const Range(this.min, this.max);
  final double min, max;
  bool contains(double v) => v >= min && v <= max;
}

class Wla37Result {
  Wla37Result._(this._v, this.status);

  final Map<String, num> _v;
  final Wla37Status status;

  /// Raw field access using the library's own names (used by tests).
  num operator [](String key) => _v[key] ?? 0;
  Map<String, num> get raw => Map.unmodifiable(_v);

  bool get hasComposition => status == Wla37Status.ok && bodyFatPercent > 0;

  double get bmi => _v['bmi']!.toDouble();
  double get bodyFatPercent => (_v['bfr'] ?? 0).toDouble();
  double get musclePercent => (_v['muscle'] ?? 0).toDouble();
  double get subcutaneousFatPercent => (_v['subcutfat'] ?? 0).toDouble();
  double get visceralFatLevel => (_v['vfal'] ?? 0).toDouble();
  double get boneKg => (_v['bone'] ?? 0).toDouble();
  double get waterPercent => (_v['water'] ?? 0).toDouble();
  double get proteinPercent => (_v['protein'] ?? 0).toDouble();
  double get skeletalMusclePercent => (_v['sm'] ?? 0).toDouble();
  int get bmr => (_v['bmr'] ?? 0).toInt();
  int get metabolicAge => (_v['age'] ?? 0).toInt();
  double get smi => (_v['smi'] ?? 0).toDouble();
  int get bodyScore => (_v['bodyScore'] ?? 0).toInt();
  int get bodyType => (_v['bodyType'] ?? 0).toInt();
  int get obesityDegree => (_v['obesityDegree'] ?? 0).toInt();

  double get targetWeight => (_v['weightTarget'] ?? 0).toDouble();
  double get weightControl => (_v['weightControl'] ?? 0).toDouble();
  double get fatControl => (_v['bfmControl'] ?? 0).toDouble();
  double get muscleControl => (_v['ffmControl'] ?? 0).toDouble();

  double get standardWeight => _v['weightStandard']!.toDouble();
  double get standardBmi => _v['bmiStandard']!.toDouble();
  double get standardFatMass => _v['bfmStandard']!.toDouble();
  double get standardFatFreeMass => _v['ffmStandard']!.toDouble();
  double get standardSkeletalMuscle => _v['smmStandard']!.toDouble();
  int get standardBmr => _v['bmrStandard']!.toInt();

  Range _r(String k) => Range(_v['${k}Min']!.toDouble(), _v['${k}Max']!.toDouble());
  Range get weightRange => _r('weight');
  Range get bmiRange => _r('bmi');
  Range get fatMassRange => _r('bfm');
  Range get fatPercentRange => _r('bfp');
  Range get skeletalMuscleRange => _r('smm');
  Range get boneRange => _r('bone');
  Range get waterRange => _r('waterMass');
  Range get proteinRange => _r('proteinMass');
  Range get softLeanRange => _r('muscleMass');
  Range get bmrRange => Range(_v['bmrMin']!.toDouble(), _v['bmrMax']!.toDouble());

  SegmentValues _seg(String name, String kind) => SegmentValues(
    kg: (_v['$name${kind}Mass'] ?? 0).toDouble(),
    percentOfStandard: (_v[kind == 'Muscle' ? '${name}Muscle' : '${name}BodyfatPercentage'] ?? 0).toDouble(),
  );

  Segments get segmentalMuscle => Segments(
    leftArm: _seg('leftArm', 'Muscle'),
    rightArm: _seg('rightArm', 'Muscle'),
    trunk: _seg('trunk', 'Muscle'),
    leftLeg: _seg('leftLeg', 'Muscle'),
    rightLeg: _seg('rightLeg', 'Muscle'),
  );

  Segments get segmentalFat => Segments(
    leftArm: _seg('leftArm', 'Bodyfat'),
    rightArm: _seg('rightArm', 'Bodyfat'),
    trunk: _seg('trunk', 'Bodyfat'),
    leftLeg: _seg('leftLeg', 'Bodyfat'),
    rightLeg: _seg('rightLeg', 'Bodyfat'),
  );

  /// 0 balanced, 1 slightly unbalanced, 2 unbalanced, -1 not available.
  int get armBalance => (_v['armBalance'] ?? -1).toInt();
  int get legBalance => (_v['legBalance'] ?? -1).toInt();
  int get armLegBalance => (_v['armLegBalance'] ?? -1).toInt();
}

// ---------------------------------------------------------------------------
// float32 helpers

final Float32List _f32buf = Float32List(1);

double f32(num x) {
  _f32buf[0] = x.toDouble();
  return _f32buf[0];
}

int _trunc(double x) => x.isFinite ? x.truncate() : 0;

double _fmodf(double a, double b) => f32(f32(a).remainder(f32(b)));

/// The library's one-decimal rounding (fractional part via float fmodf).
double _round1(double x, {bool isFloat = false}) {
  final xf = f32(x);
  final f = f32(_fmodf(xf, 1.0) * 10.0);
  final g = _fmodf(f, 1.0);
  var r = g <= 0.5 ? f : f32(f + 1.0);
  r = f32(_trunc(r) / 10.0);
  final frac = isFloat ? f32(xf - f32(_trunc(xf).toDouble())) : f32(x - _trunc(x));
  if (r == 0.0 && 0.99 < frac) r = 1.0;
  return f32(r + f32(_trunc(x).toDouble()));
}

/// Dispatcher variant: fractional part via double fmod, then float math.
double _roundD(double x) {
  final f = f32(f32(x.remainder(1.0)) * 10.0);
  final g = _fmodf(f, 1.0);
  var r = g <= 0.5 ? f : f32(f + 1.0);
  r = f32(_trunc(r) / 10.0);
  if (r == 0.0 && 0.99 < f32(x - _trunc(x))) r = 1.0;
  return f32(r + f32(_trunc(x).toDouble()));
}

// ---------------------------------------------------------------------------
// ICAlgCommon

const List<double> _bmiLower = [23.0, 25.0, 24.0, 24.0];
const List<double> _bmiUpper = [25.0, 30.0, 28.0, 27.0];

double _stdBmiLower(int s) => (s - 1 >= 0 && s - 1 < 4) ? _bmiLower[s - 1] : 25.0;
double _stdBmiUpper(int s) => (s - 1 >= 0 && s - 1 < 4) ? _bmiUpper[s - 1] : 30.0;

int _h(int h) => h.clamp(0, 300);

double _stdBmi(int h, int age, bool male) => age < 18 ? kChildStdBmi[_h(h)] : (male ? kAdultStdBmiMale : kAdultStdBmiFemale);

double _stdSmm(int h, int age, bool male) =>
    age < 18 ? (male ? kChildStdSmmMale : kChildStdSmmFemale)[_h(h)] : (male ? kAdultStdSmmMale : kAdultStdSmmFemale)[_h(h)];

double _hh(int h) {
  final m = f32(h / 100.0);
  return f32(m * m);
}

double _stdWeight(int h, int age, bool male) => f32(_hh(h) * _stdBmi(h, age, male));
double _stdBfm(int h, int age, bool male) => f32((male ? 0.15 : 0.23) * f32(_hh(h) * _stdBmi(h, age, male)));
double _stdFfm(int h, int age, bool male) => f32((male ? 0.85 : 0.77) * f32(_hh(h) * _stdBmi(h, age, male)));
int _stdBmr(int h, int age, bool male) => _trunc(21.6 * f32((male ? 0.85 : 0.77) * f32(_hh(h) * _stdBmi(h, age, male))) + 370.0);

int _score(int h, double weight, int age, bool male, double bfp) {
  final w = f32(weight);
  final fm = f32(f32(f32(bfp) / 100.0) * w);
  final sw = f32(_hh(h) * _stdBmi(h, age, male));
  final excess = f32(fm - f32((male ? 0.15 : 0.23) * sw));
  final c = excess >= 0.0 ? -0.958 : 0.983;
  return _trunc(f32(f32(w - fm) - f32((male ? 0.85 : 0.77) * sw)) + 80.0 + c * excess);
}

int _physicalAge(int age, double bfp, bool male) {
  if (age < 10) return age;
  const m = [
    [14, -3],
    [19, -2],
    [24, -1],
    [27, 1],
    [30, 2],
    [33, 3],
    [36, 4],
  ];
  const f = [
    [24, -3],
    [28, -2],
    [32, -1],
    [35, 1],
    [38, 2],
    [42, 3],
    [45, 4],
    [46, 0],
  ];
  for (final c in male ? m : f) {
    if (bfp < c[0]) return age + c[1];
  }
  return age + 5;
}

int _bodyType(bool male, double bmi, double bfp) {
  final lo = male ? 10.0 : 18.0, mid = male ? 15.0 : 23.0, hi = male ? 20.0 : 28.0;
  if (bmi < 18.5 && bfp < lo) return 0;
  if (bfp < hi && bmi < 18.5 && bfp >= lo) return 1;
  if (bmi >= 18.5 && bmi < 22.0 && bfp < lo) return 2;
  if (bfp >= lo && bfp < mid && bmi >= 18.5 && bmi < 22.0) return 3;
  if (bmi >= 22.0 && bmi < 25.0 && bfp < mid) return 4;
  if (bfp < hi && bmi >= 18.5 && bmi < 25.0 && bfp >= mid) return 5;
  if (bmi >= 25.0 && bfp < mid) return 6;
  if (bfp < hi && bmi >= 25.0 && bfp >= mid) return 7;
  if (bmi >= 25.0 && bfp >= hi) return 8;
  if (bfp >= hi && bmi >= 22.0 && bmi < 25.0) return 9;
  return (bfp >= hi && bmi < 22.0) ? 10 : 0;
}

int _armBalance(double a, double b) {
  final d = f32(f32(a) - f32(b)).abs();
  return d >= 10.0 ? 2 : (d >= 6.0 ? 1 : 0);
}

int _legBalance(double a, double b) {
  final d = f32(f32(a) - f32(b)).abs();
  return d >= 5.0 ? 2 : (d >= 3.0 ? 1 : 0);
}

int _armLegBalance(double la, double ra, double ll, double rl) {
  final arms = _trunc(f32(f32(f32(f32(f32(la) + f32(ra)) * 0.5) - 100.0) / 15.0));
  final legs = _trunc(f32(f32(f32(f32(f32(ll) + f32(rl)) * 0.5) - 100.0) / 10.0));
  final u = (arms - legs).abs();
  return u > 1 ? 2 : (u == 1 ? 1 : 0);
}

double _calcBf(double w, int height, List<double> im) {
  final h = height.toDouble();
  final d12 = im[0], d6 = im[1], d8 = im[2], d4 = im[3], d10 = im[4];
  final d7 = im[5], d15 = im[6], d17 = im[7], d9 = im[8], d11 = im[9];
  final avg = (d4 + d12 + d6 + d8 + d10) / h;
  final List<double> p;
  final double k;
  if (avg < 9.0) {
    p = kBfCoefLt9;
    k = kBfInterceptLt9;
  } else if (avg < 12.0) {
    p = kBfCoefLt12;
    k = kBfInterceptLt12;
  } else {
    p = kBfCoefGe12;
    k = kBfInterceptGe12;
  }
  final bmi = ((w / h) / h) * 100.0 * 100.0;
  final v =
      w * p[0] +
      0.0 +
      w * w * p[1] +
      h * h * p[2] +
      h * p[3] +
      bmi * p[4] +
      (d8 - d17) * p[5] +
      (d6 - d15) * p[6] +
      (d12 - d7) * p[7] +
      (d10 - d11) * p[8] +
      (d4 - d9) * p[9] +
      (((d12 + (d6 * d8) / (d6 + d8) + (d4 * d10) / (d4 + d10)) / h) / h) * p[10] +
      (((d7 + (d15 * d17) / (d15 + d17) + (d9 * d11) / (d9 + d11)) / h) / h) * p[11] +
      (d8 / d17) * p[12] +
      (d6 / d15) * p[13] +
      (d12 / d7) * p[14] +
      (d4 / d9) * p[15] +
      (d10 / d11) * p[16] +
      d8 * bmi * p[17] +
      d6 * bmi * p[18] +
      d12 * bmi * p[19] +
      d10 * bmi * p[20] +
      d4 * bmi * p[21] +
      d7 * bmi * p[22] +
      d11 * bmi * p[23] +
      d9 * bmi * p[24] +
      (avg / h) * p[25] +
      (((d9 + d7 + d15 + d17 + d11) / h) / h) * p[26] +
      k;
  return f32(v);
}

// ---------------------------------------------------------------------------

Wla37Result calculateWla37(Wla37Input input) {
  assert(input.impedances.length == 10, 'WLA37 needs 10 impedances');
  final w = input.weightKg;
  final h = input.heightCm;
  final age = input.age;
  final male = input.sex == Sex.male;
  final v = <String, num>{};
  var status = Wla37Status.ok;

  v['bmi'] = _round1((w * 10000.0) / (h * h));
  v['armBalance'] = -1;
  v['legBalance'] = -1;
  v['armLegBalance'] = -1;

  // Core composition (ICBodyFatAlgorithmWLA37::calc).
  final validBody = h >= 100 && h <= 260 && w >= 20.0 && w <= 260.0;
  final im = List<double>.of(input.impedances);
  if (validBody) {
    final badImp = im[0] < 1.0 || im[5] < 1.0 || [1, 2, 3, 4, 6, 7, 8, 9].any((i) => im[i] < 100.0);
    if (badImp) {
      status = Wla37Status.invalidImpedance;
    } else {
      final t1 = im[0] * 0.826;
      final t2 = im[5] <= im[0] ? im[5] * 0.826 : 0.826 * im[0] - 3.0;
      im[0] = t1;
      im[5] = t2;
      if (!(t1 >= 0.0 && t2 >= 0.0)) {
        status = Wla37Status.invalidTrunk;
      } else {
        _composition(v, w, h, age, male, im, t1, t2);
      }
    }
  }

  // Dispatcher post-processing (ICBodyFatAlgorithm::calc).
  final wStd = _round1(_stdWeight(h, age, male), isFloat: true);
  final bmiStd = _round1(_stdBmi(h, age, male), isFloat: true);
  final smmStd = _round1(_stdSmm(h, age, male), isFloat: true);
  final bfmStd = _round1(_stdBfm(h, age, male), isFloat: true);
  final ffmStd = _round1(_stdFfm(h, age, male), isFloat: true);
  final bmrStd = _stdBmr(h, age, male);
  v
    ..['weightStandard'] = wStd
    ..['bmiStandard'] = bmiStd
    ..['smmStandard'] = smmStd
    ..['bfmStandard'] = bfmStd
    ..['ffmStandard'] = ffmStd
    ..['bmrStandard'] = bmrStd
    ..['obesityDegree'] = _trunc(_roundD((w / wStd) * 100.0))
    ..['bfpStandard'] = male ? 15.0 : 23.0;

  if (status == Wla37Status.ok) {
    final bfr = (v['bfr'] ?? 0).toDouble();
    final fm = (w * bfr) / 100.0;
    final fatCtrl = _roundD(bfmStd - fm);
    final ffmCtrl = math.max(0.0, _roundD((fm - w) + ffmStd));
    final wCtrl = ffmCtrl + fatCtrl;
    v
      ..['weightTarget'] = w + wCtrl
      ..['bfmControl'] = fatCtrl
      ..['ffmControl'] = ffmCtrl
      ..['weightControl'] = wCtrl
      ..['bodyScore'] = math.max(_score(h, w, age, male, f32(bfr)), 20).toDouble()
      ..['bodyType'] = _bodyType(male, v['bmi']!.toDouble(), bfr);
  }

  final bfmMax = (male ? 1.6 : 1.395) * bfmStd;
  final bfmMin = (male ? 0.8 : 0.87) * bfmStd;
  final sw = ((h * h) / 10000.0) * bmiStd;
  final wMin = sw * 0.85, wMax = sw * 1.15;
  final ffmMin = wMin - bfmMin, ffmMax = wMax - bfmMax;
  v
    ..['bmiMax'] = _round1(_stdBmiUpper(input.bmiStandard), isFloat: true)
    ..['bmiMin'] = _round1(_stdBmiLower(input.bmiStandard), isFloat: true)
    ..['bfmMax'] = _roundD(bfmMax)
    ..['bfmMin'] = _roundD(bfmMin)
    ..['bfpMax'] = _roundD(male ? 20.0 : 28.0)
    ..['bfpMin'] = _roundD(male ? 10.0 : 18.0)
    ..['weightMax'] = _roundD(wMax)
    ..['weightMin'] = _roundD(wMin)
    ..['smmMax'] = _roundD(smmStd * 1.1)
    ..['smmMin'] = _roundD(smmStd * 0.9)
    ..['boneMax'] = _roundD(ffmMax * 0.067)
    ..['boneMin'] = _roundD(ffmMin * 0.067)
    ..['waterMassMax'] = _roundD(ffmMax * 0.733)
    ..['waterMassMin'] = _roundD(ffmMin * 0.733)
    ..['proteinMassMax'] = _roundD(ffmMax * 0.2)
    ..['proteinMassMin'] = _roundD(ffmMin * 0.2)
    ..['muscleMassMax'] = _roundD(ffmMax * 0.733 + ffmMax * 0.2)
    ..['muscleMassMin'] = _roundD(ffmMin * 0.733 + ffmMin * 0.2)
    ..['bmrMax'] = _trunc(bmrStd * 1.1)
    ..['bmrMin'] = _trunc(bmrStd * 0.9)
    ..['status'] = status.index == 0 ? 0 : (status == Wla37Status.invalidImpedance ? 2 : 3);

  return Wla37Result._(v, status);
}

void _composition(Map<String, num> v, double w, int h, int age, bool male, List<double> im, double t1, double t2) {
  final bf = _calcBf(w, h, im);
  var bfm = bf;
  var bfp = (bfm / w) * 100.0;
  if (bfp < 3.0) {
    bfp = 3.0;
    bfm = w * 0.03;
  } else if (bfp > 60.0) {
    bfp = 60.0;
    bfm = w * 0.6;
  }
  bfm = _round1(bfm);
  final bfpR = _round1(bfp);
  v['age'] = _physicalAge(age, bfpR, male);

  final i1 = im[1], i2 = im[2], i3 = im[3], i4 = im[4];
  final i6 = im[6], i7 = im[7], i8 = im[8], i9 = im[9];
  var laF = i1 * -0.005752 + 0.081201 * bfm + 0.007476 * i6 + -0.662152;
  var raF = i2 * -0.005752 + 0.081201 * bfm + 0.007476 * i7 + -0.662152;
  var rlF = i4 * -0.00801 + 0.135438 * bfm + 0.008645 * i9 + 0.492479;
  var llF = i3 * -0.00801 + 0.135438 * bfm + 0.008645 * i8 + 0.492479;
  if ((raF - laF).abs() > 0.3) {
    if (raF <= laF) {
      final d = (i2 + i7) / 20213.0;
      raF = laF + (i2 <= i1 ? d : -d);
    } else {
      final d = (i1 + i6) / 20213.0;
      laF = raF + (i1 <= i2 ? d : -d);
    }
  }
  if ((rlF - llF).abs() > 0.5) {
    if (rlF <= llF) {
      final d = (i4 + i9) / 20213.0;
      rlF = llF + (i4 <= i3 ? d : -d);
    } else {
      final d = (i3 + i8) / 20213.0;
      llF = rlF + (i3 <= i4 ? d : -d);
    }
  }
  if (raF < 0.1) raF = (i2 + i7) / 20213.0 + 0.1;
  var trF = t1 * 0.068621 + 0.552545 * bfm + -0.131612 * t2 + 0.322704;
  final ffm = w - bfm;
  if (laF < 0.1) laF = (i1 + i6) / 20113.0 + 0.1;
  if (trF < 0.1) trF = (t1 + t2) / 20203.0 + 0.1;
  if (rlF < 0.1) rlF = (i4 + i9) / 20213.0 + 0.1;
  var raM = i2 * 0.002847 + 0.058707 * ffm + -0.005857 * i7 + 0.561911;
  if (llF < 0.1) llF = (i3 + i8) / 20113.0 + 0.1;
  var laM = i1 * 0.002847 + 0.058707 * ffm + -0.005857 * i6 + 0.561911;
  if (raM < 0.2) raM = (i2 + i7) / 20213.0 + 0.2;
  var trM = t1 * 0.005246 + 0.440922 * ffm + -0.010469 * t2 + -0.275461;
  if (laM < 0.2) laM = (i1 + i6) / 20113.0 + 0.2;
  var rlM = i4 * -0.007381 + 0.176554 * ffm + 0.008157 * i9 + -0.688932;
  if (trM < 0.7) trM = (t1 + t2) / 20203.0 + 0.7;
  var llM = i3 * -0.007381 + 0.176554 * ffm + 0.008157 * i8 + -0.688932;
  if (rlM < 0.2) rlM = (i4 + i9) / 20213.0 + 0.2;
  if (llM < 0.2) llM = (i3 + i8) / 20113.0 + 0.2;

  var vf = _trunc(ffm * -0.029 + 0.502 * bfm + -0.477);
  vf = vf > 19 ? 20 : (vf < 2 ? 1 : vf);
  final hh = (h * h) / 10000.0;
  final hd = h.toDouble();
  final ffmStd = _round1(_stdFfm(h, age, male), isFloat: true);
  final bfmStd = _round1(_stdBfm(h, age, male), isFloat: true);

  final armStd = hd * -0.045 + 0.102 * ffmStd + 0.02 * w + 3.752;
  final legStd = hd * -0.056 + 0.168 * ffmStd + 0.059 * w + 4.775;
  final trStd = hd * -0.16 + 0.485 * ffmStd + 0.166 * w + 13.595;
  final fatArmStd = hd * -0.004 + 0.101 * bfmStd + 0.331;
  final fatLegStd = hd * -0.005 + 0.215 * bfmStd + 0.391;
  final fatTrStd = hd * 0.006 + 0.389 * bfmStd + -0.683;

  v
    ..['smi'] = _round1((raM + laM + rlM + llM) / hh)
    ..['subcutfat'] = _round1((0.72 + -0.0002 * bfpR) * bfpR)
    ..['bfr'] = _round1(bfpR, isFloat: true)
    ..['muscle'] = _round1(((ffm * 0.733 + ffm * 0.2) / w) * 100.0)
    ..['vfal'] = vf.toDouble()
    ..['bone'] = _round1(ffm * 0.067)
    ..['water'] = _round1(((ffm * 0.733) / w) * 100.0)
    ..['protein'] = _round1(((ffm * 0.2) / w) * 100.0)
    ..['sm'] = _round1(((-2.627 + 0.834 * (ffm * 0.733)) / w) * 100.0)
    ..['bmr'] = _trunc(21.6 * ffm + 370.0)
    ..['leftArmBodyfatMass'] = laF
    ..['leftArmBodyfatPercentage'] = laF / fatArmStd * 100.0
    ..['rightArmBodyfatMass'] = raF
    ..['rightArmBodyfatPercentage'] = raF / fatArmStd * 100.0
    ..['trunkBodyfatMass'] = trF
    ..['trunkBodyfatPercentage'] = trF / fatTrStd * 100.0
    ..['leftLegBodyfatMass'] = llF
    ..['leftLegBodyfatPercentage'] = llF / fatLegStd * 100.0
    ..['rightLegBodyfatMass'] = rlF
    ..['rightLegBodyfatPercentage'] = rlF / fatLegStd * 100.0
    ..['leftArmMuscleMass'] = laM
    ..['leftArmMuscle'] = laM / armStd * 100.0
    ..['rightArmMuscleMass'] = raM
    ..['rightArmMuscle'] = raM / armStd * 100.0
    ..['trunkMuscleMass'] = trM
    ..['trunkMuscle'] = trM / trStd * 100.0
    ..['leftLegMuscleMass'] = llM
    ..['leftLegMuscle'] = llM / legStd * 100.0
    ..['rightLegMuscleMass'] = rlM
    ..['rightLegMuscle'] = rlM / legStd * 100.0;

  if (bfpR > 0.0) {
    v
      ..['armBalance'] = _armBalance(v['leftArmMuscle']!.toDouble(), v['rightArmMuscle']!.toDouble())
      ..['legBalance'] = _legBalance(v['leftLegMuscle']!.toDouble(), v['rightLegMuscle']!.toDouble())
      ..['armLegBalance'] = _armLegBalance(
        v['leftArmMuscle']!.toDouble(),
        v['rightArmMuscle']!.toDouble(),
        v['leftLegMuscle']!.toDouble(),
        v['rightLegMuscle']!.toDouble(),
      );
  }
}
