import '../domain/daily_entry.dart';
import '../domain/day_closing.dart';
import '../domain/finance.dart';
import 'sync_metadata.dart';

/// Synchronization metadata is explicit so pending writes are not presented
/// as server-confirmed data.
class SyncedValue<T> {
  const SyncedValue({
    required this.value,
    required this.isFromCache,
    required this.hasPendingWrites,
  });

  final T value;
  final bool isFromCache;
  final bool hasPendingWrites;
}

/// Persistence boundary for daily ledgers, closings and driver settings.
abstract interface class FinancialRepository {
  Stream<List<SyncedValue<DailyEntry>>> watchEntries();

  Stream<SyncedCollection<SyncedValue<DailyEntry>>> watchEntryCollection();

  Future<void> putEntry(DailyEntry entry);

  Future<void> deleteEntry(String date);

  Stream<List<SyncedValue<DayClosing>>> watchClosings();

  Future<void> putClosing(DayClosing closing);

  Future<void> deleteClosing(String date);

  Stream<SyncedValue<DriverSettings>?> watchSettings();

  Future<void> putSettings(DriverSettings settings);
}
