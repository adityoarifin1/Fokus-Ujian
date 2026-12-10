import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../database/db_helper.dart';
import '../models/soal.dart';
import '../services/firebase_service.dart';

class SoalRepository {
  static const String _collection = 'soal';

  Future<void> _cacheLocal(Soal soal) async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.insert(
        'soal',
        soal.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('Cache lokal soal dilewati: $e');
    }
  }

  Future<int> insertSoal(Soal soal) async {
    final db = await DatabaseHelper.instance.database;
    if (FirebaseService.isReady) {
      final id = soal.idSoal ?? FirebaseService.generateSyncId();
      final synced = Soal(
        idSoal: id,
        idUjian: soal.idUjian,
        teksSoal: soal.teksSoal,
        opsiA: soal.opsiA,
        opsiB: soal.opsiB,
        opsiC: soal.opsiC,
        opsiD: soal.opsiD,
        jawabanBenar: soal.jawabanBenar,
      );
      await FirebaseService.firestore
          .collection(_collection)
          .doc(id.toString())
          .set(synced.toMap());
      await _cacheLocal(synced);
      return id;
    }
    return await db.insert('soal', soal.toMap());
  }

  Future<List<Soal>> getSoalByUjian(int idUjian) async {
    if (FirebaseService.isReady) {
      try {
        final snap = await FirebaseService.firestore
            .collection(_collection)
            .where('id_ujian', isEqualTo: idUjian)
            .get();
        final list = snap.docs.map((d) => Soal.fromMap(d.data())).toList()
          ..sort((a, b) => (a.idSoal ?? 0).compareTo(b.idSoal ?? 0));
        for (final soal in list) {
          await _cacheLocal(soal);
        }
        return list;
      } catch (e) {
        debugPrint('Fallback SQLite getSoalByUjian: $e');
      }
    }

    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'soal',
      where: 'id_ujian = ?',
      whereArgs: [idUjian],
    );
    return maps.map((e) => Soal.fromMap(e)).toList();
  }

  Future<int> updateSoal(Soal soal) async {
    if (FirebaseService.isReady && soal.idSoal != null) {
      await FirebaseService.firestore
          .collection(_collection)
          .doc(soal.idSoal.toString())
          .set(soal.toMap());
    }
    final db = await DatabaseHelper.instance.database;
    return await db.update(
      'soal',
      soal.toMap(),
      where: 'id_soal = ?',
      whereArgs: [soal.idSoal],
    );
  }

  Future<int> deleteSoal(int idSoal) async {
    if (FirebaseService.isReady) {
      await FirebaseService.firestore
          .collection(_collection)
          .doc(idSoal.toString())
          .delete();
    }
    final db = await DatabaseHelper.instance.database;
    return await db.delete(
      'soal',
      where: 'id_soal = ?',
      whereArgs: [idSoal],
    );
  }
}
