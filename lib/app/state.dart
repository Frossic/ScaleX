import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/analysis.dart';
import '../core/scale/protocol.dart';
import '../data/database.dart';
import '../data/models.dart';

final databaseProvider = FutureProvider<AppDatabase>((ref) => AppDatabase.open());

class ProfilesNotifier extends AsyncNotifier<List<Profile>> {
  @override
  Future<List<Profile>> build() async => (await ref.watch(databaseProvider.future)).profiles();

  Future<Profile> save(Profile p) async {
    final db = await ref.read(databaseProvider.future);
    final toSave = p.id == null ? p.copyWith(scaleUserId: await db.nextScaleUserId()) : p;
    final saved = await db.saveProfile(toSave);
    ref.invalidateSelf();
    ref.read(activeProfileIdProvider.notifier).select(saved.id!);
    return saved;
  }

  Future<void> delete(int id) async {
    await (await ref.read(databaseProvider.future)).deleteProfile(id);
    ref.invalidateSelf();
  }
}

final profilesProvider = AsyncNotifierProvider<ProfilesNotifier, List<Profile>>(ProfilesNotifier.new);

class ActiveProfileId extends Notifier<int?> {
  @override
  int? build() => null;
  void select(int id) => state = id;
}

final activeProfileIdProvider = NotifierProvider<ActiveProfileId, int?>(ActiveProfileId.new);

final activeProfileProvider = Provider<Profile?>((ref) {
  final profiles = ref.watch(profilesProvider).value ?? const [];
  if (profiles.isEmpty) return null;
  final id = ref.watch(activeProfileIdProvider);
  return profiles.firstWhere((p) => p.id == id, orElse: () => profiles.first);
});

final measurementsProvider = FutureProvider.family<List<StoredMeasurement>, int>((ref, profileId) async {
  final db = await ref.watch(databaseProvider.future);
  return db.measurements(profileId);
});

/// Reports newest first, each linked to the previous measurement with impedance.
final reportsProvider = FutureProvider.family<List<BodyReport>, int>((ref, profileId) async {
  final profile = (await ref.watch(profilesProvider.future)).firstWhere((p) => p.id == profileId);
  final ms = await ref.watch(measurementsProvider(profileId).future);
  return [
    for (var i = 0; i < ms.length; i++)
      BodyReport.build(
        profile,
        ms[i],
        previous: ms.skip(i + 1).where((m) => m.hasImpedance).cast<StoredMeasurement?>().firstWhere((_) => true, orElse: () => null),
      ),
  ];
});

/// Persists measurements coming from the scale.
class MeasurementRecorder {
  MeasurementRecorder(this.ref);
  final Ref ref;

  Future<StoredMeasurement?> record(Profile profile, Measurement m) async {
    final db = await ref.read(databaseProvider.future);
    final previous = await db.measurements(profile.id!, limit: 20);
    final lastWithImp = previous.where((p) => p.hasImpedance).cast<StoredMeasurement?>().firstWhere((_) => true, orElse: () => null);

    if (m.isHistory) {
      // Offline records carry no user id: keep only those plausibly belonging
      // to this profile (within 7 % of the latest known weight).
      final ref0 = previous.isEmpty ? null : previous.first.weightKg;
      if (ref0 == null || (m.weightKg - ref0).abs() / ref0 > 0.07) return null;
    }

    // The scale resends unacknowledged results, and an offline (A4) copy of a
    // live result may arrive later: treat the same weight and impedance within
    // 3 minutes as the same measurement.
    final when = m.timestamp ?? DateTime.now();
    final duplicate = previous.cast<StoredMeasurement?>().firstWhere(
      (p) =>
          p!.takenAt.difference(when).inSeconds.abs() < 180 &&
          (p.weightKg - m.weightKg).abs() < 0.06 &&
          listEquals(p.impedances, m.hasImpedance ? m.impedances : const <double>[]),
      orElse: () => null,
    );
    if (duplicate != null) return m.isHistory ? null : duplicate;

    final reused = m.hasImpedance && lastWithImp != null && listEquals(lastWithImp.impedances, m.impedances);
    final saved = await db.saveMeasurement(
      StoredMeasurement(
        profileId: profile.id!,
        takenAt: m.timestamp ?? DateTime.now(),
        weightKg: m.weightKg,
        impedances: m.hasImpedance ? m.impedances : const [],
        source: m.isHistory ? MeasurementSource.history : MeasurementSource.live,
        reusedImpedance: reused,
      ),
    );
    ref.invalidate(measurementsProvider(profile.id!));
    return saved;
  }
}

final measurementRecorderProvider = Provider((ref) => MeasurementRecorder(ref));
