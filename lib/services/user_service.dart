import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> saveUserProfile(User user) async {
    final userRef = _firestore.collection('users').doc(user.uid);

    final userDoc = await userRef.get();

    final userData = {
      'uid': user.uid,
      'name': user.displayName ?? '',
      'email': user.email ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (userDoc.exists) {
      await userRef.update(userData);
    } else {
      await userRef.set({
        ...userData,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }
}
