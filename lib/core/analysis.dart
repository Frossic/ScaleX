import 'dart:math' as math;

import '../data/models.dart';
import 'algorithms/evidence.dart';
import 'algorithms/wla37.dart';

/// InBody-style muscle-fat profile from bar lengths (% of standard).
enum MuscleFatShape { c, i, d }

enum QualityIssue { noImpedance, reusedImpedance, weightJump }

/// Everything the result screen and the share image need, computed from raw data.
class BodyReport {
  BodyReport._({required this.profile, required this.measurement, required this.age, required this.wla, required this.previous, required this.issues});

  final Profile profile;
  final StoredMeasurement measurement;
  final int age;
  final Wla37Result wla;
  final BodyReport? previous;
  final List<QualityIssue> issues;

  double get weight => measurement.weightKg;
  bool get hasComposition => wla.hasComposition;

  double get fatPercent => wla.bodyFatPercent;
  double get fatMass => weight * fatPercent / 100;
  double get fatFreeMass => weight - fatMass;
  double get skeletalMuscle => wla.skeletalMusclePercent * weight / 100;
  double get softLean => wla.musclePercent * weight / 100;
  double get water => wla.waterPercent * weight / 100;
  double get protein => wla.proteinPercent * weight / 100;
  double get mineral => wla.boneKg;

  BmiSplit get bmiSplit => splitBmi(fatMassKg: fatMass, weightKg: weight, heightCm: profile.heightCm);
  FmiClass get fmiClass => kellyFmiClass(bmiSplit.fmi, profile.sex);
  bool get ffmiAboveMedian => bmiSplit.ffmi > schutzMedianFfmi(profile.sex);

  /// BMI is labelled "referential" when lean mass, not fat, drives it up.
  bool get bmiInflatedByMuscle => whoBmiClass(wla.bmi).index > BmiClass.normal.index && ffmiAboveMedian;

  FatPercentRanges? get fatRanges => gallagherRanges(profile.sex, age);
  FatClass? get fatClass => gallagherClass(fatPercent, profile.sex, age);

  double get asmi => wla.smi;
  bool get lowMuscleMass => asmi > 0 && asmi < ewgsop2LowAsmi(profile.sex);

  double? get visceralAreaCm2 {
    final w = profile.waistCm, t = profile.thighCm;
    if (w == null || t == null || age < 18) return null;
    return samoudaVatCm2(sex: profile.sex, waistCm: w, proximalThighCm: t, age: age, bmi: wla.bmi);
  }

  /// Healthy-weight target: keep current fat-free mass and bring body fat to
  /// [targetFatPercent] (default: upper limit of Gallagher's healthy range).
  /// Replaces WLA37's "target weight", which assumes BMI 22 with 15 % fat.
  ({double fatPercent, double weight, double fatToLose})? healthyTarget({double? targetFatPercent}) {
    final t = targetFatPercent ?? fatRanges?.overweightFrom;
    if (t == null || !hasComposition) return null;
    if (fatPercent <= t) return (fatPercent: t, weight: weight, fatToLose: 0);
    final w = fatFreeMass / (1 - t / 100);
    return (fatPercent: t, weight: w, fatToLose: weight - w);
  }

  int get dailyEnergy => dailyEnergyKcal(wla.bmr, profile.activity);
  ({int min, int max}) get proteinTarget => proteinGramsPerDay(weight, profile.activity);

  double get weightBarPercent => weight / wla.standardWeight * 100;
  double get muscleBarPercent => skeletalMuscle / wla.standardSkeletalMuscle * 100;
  double get fatBarPercent => fatMass / wla.standardFatMass * 100;

  MuscleFatShape get shape {
    final m = muscleBarPercent, w = weightBarPercent, f = fatBarPercent;
    if (m < w && m < f) return MuscleFatShape.c;
    if (m > w && m > f) return MuscleFatShape.d;
    return MuscleFatShape.i;
  }

  /// Left/right symmetry of limb lean mass, 100 % = identical.
  double get armSymmetry => _sym(wla.segmentalMuscle.leftArm.kg, wla.segmentalMuscle.rightArm.kg);
  double get legSymmetry => _sym(wla.segmentalMuscle.leftLeg.kg, wla.segmentalMuscle.rightLeg.kg);
  static double _sym(double a, double b) => a <= 0 || b <= 0 ? 0 : math.min(a, b) / math.max(a, b) * 100;

  double? delta(double Function(BodyReport r) f) {
    final p = previous;
    if (p == null || !p.hasComposition || !hasComposition) return null;
    return f(this) - f(p);
  }

  static BodyReport build(Profile profile, StoredMeasurement m, {StoredMeasurement? previous, bool withPrevious = true}) {
    final age = profile.ageAt(m.takenAt);
    final wla = calculateWla37(
      Wla37Input(weightKg: m.weightKg, heightCm: profile.heightCm, sex: profile.sex, age: age, impedances: m.hasImpedance ? m.impedances : List.filled(10, 0)),
    );
    final prev = previous != null && withPrevious ? build(profile, previous, withPrevious: false) : null;
    final issues = <QualityIssue>[
      if (!m.hasImpedance) QualityIssue.noImpedance,
      if (m.reusedImpedance) QualityIssue.reusedImpedance,
      if (previous != null && m.takenAt.difference(previous.takenAt).inHours.abs() < 72 && (m.weightKg - previous.weightKg).abs() / previous.weightKg > 0.025)
        QualityIssue.weightJump,
    ];
    return BodyReport._(profile: profile, measurement: m, age: age, wla: wla, previous: prev, issues: issues);
  }
}
