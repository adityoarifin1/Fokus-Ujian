import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../database/db_helper.dart';
import '../models/peserta.dart';
import '../services/firebase_service.dart';

class PesertaRepository {
  static const String _collection = 'peserta';

  Future<void> _cacheLocal(Peserta peserta) async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.insert(
        'peserta',
        peserta.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('Cache lokal peserta dilewati: $e');
    }
  }

  Future<int> insertPeserta(Peserta peserta) async {
    final db = await DatabaseHelper.instance.database;
    if (FirebaseService.isReady) {
      final id = peserta.idPeserta ?? FirebaseService.generateSyncId();
      final synced = Peserta(
        idPeserta: id,
        idUjian: peserta.idUjian,
        nama: peserta.nama,
        kelas: peserta.kelas,
        identitas: peserta.identitas,
      );
      await FirebaseService.firestore
          .collection(_collection)
          .doc(id.toString())
          .set(synced.toMap());
      await _cacheLocal(synced);
      return id;
    }
    return await db.insert('peserta', peserta.toMap());
  }

  Future<Peserta?> getPeserta(int idPeserta) async {
    if (FirebaseService.isReady) {
      try {
        final doc = await FirebaseService.firestore
            .collection(_collection)
            .doc(idPeserta.toString())
            .get();
        if (doc.exists && doc.data() != null) {
          final peserta = Peserta.fromMap(doc.data()!);
          await _cacheLocal(peserta);
          return peserta;
        }
      } catch (e) {
        debugPrint('Fallback SQLite getPeserta: $e');
      }
    }

    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'peserta',
      where: 'id_peserta = ?',
      whereArgs: [idPeserta],
    );
    if (maps.isNotEmpty) {
      return Peserta.fromMap(maps.first);
    }
    return null;
  }

  Future<List<Peserta>> getPesertaByUjian(int idUjian) async {
    if (FirebaseService.isReady) {
      try {
        final snap = await FirebaseService.firestore
            .collection(_collection)
            .where('id_ujian', isEqualTo: idUjian)
            .get();
        final list = snap.docs.map((d) => Peserta.fromMap(d.data())).toList()
          ..sort((a, b) => (b.idPeserta ?? 0).compareTo(a.idPeserta ?? 0));
        for (final peserta in list) {
          await _cacheLocal(peserta);
        }
        return list;
      } catch (e) {
        debugPrint('Fallback SQLite getPesertaByUjian: $e');
      }
    }

    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'peserta',
      where: 'id_ujian = ?',
      whereArgs: [idUjian],
    );
    return maps.map((e) => Peserta.fromMap(e)).toList();
  }
}
