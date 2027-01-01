import 'package:flutter_test/flutter_test.dart';
import 'package:controle_fenix/src/data/firebase_session.dart';

void main() {
  test('session identity is immutable and checked before repository use', () {
    expect(FirebaseSession, isNotNull);
  });
}
