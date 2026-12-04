import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase/supabase.dart';

abstract class PhotoRepository {
  Future<String> upload(String uid, String path, {required String objectId});
  Future<String> url(String uid, String objectPath);
  Future<void> delete(String uid, String objectPath);
}

class SupabasePhotoRepository implements PhotoRepository {
  SupabasePhotoRepository(this.client, this.auth);

  final SupabaseClient client;
  final FirebaseAuth auth;
  static const bucket = 'plant-photos';

  void _checkOwner(String uid, String objectPath) {
    if (auth.currentUser?.uid != uid ||
        !objectPath.startsWith('$uid/') ||
        objectPath.split('/').any((part) => part == '..' || part.isEmpty)) {
      throw StateError('Photo access requires the matching signed-in account.');
    }
  }

  @override
  Future<String> upload(
    String uid,
    String path, {
    required String objectId,
  }) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(objectId)) {
      throw const FormatException('Invalid photo identifier.');
    }
    final file = File(path);
    if (await file.length() > 10 * 1024 * 1024) {
      throw const FormatException('Photo exceeds 10 MB.');
    }
    final bytes = await file.readAsBytes();
    final png =
        bytes.length >= 8 &&
        bytes[0] == 137 &&
        bytes[1] == 80 &&
        bytes[2] == 78 &&
        bytes[3] == 71 &&
        bytes[4] == 13 &&
        bytes[5] == 10 &&
        bytes[6] == 26 &&
        bytes[7] == 10;
    final jpeg =
        bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255;
    if (!png && !jpeg) {
      throw const FormatException('Choose a JPEG or PNG image up to 10 MB.');
    }
    final objectPath = '$uid/$objectId.${png ? 'png' : 'jpg'}';
    _checkOwner(uid, objectPath);
    await client.storage
        .from(bucket)
        .uploadBinary(
          objectPath,
          bytes,
          fileOptions: FileOptions(
            contentType: png ? 'image/png' : 'image/jpeg',
            upsert: true,
          ),
        );
    _checkOwner(uid, objectPath);
    return objectPath;
  }

  @override
  Future<String> url(String uid, String objectPath) async {
    _checkOwner(uid, objectPath);
    final signed = await client.storage
        .from(bucket)
        .createSignedUrl(objectPath, 3600);
    _checkOwner(uid, objectPath);
    return signed;
  }

  @override
  Future<void> delete(String uid, String objectPath) async {
    _checkOwner(uid, objectPath);
    await client.storage.from(bucket).remove([objectPath]);
  }
}
