import '../core/algorithms/evidence.dart';
import '../core/algorithms/wla37.dart';

class Profile {
  const Profile({
    this.id,
    required this.name,
    required this.sex,
    required this.birthDate,
    required this.heightCm,
    required this.activity,
    required this.scaleUserId,
    this.waistCm,
    this.thighCm,
    this.circumferencesDate,
  });

  final int? id;
  final String name;
  final Sex sex;
  final DateTime birthDate;
  final int heightCm;
  final ActivityLevel activity;

  /// Id sent to the scale in the BA profile; the scale caches impedance per id.
  final int scaleUserId;

  /// Optional tape measurements for the Samouda visceral-fat estimate.
  final double? waistCm;
  final double? thighCm;
  final DateTime? circumferencesDate;

  int ageAt(DateTime when) {
    var a = when.year - birthDate.year;
    if (when.month < birthDate.month || (when.month == birthDate.month && when.day < birthDate.day)) a--;
    return a;
  }

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.length == 1 ? parts.first[0] : parts[0][0] + parts[1][0]).toUpperCase();
  }

  Profile copyWith({
    int? id,
    String? name,
    Sex? sex,
    DateTime? birthDate,
    int? heightCm,
    ActivityLevel? activity,
    int? scaleUserId,
    double? waistCm,
    double? thighCm,
    DateTime? circumferencesDate,
  }) => Profile(
    id: id ?? this.id,
    name: name ?? this.name,
    sex: sex ?? this.sex,
    birthDate: birthDate ?? this.birthDate,
    heightCm: heightCm ?? this.heightCm,
    activity: activity ?? this.activity,
    scaleUserId: scaleUserId ?? this.scaleUserId,
    waistCm: waistCm ?? this.waistCm,
    thighCm: thighCm ?? this.thighCm,
    circumferencesDate: circumferencesDate ?? this.circumferencesDate,
  );

  Map<String, Object?> toRow() => {
    'id': id,
    'name': name,
    'sex': sex.index,
    'birth_date': birthDate.millisecondsSinceEpoch,
    'height_cm': heightCm,
    'activity': activity.index,
    'scale_user_id': scaleUserId,
    'waist_cm': waistCm,
    'thigh_cm': thighCm,
    'circumferences_date': circumferencesDate?.millisecondsSinceEpoch,
  };

  static Profile fromRow(Map<String, Object?> r) => Profile(
    id: r['id'] as int,
    name: r['name'] as String,
    sex: Sex.values[r['sex'] as int],
    birthDate: DateTime.fromMillisecondsSinceEpoch(r['birth_date'] as int),
    heightCm: r['height_cm'] as int,
    activity: ActivityLevel.values[r['activity'] as int],
    scaleUserId: r['scale_user_id'] as int,
    waistCm: (r['waist_cm'] as num?)?.toDouble(),
    thighCm: (r['thigh_cm'] as num?)?.toDouble(),
    circumferencesDate: r['circumferences_date'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['circumferences_date'] as int),
  );
}

enum MeasurementSource { live, history }

/// Raw data as received from the scale. Body composition is derived on read,
/// so the whole history benefits from any later algorithm improvement.
class StoredMeasurement {
  const StoredMeasurement({
    this.id,
    required this.profileId,
    required this.takenAt,
    required this.weightKg,
    required this.impedances,
    required this.source,
    this.reusedImpedance = false,
  });

  final int? id;
  final int profileId;
  final DateTime takenAt;
  final double weightKg;
  final List<double> impedances;
  final MeasurementSource source;

  /// True when the scale returned byte-identical impedance to the previous
  /// measurement of this profile (its per-user cache), i.e. composition was not re-measured.
  final bool reusedImpedance;

  bool get hasImpedance => impedances.length == 10 && impedances.every((z) => z > 0);

  Map<String, Object?> toRow() => {
    'id': id,
    'profile_id': profileId,
    'taken_at': takenAt.millisecondsSinceEpoch,
    'weight_kg': weightKg,
    'impedances': impedances.join(','),
    'source': source.index,
    'reused_impedance': reusedImpedance ? 1 : 0,
  };

  static StoredMeasurement fromRow(Map<String, Object?> r) => StoredMeasurement(
    id: r['id'] as int,
    profileId: r['profile_id'] as int,
    takenAt: DateTime.fromMillisecondsSinceEpoch(r['taken_at'] as int),
    weightKg: (r['weight_kg'] as num).toDouble(),
    impedances: (r['impedances'] as String).isEmpty ? const [] : (r['impedances'] as String).split(',').map(double.parse).toList(),
    source: MeasurementSource.values[r['source'] as int],
    reusedImpedance: (r['reused_impedance'] as int) == 1,
  );
}
