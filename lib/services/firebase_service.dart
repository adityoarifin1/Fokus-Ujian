import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Mengelola inisialisasi Firebase dan menyediakan akses Cloud Firestore
/// dengan fallback otomatis ke SQLite lokal jika Firebase belum dikonfigurasi.
class FirebaseService {
  static bool _initialized = false;
  static int _idSequence = 0;

  static bool get isReady => _initialized;

  static FirebaseFirestore get firestore => FirebaseFirestore.instance;

  /// Menghasilkan ID integer unik lintas perangkat yang aman untuk SQLite maupun Web JS.
  static int generateSyncId() {
    _idSequence = (_idSequence + 1) % 100;
    return DateTime.now().millisecondsSinceEpoch * 100 + _idSequence;
  }

  /// Menginisialisasi Firebase jika kredensial proyek sudah tersedia.
  static Future<void> initialize() async {
    if (_initialized) return;

    try {
      final options = DefaultFirebaseOptions.currentPlatform;
      final isPlaceholder =
          options.apiKey.startsWith('YOUR_') ||
          options.projectId.startsWith('YOUR_');

      if (!isPlaceholder) {
        await Firebase.initializeApp(options: options);
        _initialized = true;
      } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        // Fallback jika pengguna hanya menambahkan google-services.json di android/app/
        await Firebase.initializeApp();
        _initialized = true;
      }

      if (_initialized) {
        firestore.settings = const Settings(persistenceEnabled: true);
      }
    } catch (e) {
      debugPrint(
        'Firebase belum terkonfigurasi, aplikasi tetap berjalan dengan SQLite lokal: $e',
      );
      _initialized = false;
    }
  }
}
