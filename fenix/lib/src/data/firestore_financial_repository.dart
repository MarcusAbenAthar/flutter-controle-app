import 'package:cloud_firestore/cloud_firestore.dart';

import '../application/financial_repository.dart';
import '../application/sync_metadata.dart';
import '../domain/daily_entry.dart';
import '../domain/day_closing.dart';
import '../domain/finance.dart';
import '../domain/money.dart';
import 'firebase_session.dart';

/// Firestore-backed daily ledgers, closings and driver configuration.
/// Document IDs are stable business keys, making retries idempotent.
class FirestoreFinancialRepository implements FinancialRepository {
  FirestoreFinancialRepository(this._session);

  final FirebaseSession _session;

  DocumentReference<Map<String, dynamic>> get _root {
    _session.requireCurrent();
    return _session.firestore.collection('usuarios').doc(_session.uid);
  }

  CollectionReference<Map<String, dynamic>> get _entries =>
      _root.collection('lancamentos');

  CollectionReference<Map<String, dynamic>> get _closings =>
      _root.collection('fechamentos');

  DocumentReference<Map<String, dynamic>> get _settings =>
      _root.collection('config').doc('motorista');

  @override
  Stream<List<SyncedValue<DailyEntry>>> watchEntries() =>
      watchEntryCollection().map((snapshot) => snapshot.values);

  @override
  Stream<SyncedCollection<SyncedValue<DailyEntry>>> watchEntryCollection() {
    return _entries
        .orderBy('date', descending: true)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) {
          final values = snapshot.docs
              .map(
                (doc) => SyncedValue(
                  value: _decodeEntry(doc.id, doc.data()),
                  isFromCache: snapshot.metadata.isFromCache,
                  hasPendingWrites: doc.metadata.hasPendingWrites,
                ),
              )
              .toList(growable: false);
          return SyncedCollection(
            values: values,
            isFromCache: snapshot.metadata.isFromCache,
            hasPendingWrites: snapshot.metadata.hasPendingWrites,
          );
        });
  }

  @override
  Future<void> putEntry(DailyEntry entry) async {
    entry.validate();
    await _entries.doc(entry.date).set(_encodeEntry(entry));
  }

  @override
  Future<void> deleteEntry(String date) async {
    _validateDate(date);
    await _entries.doc(date).delete();
  }

  @override
  Stream<List<SyncedValue<DayClosing>>> watchClosings() => _closings
      .orderBy('date', descending: true)
      .snapshots(includeMetadataChanges: true)
      .map(
        (snapshot) => snapshot.docs
            .map(
              (doc) => SyncedValue(
                value: _decodeClosing(doc.id, doc.data()),
                isFromCache: snapshot.metadata.isFromCache,
                hasPendingWrites: doc.metadata.hasPendingWrites,
              ),
            )
            .toList(growable: false),
      );

  @override
  Future<void> putClosing(DayClosing closing) async {
    closing.validate();
    final reference = _closings.doc(closing.date);
    await _session.firestore.runTransaction((transaction) async {
      final existing = await transaction.get(reference);
      final expected = _encodeClosing(closing);
      if (existing.exists) {
        final stored = existing.data()!;
        final isSameSnapshot = expected.entries.every(
          (entry) => stored[entry.key] == entry.value,
        );
        if (isSameSnapshot) return;
        throw StateError(
          'Day already finalized. Reopen it explicitly before replacing.',
        );
      }
      transaction.set(reference, expected);
    });
  }

  @override
  Future<void> deleteClosing(String date) async {
    _validateDate(date);
    await _closings.doc(date).delete();
  }

  @override
  Stream<SyncedValue<DriverSettings>?> watchSettings() =>
      _settings.snapshots(includeMetadataChanges: true).map((snapshot) {
        if (!snapshot.exists) return null;
        return SyncedValue(
          value: _decodeSettings(snapshot.data()!),
          isFromCache: snapshot.metadata.isFromCache,
          hasPendingWrites: snapshot.metadata.hasPendingWrites,
        );
      });

  @override
  Future<void> putSettings(DriverSettings settings) async {
    settings.validate();
    await _settings.set(_encodeSettings(settings));
  }

  Map<String, dynamic> _encodeEntry(DailyEntry entry) => {
    'schemaVersion': 1,
    'date': entry.date,
    'appGrossCents': entry.appGross.cents,
    'privateAndBonusIncomeCents': entry.privateAndBonusIncome.cents,
    'fuelExpenseCents': entry.fuelExpense.cents,
    'foodExpenseCents': entry.foodExpense.cents,
    'otherExpenseCents': entry.otherExpense.cents,
    'odometerDistanceMeters': entry.odometerDistanceMeters,
    'appTripDistanceMeters': entry.appTripDistanceMeters,
    'manualDistance': entry.manualDistance,
    'importedSource': entry.importedSource,
  };

  DailyEntry _decodeEntry(String id, Map<String, dynamic> data) {
    if (data['schemaVersion'] != 1 || data['date'] != id) {
      throw FormatException('Invalid daily entry document: $id');
    }
    final entry = DailyEntry(
      date: id,
      appGross: Money(data['appGrossCents'] as int),
      privateAndBonusIncome: Money(data['privateAndBonusIncomeCents'] as int),
      fuelExpense: Money(data['fuelExpenseCents'] as int),
      foodExpense: Money(data['foodExpenseCents'] as int),
      otherExpense: Money(data['otherExpenseCents'] as int),
      odometerDistanceMeters: data['odometerDistanceMeters'] as int,
      appTripDistanceMeters: data['appTripDistanceMeters'] as int,
      manualDistance: data['manualDistance'] as bool,
      importedSource: data['importedSource'] as String? ?? '',
    );
    entry.validate();
    return entry;
  }

  Map<String, dynamic> _encodeClosing(DayClosing closing) => {
    'schemaVersion': 3,
    'date': closing.date,
    'finalOdometerMeters': closing.finalOdometerMeters,
    'initialOdometerMeters': closing.initialOdometerMeters,
    'confirmedAppGrossCents': closing.confirmedAppGross.cents,
    'confirmedPrivateGrossCents': closing.confirmedPrivateGross.cents,
    'manualAdditionalIncomeCents': closing.manualAdditionalIncome.cents,
    'expensesCents': closing.expenses.cents,
    'rideCount': closing.rideCount,
    'totalRideDistanceMeters': closing.totalRideDistanceMeters,
    'appTripDistanceMeters': closing.appTripDistanceMeters,
  };

  DayClosing _decodeClosing(String id, Map<String, dynamic> data) {
    if ((data['schemaVersion'] != 1 &&
            data['schemaVersion'] != 2 &&
            data['schemaVersion'] != 3) ||
        data['date'] != id) {
      throw FormatException('Invalid day closing document: $id');
    }
    final version = data['schemaVersion'] as int;
    final closing = DayClosing(
      date: id,
      finalOdometerMeters: data['finalOdometerMeters'] as int,
      initialOdometerMeters: version < 3
          ? 0
          : data['initialOdometerMeters'] as int,
      confirmedAppGross: Money(data['confirmedAppGrossCents'] as int),
      confirmedPrivateGross: Money(
        version == 1 ? 0 : data['confirmedPrivateGrossCents'] as int,
      ),
      manualAdditionalIncome: Money(
        version == 1 ? 0 : data['manualAdditionalIncomeCents'] as int,
      ),
      expenses: Money(version == 1 ? 0 : data['expensesCents'] as int),
      rideCount: data['rideCount'] as int,
      totalRideDistanceMeters: version == 1
          ? 0
          : data['totalRideDistanceMeters'] as int,
      appTripDistanceMeters: version == 1
          ? 0
          : data['appTripDistanceMeters'] as int,
    );
    closing.validate();
    return closing;
  }

  Map<String, dynamic> _encodeSettings(DriverSettings settings) => {
    'schemaVersion': 1,
    'vehicleCostPerWeekCents': settings.vehicleCostPerWeek.cents,
    'distanceBudgetPerWeekMeters': settings.distanceBudgetPerWeekMeters,
    'fuelPricePerLitreCents': settings.fuelPricePerLitre.cents,
    'valuePerMinuteCents': settings.valuePerMinute.cents,
    'consumptionMilliKmPerLitre': settings.consumptionMilliKmPerLitre,
    'dailyNetTargetCents': settings.dailyNetTarget.cents,
    'vehiclePaymentWeekday': settings.vehiclePaymentWeekday,
  };

  DriverSettings _decodeSettings(Map<String, dynamic> data) {
    if (data['schemaVersion'] != 1) {
      throw const FormatException('Unsupported driver settings schema.');
    }
    final settings = DriverSettings(
      vehicleCostPerWeek: Money(data['vehicleCostPerWeekCents'] as int),
      distanceBudgetPerWeekMeters: data['distanceBudgetPerWeekMeters'] as int,
      fuelPricePerLitre: Money(data['fuelPricePerLitreCents'] as int),
      valuePerMinute: Money(data['valuePerMinuteCents'] as int? ?? 0),
      consumptionMilliKmPerLitre: data['consumptionMilliKmPerLitre'] as int,
      dailyNetTarget: Money(data['dailyNetTargetCents'] as int),
      vehiclePaymentWeekday: data['vehiclePaymentWeekday'] as int,
    );
    settings.validate();
    return settings;
  }

  void _validateDate(String date) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
      throw ArgumentError.value(date, 'date', 'Expected yyyy-MM-dd');
    }
  }
}
