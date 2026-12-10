import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../database/db_helper.dart';
import '../models/ujian.dart';
import '../services/firebase_service.dart';

class UjianRepository {
  static const String _collection = 'ujian';

  Future<void> _cacheLocal(Ujian ujian) async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.insert(
        'ujian',
        ujian.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('Cache lokal ujian dilewati: $e');
    }
  }

  Map<String, dynamic> _toCloudMap(Ujian ujian) {
    final map = ujian.toMap();
    map['kode_ujian_lower'] = ujian.kodeUjian.trim().toLowerCase();
    return map;
  }

  Future<int> insertUjian(Ujian ujian) async {
    final db = await DatabaseHelper.instance.database;
    if (FirebaseService.isReady) {
      final id = ujian.idUjian ?? FirebaseService.generateSyncId();
      final synced = Ujian(
        idUjian: id,
        namaUjian: ujian.namaUjian,
        mataPelajaran: ujian.mataPelajaran,
        durasi: ujian.durasi,
        tanggal: ujian.tanggal,
        status: ujian.status,
        kodeUjian: ujian.kodeUjian,
      );
      await FirebaseService.firestore
          .collection(_collection)
          .doc(id.toString())
          .set(_toCloudMap(synced));
      await _cacheLocal(synced);
      return id;
    }
    return await db.insert('ujian', ujian.toMap());
  }

  Future<List<Ujian>> getSemuaUjian() async {
    if (FirebaseService.isReady) {
      try {
        final snap = await FirebaseService.firestore
            .collection(_collection)
            .orderBy('id_ujian', descending: true)
            .get();
        final list = snap.docs.map((d) => Ujian.fromMap(d.data())).toList();
        for (final ujian in list) {
          await _cacheLocal(ujian);
        }
        return list;
      } catch (e) {
        debugPrint('Fallback SQLite getSemuaUjian: $e');
      }
    }

    final db = await DatabaseHelper.instance.database;
    final maps = await db.query('ujian', orderBy: 'id_ujian DESC');
    return maps.map((e) => Ujian.fromMap(e)).toList();
  }

  Future<int> updateUjian(Ujian ujian) async {
    if (FirebaseService.isReady && ujian.idUjian != null) {
      await FirebaseService.firestore
          .collection(_collection)
          .doc(ujian.idUjian.toString())
          .set(_toCloudMap(ujian));
    }
    final db = await DatabaseHelper.instance.database;
    return await db.update(
      'ujian',
      ujian.toMap(),
      where: 'id_ujian = ?',
      whereArgs: [ujian.idUjian],
    );
  }

  Future<int> deleteUjian(int idUjian) async {
    if (FirebaseService.isReady) {
      final fs = FirebaseService.firestore;
      final batch = fs.batch();
      batch.delete(fs.collection(_collection).doc(idUjian.toString()));

      final soalSnap = await fs
          .collection('soal')
          .where('id_ujian', isEqualTo: idUjian)
          .get();
      for (final doc in soalSnap.docs) {
        batch.delete(doc.reference);
      }

      final pesertaSnap = await fs
          .collection('peserta')
          .where('id_ujian', isEqualTo: idUjian)
          .get();
      for (final doc in pesertaSnap.docs) {
        batch.delete(doc.reference);
      }

      await batch.commit();
    }

    final db = await DatabaseHelper.instance.database;
    return await db.delete(
      'ujian',
      where: 'id_ujian = ?',
      whereArgs: [idUjian],
    );
  }

  Future<Ujian?> getUjianByKode(String kodeUjian) async {
    final normalized = kodeUjian.trim().toLowerCase();
    if (FirebaseService.isReady) {
      try {
        final col = FirebaseService.firestore.collection(_collection);
        final snap = await col
            .where('kode_ujian_lower', isEqualTo: normalized)
            .limit(1)
            .get();
        if (snap.docs.isNotEmpty) {
          final ujian = Ujian.fromMap(snap.docs.first.data());
          await _cacheLocal(ujian);
          return ujian;
        }

        // Fallback jika dokumen di Firestore dibuat manual tanpa field kode_ujian_lower
        final allSnap = await col.get();
        for (final doc in allSnap.docs) {
          final ujian = Ujian.fromMap(doc.data());
          if (ujian.kodeUjian.trim().toLowerCase() == normalized) {
            await _cacheLocal(ujian);
            return ujian;
          }
        }
      } catch (e) {
        debugPrint('Fallback SQLite getUjianByKode: $e');
      }
    }

    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'ujian',
      where: 'LOWER(kode_ujian) = LOWER(?)',
      whereArgs: [kodeUjian.trim()],
    );
    if (maps.isNotEmpty) {
      return Ujian.fromMap(maps.first);
    }
    return null;
  }

  Future<int> updateStatusUjian(int idUjian, String status) async {
    if (FirebaseService.isReady) {
      await FirebaseService.firestore
          .collection(_collection)
          .doc(idUjian.toString())
          .update({'status': status});
    }
    final db = await DatabaseHelper.instance.database;
    return await db.update(
      'ujian',
      {'status': status},
      where: 'id_ujian = ?',
      whereArgs: [idUjian],
    );
  }
}
