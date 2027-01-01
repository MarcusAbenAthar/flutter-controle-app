import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/ride_repository.dart';

/// The composition root must supply the concrete repository implementation.
final rideRepositoryProvider = Provider<RideRepository>((ref) {
  throw StateError('RideRepository has not been configured.');
});
