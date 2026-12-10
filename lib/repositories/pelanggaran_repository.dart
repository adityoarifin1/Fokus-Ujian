import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../database/db_helper.dart';
import '../models/pelanggaran.dart';
import '../services/firebase_service.dart';

class PelanggaranRepository {
  static const String _collection = 'pelanggaran';

  Future<void> _cacheLocal(Pelanggaran p) async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.insert(
        'pelanggaran',
        p.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('Cache lokal pelanggaran dilewati: $e');
    }
  }

  Future<int> logViolation(Pelanggaran p) async {
    final db = await DatabaseHelper.instance.database;
    if (FirebaseService.isReady) {
      final id = p.idPelanggaran ?? FirebaseService.generateSyncId();
      final synced = Pelanggaran(
        idPelanggaran: id,
        idPeserta: p.idPeserta,
        waktu: p.waktu,
        posisiX: p.posisiX,
        posisiY: p.posisiY,
        jenisPelanggaran: p.jenisPelanggaran,
      );
      await _cacheLocal(synced);
      try {
        await FirebaseService.firestore
            .collection(_collection)
            .doc(id.toString())
            .set(synced.toMap());
      } catch (e) {
        debugPrint('Gagal mengirim log pelanggaran ke Firestore: $e');
      }
      return id;
    }
    return await db.insert('pelanggaran', p.toMap());
  }

  Future<List<Pelanggaran>> getPelanggaranPeserta(int idPeserta) async {
    if (FirebaseService.isReady) {
      try {
        final snap = await FirebaseService.firestore
            .collection(_collection)
            .where('id_peserta', isEqualTo: idPeserta)
            .get();
        final list = snap.docs
            .map((d) => Pelanggaran.fromMap(d.data()))
            .toList()
          ..sort((a, b) => a.waktu.compareTo(b.waktu));
        for (final p in list) {
          await _cacheLocal(p);
        }
        return list;
      } catch (e) {
        debugPrint('Fallback SQLite getPelanggaranPeserta: $e');
      }
    }

    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'pelanggaran',
      where: 'id_peserta = ?',
      whereArgs: [idPeserta],
    );
    return maps.map((e) => Pelanggaran.fromMap(e)).toList();
  }
}
