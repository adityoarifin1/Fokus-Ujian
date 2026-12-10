import 'package:flutter/foundation.dart';

import '../database/db_helper.dart';
import '../models/jawaban.dart';
import '../services/firebase_service.dart';

class JawabanRepository {
  static const String _collection = 'jawaban';

  Future<void> _saveLocal(Jawaban jawaban) async {
    try {
      final db = await DatabaseHelper.instance.database;
      final maps = await db.query(
        'jawaban',
        where: 'id_peserta = ? AND id_soal = ?',
        whereArgs: [jawaban.idPeserta, jawaban.idSoal],
      );

      if (maps.isNotEmpty) {
        await db.update(
          'jawaban',
          jawaban.toMap(),
          where: 'id_peserta = ? AND id_soal = ?',
          whereArgs: [jawaban.idPeserta, jawaban.idSoal],
        );
      } else {
        await db.insert('jawaban', jawaban.toMap());
      }
    } catch (e) {
      debugPrint('Cache lokal jawaban dilewati: $e');
    }
  }

  Future<void> saveAnswer(Jawaban jawaban) async {
    await _saveLocal(jawaban);

    if (FirebaseService.isReady) {
      try {
        final docId = '${jawaban.idPeserta}_${jawaban.idSoal}';
        await FirebaseService.firestore
            .collection(_collection)
            .doc(docId)
            .set(jawaban.toMap())
            .timeout(const Duration(seconds: 3));
      } catch (e) {
        debugPrint('Sinkronisasi jawaban ke Firestore tertunda/offline: $e');
      }
    }
  }

  Future<List<Jawaban>> getJawabanPeserta(int idPeserta) async {
    if (FirebaseService.isReady) {
      try {
        final snap = await FirebaseService.firestore
            .collection(_collection)
            .where('id_peserta', isEqualTo: idPeserta)
            .get();
        final list = snap.docs.map((d) => Jawaban.fromMap(d.data())).toList();
        for (final j in list) {
          await _saveLocal(j);
        }
        return list;
      } catch (e) {
        debugPrint('Fallback SQLite getJawabanPeserta: $e');
      }
    }

    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'jawaban',
      where: 'id_peserta = ?',
      whereArgs: [idPeserta],
    );
    return maps.map((e) => Jawaban.fromMap(e)).toList();
  }
}
