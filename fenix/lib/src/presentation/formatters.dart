import '../domain/money.dart';

String formatMoney(Money money) {
  final absolute = money.cents.abs();
  final whole = absolute ~/ 100;
  final cents = (absolute % 100).toString().padLeft(2, '0');
  final digits = whole.toString();
  final groups = <String>[];
  for (var end = digits.length; end > 0; end -= 3) {
    final start = end - 3 < 0 ? 0 : end - 3;
    groups.insert(0, digits.substring(start, end));
  }
  return '${money.isNegative ? '-' : ''}R\$ ${groups.join('.')},$cents';
}

String formatDistance(int meters) {
  if (meters <= 0) return '—';
  final tenths = (meters + 50) ~/ 100;
  return '${tenths ~/ 10},${tenths % 10} km';
}

String formatDuration(int seconds) {
  if (seconds <= 0) return '—';
  final minutes = seconds ~/ 60;
  final hours = minutes ~/ 60;
  final remainingMinutes = minutes % 60;
  if (hours > 0) return '${hours}h ${remainingMinutes}min';
  return '${minutes}min';
}
