import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/financial_repository.dart';

/// The composition root supplies the concrete persistence adapter.
final financialRepositoryProvider = Provider<FinancialRepository>((ref) {
  throw StateError('FinancialRepository has not been configured.');
});
