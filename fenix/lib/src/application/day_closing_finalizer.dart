import '../domain/day_closing.dart';
import 'financial_repository.dart';
import 'day_closing_reconciler.dart';

/// Persists a finalized snapshot only after reconciliation is complete.
/// The repository enforces create-only semantics to prevent accidental
/// replacement of a previously finalized day.
class DayClosingFinalizer {
  const DayClosingFinalizer(this._repository);

  final FinancialRepository _repository;

  Future<void> finalize(DayClosingReconciliation reconciliation) async {
    if (!reconciliation.canFinalize) {
      throw StateError(
        'Cannot finalize while data is pending, cached, or unreconciled.',
      );
    }
    final closing = reconciliation.preview.closing;
    closing.validate();
    if (closing.finalOdometerMeters <= 0) {
      throw StateError('A final odometer reading is required.');
    }
    await _repository.putClosing(closing);
  }
}
