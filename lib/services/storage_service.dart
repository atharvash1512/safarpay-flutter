import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<String> uploadCurrentUserProfileImage(File imageFile) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('User not signed in');
    }

    final ref = _storage.ref().child('profile_images').child('${user.uid}.jpg');
    await ref.putFile(
      imageFile,
      SettableMetadata(contentType: 'image/jpeg'),
    );
    return ref.getDownloadURL();
  }

  Future<void> deleteCurrentUserProfileImage() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('User not signed in');
    }

    final ref = _storage.ref().child('profile_images').child('${user.uid}.jpg');
    await ref.delete();
  }
}
