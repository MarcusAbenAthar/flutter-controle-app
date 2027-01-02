import 'trip.dart';

enum AppearanceRegistration { registered, duplicate, invalid }

/// Deduplicates one visual appearance by its own ID, not by card fingerprint.
/// Identical offers appearing at different moments remain distinct.
class OfferAppearanceDeduplicator {
  final Set<String> _seen = <String>{};

  AppearanceRegistration register(OfferSnapshot offer) {
    final id = offer.appearanceId.trim();
    if (id.isEmpty || offer.captureId.trim().isEmpty) {
      return AppearanceRegistration.invalid;
    }
    return _seen.add(id)
        ? AppearanceRegistration.registered
        : AppearanceRegistration.duplicate;
  }

  bool contains(String appearanceId) => _seen.contains(appearanceId);
}
