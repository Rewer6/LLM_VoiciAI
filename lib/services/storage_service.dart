import 'dart:convert';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show debugPrint;

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  void _log(String msg) => debugPrint('[Storage] $msg');

  Future<String?> uploadBase64Image(String base64Data, String uid) async {
    try {
      final bytes = base64Decode(base64Data);
      _log('upload attempt: ${bytes.length} bytes, uid=$uid');

      final fileName = '${DateTime.now().millisecondsSinceEpoch}.png';
      final ref = _storage.ref().child('images/$uid/$fileName');
      final metadata = SettableMetadata(contentType: 'image/png');

      final task = ref.putData(bytes, metadata);

      // Log every state transition so we can see exactly what happens on Windows.
      task.snapshotEvents.listen((snapshot) {
        _log('state=${snapshot.state} '
            'bytes=${snapshot.bytesTransferred}/${snapshot.totalBytes}');
      });

      final snapshot = await task;
      _log('final state: ${snapshot.state}');

      if (snapshot.state != TaskState.success) {
        _log('upload did not complete successfully — skipping getDownloadURL');
        return null;
      }

      final url = await snapshot.ref.getDownloadURL();
      _log('uploaded $fileName → $url');
      return url;
    } catch (e) {
      _log('upload error: $e');
      return null;
    }
  }
}
