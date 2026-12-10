import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../database/db_helper.dart';
import '../models/admin.dart';
import '../services/firebase_service.dart';

class AdminRepository {
  static const String _collection = 'admin';

  static String hashPassword(String passwordPlain) {
    final bytes = utf8.encode(passwordPlain);
    return sha256.convert(bytes).toString();
  }

  Future<void> _cacheLocal(Admin admin) async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.insert(
        'admin',
        admin.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('Cache lokal admin dilewati: $e');
    }
  }

  /// Menambahkan akun default admin & guru ke Firestore jika koleksi masih kosong.
  Future<void> seedDefaultAccountsToCloud() async {
    if (!FirebaseService.isReady) return;
    try {
      final col = FirebaseService.firestore.collection(_collection);
      final snap = await col.limit(1).get();
      if (snap.docs.isEmpty) {
        final admin = Admin(
          idAdmin: 1,
          username: 'admin',
          passwordHash: hashPassword('admin123'),
          role: 'admin',
        );
        final guru = Admin(
          idAdmin: 2,
          username: 'guru',
          passwordHash: hashPassword('guru123'),
          role: 'guru',
        );
        await col.doc('1').set(admin.toMap());
        await col.doc('2').set(guru.toMap());
      }
    } catch (e) {
      debugPrint('Gagal seed akun ke Firestore: $e');
    }
  }

  Future<Admin?> getAdmin(String username) async {
    if (FirebaseService.isReady) {
      try {
        final snap = await FirebaseService.firestore
            .collection(_collection)
            .where('username', isEqualTo: username)
            .limit(1)
            .get();
        if (snap.docs.isNotEmpty) {
          final admin = Admin.fromMap(snap.docs.first.data());
          await _cacheLocal(admin);
          return admin;
        }
      } catch (e) {
        debugPrint('Fallback SQLite getAdmin: $e');
      }
    }

    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'admin',
      where: 'username = ?',
      whereArgs: [username],
    );

    if (maps.isNotEmpty) {
      return Admin.fromMap(maps.first);
    }
    return null;
  }

  Future<Admin?> validateLogin(String username, String passwordPlain) async {
    final admin = await getAdmin(username);
    if (admin != null && admin.passwordHash == hashPassword(passwordPlain)) {
      return admin;
    }
    return null;
  }

  Future<List<Admin>> getAllGuru() async {
    if (FirebaseService.isReady) {
      try {
        final snap = await FirebaseService.firestore
            .collection(_collection)
            .where('role', isEqualTo: 'guru')
            .get();
        final list = snap.docs.map((d) => Admin.fromMap(d.data())).toList();
        for (final guru in list) {
          await _cacheLocal(guru);
        }
        return list;
      } catch (e) {
        debugPrint('Fallback SQLite getAllGuru: $e');
      }
    }

    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'admin',
      where: 'role = ?',
      whereArgs: ['guru'],
    );
    return maps.map((e) => Admin.fromMap(e)).toList();
  }

  Future<int> insertAdmin(Admin admin) async {
    final db = await DatabaseHelper.instance.database;
    if (FirebaseService.isReady) {
      final id = admin.idAdmin ?? FirebaseService.generateSyncId();
      final synced = Admin(
        idAdmin: id,
        username: admin.username,
        passwordHash: admin.passwordHash,
        role: admin.role,
      );
      await FirebaseService.firestore
          .collection(_collection)
          .doc(id.toString())
          .set(synced.toMap());
      await _cacheLocal(synced);
      return id;
    }
    return await db.insert('admin', admin.toMap());
  }

  Future<int> updateAdmin(Admin admin) async {
    if (FirebaseService.isReady && admin.idAdmin != null) {
      await FirebaseService.firestore
          .collection(_collection)
          .doc(admin.idAdmin.toString())
          .set(admin.toMap());
    }
    final db = await DatabaseHelper.instance.database;
    return await db.update(
      'admin',
      admin.toMap(),
      where: 'id_admin = ?',
      whereArgs: [admin.idAdmin],
    );
  }

  Future<int> deleteAdmin(int idAdmin) async {
    if (FirebaseService.isReady) {
      await FirebaseService.firestore
          .collection(_collection)
          .doc(idAdmin.toString())
          .delete();
    }
    final db = await DatabaseHelper.instance.database;
    return await db.delete(
      'admin',
      where: 'id_admin = ?',
      whereArgs: [idAdmin],
    );
  }
}
