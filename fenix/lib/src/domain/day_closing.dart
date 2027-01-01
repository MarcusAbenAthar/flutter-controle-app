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

class DayClosing {
  const DayClosing({
    required this.date,
    required this.finalOdometerMeters,
    required this.confirmedAppGross,
    required this.rideCount,
  });

  final String date;
  final int finalOdometerMeters;
  final Money confirmedAppGross;
  final int rideCount;

  void validate() {
    if (!_isValidDate(date) ||
        finalOdometerMeters < 0 ||
        finalOdometerMeters > 2000000 ||
        confirmedAppGross.isNegative ||
        rideCount < 0 ||
        rideCount > 10000) {
      throw ArgumentError('Invalid day closing');
    }
  }
}
