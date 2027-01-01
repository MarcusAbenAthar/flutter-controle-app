import 'money.dart';

bool _isValidDate(String value) {
  final match = RegExp(r'^([0-9]{4})-([0-9]{2})-([0-9]{2})$')
      .firstMatch(value);
  if (match == null) return false;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final parsed = DateTime.tryParse(value);
  return parsed != null &&
      parsed.year == year &&
      parsed.month == month &&
      parsed.day == day;
}

/// Financial day record. All currency is stored in integer cents.
class DailyEntry {
  const DailyEntry({
    required this.date,
    required this.appGross,
    required this.privateAndBonusIncome,
    required this.fuelExpense,
    required this.foodExpense,
    required this.otherExpense,
    required this.odometerDistanceMeters,
    required this.appTripDistanceMeters,
    required this.manualDistance,
    this.importedSource = '',
  });

  final String date;
  final Money appGross;
  final Money privateAndBonusIncome;
  final Money fuelExpense;
  final Money foodExpense;
  final Money otherExpense;
  final int odometerDistanceMeters;
  final int appTripDistanceMeters;
  final bool manualDistance;
  final String importedSource;

  void validate() {
    if (!_isValidDate(date) ||
        odometerDistanceMeters < 0 ||
        appTripDistanceMeters < 0 ||
        appTripDistanceMeters > 2000000 ||
        odometerDistanceMeters > 2000000 ||
        appGross.isNegative ||
        privateAndBonusIncome.isNegative ||
        fuelExpense.isNegative ||
        foodExpense.isNegative ||
        otherExpense.isNegative ||
        importedSource.length > 40) {
      throw ArgumentError('Invalid daily entry');
    }
  }

  Money get gross => appGross + privateAndBonusIncome;
  Money get expenses => fuelExpense + foodExpense + otherExpense;
  Money get net => gross - expenses;
  bool get isOperationallyComplete => odometerDistanceMeters > 0;
}
