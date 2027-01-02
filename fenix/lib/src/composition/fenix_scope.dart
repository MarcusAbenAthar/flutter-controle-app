import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../application/native_offer_queue_processor.dart';
import '../data/durable_offer_read_store.dart';
import '../data/firebase_session.dart';
import '../data/firestore_financial_repository.dart';
import '../data/firestore_ride_repository.dart';
import '../platform/native_reader_gateway.dart';
import '../presentation/financial_providers.dart';
import '../presentation/ride_providers.dart';

/// Application composition root: concrete infrastructure is bound here,
/// outside the presentation widgets.
///
/// On startup it recovers the native reader queue: events persisted but not
/// yet acknowledged (crash between persist and ACK) are drained idempotently
/// before any new acknowledgement is issued.
class FenixScope extends StatefulWidget {
  const FenixScope({
    required this.session,
    required this.child,
    this.queueProcessor,
    super.key,
  });

  final FirebaseSession session;
  final Widget child;

  /// Injectable for tests; production builds the durable processor.
  final NativeOfferQueueProcessor? queueProcessor;

  @override
  State<FenixScope> createState() => _FenixScopeState();
}

class _FenixScopeState extends State<FenixScope> {
  @override
  void initState() {
    super.initState();
    unawaited(_recoverQueue());
  }

  Future<void> _recoverQueue() async {
    try {
      final processor = widget.queueProcessor ?? await _buildProcessor();
      await processor.drain(
        nowUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      );
    } catch (_) {
      // Queue stays unacknowledged on failure; next startup retries.
      // Never acknowledge what was not durably persisted.
    }
  }

  Future<NativeOfferQueueProcessor> _buildProcessor() async {
    final dir = await getApplicationSupportDirectory();
    final store = DurableOfferReadStore(
      File('${dir.path}/offer_read_results.json'),
    );
    return NativeOfferQueueProcessor(
      queue: const NativeReaderGateway(),
      persist: store.persist,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        rideRepositoryProvider.overrideWithValue(
          FirestoreRideRepository(widget.session),
        ),
        financialRepositoryProvider.overrideWithValue(
          FirestoreFinancialRepository(widget.session),
        ),
      ],
      child: widget.child,
    );
  }
}
