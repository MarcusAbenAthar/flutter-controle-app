import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/firebase_session.dart';
import '../data/firestore_financial_repository.dart';
import '../data/firestore_ride_repository.dart';
import '../presentation/financial_providers.dart';
import '../presentation/ride_providers.dart';

/// Application composition root: concrete infrastructure is bound here,
/// outside the presentation widgets.
class FenixScope extends StatelessWidget {
  const FenixScope({required this.session, required this.child, super.key});

  final FirebaseSession session;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        rideRepositoryProvider.overrideWithValue(
          FirestoreRideRepository(session),
        ),
        financialRepositoryProvider.overrideWithValue(
          FirestoreFinancialRepository(session),
        ),
      ],
      child: child,
    );
  }
}
