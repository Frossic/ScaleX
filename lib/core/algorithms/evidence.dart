// Published, evidence-based indices that complement WLA37. Every constant here
// comes from the cited source; anything without a source stays out.

import 'wla37.dart';

/// Status shown in the report's evaluation table.
enum Assessment { low, normal, good, excellent, elevated, high, veryHigh, informative, notApplicable }

class Evaluation {
  const Evaluation(this.assessment, this.criterion);
  final Assessment assessment;

  /// Short citation + range shown next to the value.
  final String criterion;
}

// --- BMI (WHO) -----------------------------------------------------------------

enum BmiClass { underweight, normal, overweight, obese1, obese2, obese3 }

/// WHO adult BMI classification.
BmiClass whoBmiClass(double bmi) {
  if (bmi < 18.5) return BmiClass.underweight;
  if (bmi < 25) return BmiClass.normal;
  if (bmi < 30) return BmiClass.overweight;
  if (bmi < 35) return BmiClass.obese1;
  if (bmi < 40) return BmiClass.obese2;
  return BmiClass.obese3;
}

// --- Fat mass index / fat-free mass index ------------------------------------

/// BMI = FMI + FFMI (VanItallie 1990).
class BmiSplit {
  const BmiSplit({required this.fmi, required this.ffmi});
  final double fmi, ffmi;
  double get bmi => fmi + ffmi;
}

BmiSplit splitBmi({required double fatMassKg, required double weightKg, required int heightCm}) {
  final m2 = (heightCm / 100) * (heightCm / 100);
  return BmiSplit(fmi: fatMassKg / m2, ffmi: (weightKg - fatMassKg) / m2);
}

enum FmiClass { severeDeficit, moderateDeficit, mildDeficit, normal, excess, obese1, obese2, obese3 }

/// Kelly, Wilson & Heymsfield 2009 (NHANES DXA), Table 4. Thresholds are
/// DXA-derived; BIA error propagates into this classification.
FmiClass kellyFmiClass(double fmi, Sex sex) {
  final t = sex == Sex.male ? const [2.0, 2.3, 3.0, 6.0, 9.0, 12.0, 15.0] : const [3.5, 4.0, 5.0, 9.0, 13.0, 17.0, 21.0];
  if (fmi < t[0]) return FmiClass.severeDeficit;
  if (fmi < t[1]) return FmiClass.moderateDeficit;
  if (fmi < t[2]) return FmiClass.mildDeficit;
  if (fmi <= t[3]) return FmiClass.normal;
  if (fmi <= t[4]) return FmiClass.excess;
  if (fmi <= t[5]) return FmiClass.obese1;
  if (fmi <= t[6]) return FmiClass.obese2;
  return FmiClass.obese3;
}

/// Kelly 2009 "normal" FMI band, for drawing.
({double min, double max}) kellyNormalFmi(Sex sex) => sex == Sex.male ? (min: 3.0, max: 6.0) : (min: 5.0, max: 9.0);

/// Median FFMI of young adults (18-34 y), Schutz, Kyle & Pichard 2002.
double schutzMedianFfmi(Sex sex) => sex == Sex.male ? 18.9 : 15.4;

// --- Body fat percentage (Gallagher 2000) -------------------------------------

/// % fat predicted at BMI 18.5 / 25 / 30 (Gallagher et al. 2000, white adults).
const _gallagher = {
  Sex.male: [
    [8.5, 21.2, 27.2], // 20-39
    [10.2, 22.9, 28.9], // 40-59
    [11.9, 24.5, 30.5], // 60-79
  ],
  Sex.female: [
    [20.5, 35.0, 41.9],
    [21.3, 35.8, 42.7],
    [22.1, 36.6, 43.5],
  ],
};

enum FatClass { low, healthy, overweight, obese }

class FatPercentRanges {
  const FatPercentRanges(this.lowBelow, this.overweightFrom, this.obeseFrom);
  final double lowBelow, overweightFrom, obeseFrom;
}

/// Null for ages outside 20-79, where the equations were not derived.
FatPercentRanges? gallagherRanges(Sex sex, int age) {
  if (age < 20) return null;
  final band = age < 40 ? 0 : (age < 60 ? 1 : 2);
  final v = _gallagher[sex]![band];
  return FatPercentRanges(v[0], v[1], v[2]);
}

FatClass? gallagherClass(double bodyFatPercent, Sex sex, int age) {
  final r = gallagherRanges(sex, age);
  if (r == null) return null;
  if (bodyFatPercent < r.lowBelow) return FatClass.low;
  if (bodyFatPercent < r.overweightFrom) return FatClass.healthy;
  if (bodyFatPercent < r.obeseFrom) return FatClass.overweight;
  return FatClass.obese;
}

// --- Muscle (EWGSOP2) ----------------------------------------------------------

/// EWGSOP2 (Cruz-Jentoft 2019) low appendicular muscle mass cut-off, kg/m².
double ewgsop2LowAsmi(Sex sex) => sex == Sex.male ? 7.0 : 5.5;

// --- Visceral fat (Samouda 2013) ------------------------------------------------

/// Visceral adipose tissue area (cm², CT-validated), Samouda et al. 2013.
/// Waist: midway between lowest rib and iliac crest. Thigh: proximal, just
/// below the gluteal fold. Developed in French adults 18-78 y.
double samoudaVatCm2({required Sex sex, required double waistCm, required double proximalThighCm, required int age, required double bmi}) =>
    sex == Sex.male ? 6 * waistCm - 4.41 * proximalThighCm + 1.19 * age - 213.65 : 2.15 * waistCm - 3.63 * proximalThighCm + 1.46 * age + 6.22 * bmi - 92.713;

/// CT visceral fat area associated with cardiometabolic risk accumulation
/// (Japan Society for the Study of Obesity 2002; VACATION-J 2010).
const double kVisceralRiskCm2 = 100;

// --- Energy and protein ----------------------------------------------------------

enum ActivityLevel { sedentary, active, veryActive, athlete }

/// Representative PAL values within the FAO/WHO/UNU 2004 bands
/// (sedentary 1.40-1.69, active 1.70-1.99, vigorous 2.00-2.40).
double palFor(ActivityLevel level) => switch (level) {
  ActivityLevel.sedentary => 1.53,
  ActivityLevel.active => 1.76,
  ActivityLevel.veryActive => 2.25,
  ActivityLevel.athlete => 2.25,
};

int dailyEnergyKcal(int bmrKcal, ActivityLevel level) => (bmrKcal * palFor(level)).round();

/// g/day. RDA 0.8 g/kg for sedentary adults; ISSN 2017: 1.4-2.0 g/kg for
/// people who exercise.
({int min, int max}) proteinGramsPerDay(double weightKg, ActivityLevel level) => level == ActivityLevel.sedentary
    ? (min: (0.8 * weightKg).round(), max: (0.8 * weightKg).round())
    : (min: (1.4 * weightKg).round(), max: (2.0 * weightKg).round());
