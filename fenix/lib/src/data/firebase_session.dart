import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

class FirebaseSession {
  const FirebaseSession({
    required this.uid,
    required this.auth,
    required this.firestore,
  });

  final String uid;
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;

  static Future<FirebaseSession> open() async {
    await (Firebase.apps.isEmpty
        ? Firebase.initializeApp()
        : Future.value(Firebase.app()));

    final auth = FirebaseAuth.instance;
    var user = auth.currentUser;
    if (user == null) {
      user = (await auth.signInAnonymously()).user;
    }
    if (user == null) {
      throw StateError('Firebase Authentication did not return a user.');
    }

    return FirebaseSession(
      uid: user.uid,
      auth: auth,
      firestore: FirebaseFirestore.instance,
    );
  }

  bool get isCurrent => auth.currentUser?.uid == uid;

  void requireCurrent() {
    if (!isCurrent) {
      throw StateError('Firebase user changed; recreate the repository.');
    }
  }
}
