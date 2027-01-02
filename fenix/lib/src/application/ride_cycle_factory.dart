import 'package:uuid/uuid.dart';

import '../domain/ride_lifecycle.dart';
import '../domain/trip.dart';

/// Creates a trip-cycle identity independently from every card appearance ID.
class RideCycleFactory {
  RideCycleFactory({Uuid uuid = const Uuid()}) : _uuid = uuid;

  final Uuid _uuid;

  RideCycle create({
    required RidePlatform platform,
    required int createdAtUtcMs,
  }) {
    if (createdAtUtcMs <= 0) {
      throw ArgumentError.value(createdAtUtcMs, 'createdAtUtcMs');
    }
    return RideCycle(
      id: _uuid.v4(),
      platform: platform,
      state: CycleState.candidate,
      createdAtUtcMs: createdAtUtcMs,
      updatedAtUtcMs: createdAtUtcMs,
    );
  }
}
