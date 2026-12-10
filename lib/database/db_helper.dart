import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../repositories/admin_repository.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;
  static final RegExp _sha256Pattern = RegExp(r'^[a-f0-9]{64}$');

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('fokusujian.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 4, // Bump version to migrate plaintext guru password on existing DBs
      onConfigure: _onConfigure,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Pertahankan data, migrasi password plaintext yang tersisa menjadi hash SHA-256
    if (oldVersion < 4) {
      final admins = await db.query('admin');
      for (var a in admins) {
        final stored = a['password_hash'] as String? ?? '';
        if (stored.isNotEmpty && !_sha256Pattern.hasMatch(stored)) {
          await db.update(
            'admin',
            {'password_hash': AdminRepository.hashPassword(stored)},
            where: 'id_admin = ?',
            whereArgs: [a['id_admin']],
          );
        }
      }
    }
  }

  Future _createDB(Database db, int version) async {
    const idType = 'INTEGER PRIMARY KEY AUTOINCREMENT';
    const textType = 'TEXT NOT NULL';
    const intType = 'INTEGER NOT NULL';
    const realType = 'REAL NOT NULL';

    await db.execute('''
      CREATE TABLE admin (
        id_admin $idType,
        username $textType,
        password_hash $textType,
        role $textType
      )
    ''');

    // Akun default admin
    await db.insert('admin', {
      'username': 'admin',
      'password_hash': AdminRepository.hashPassword('admin123'),
      'role': 'admin'
    });

    // Akun default guru
    await db.insert('admin', {
      'username': 'guru',
      'password_hash': AdminRepository.hashPassword('guru123'),
      'role': 'guru'
    });

    await db.execute('''
      CREATE TABLE ujian (
        id_ujian $idType,
        nama_ujian $textType,
        mata_pelajaran $textType,
        durasi $intType,
        tanggal $textType,
        status $textType,
        kode_ujian $textType
      )
    ''');

    await db.execute('''
      CREATE TABLE soal (
        id_soal $idType,
        id_ujian $intType,
        teks_soal $textType,
        opsi_a $textType,
        opsi_b $textType,
        opsi_c $textType,
        opsi_d $textType,
        jawaban_benar $textType,
        FOREIGN KEY (id_ujian) REFERENCES ujian (id_ujian) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE peserta (
        id_peserta $idType,
        id_ujian $intType,
        nama $textType,
        kelas $textType,
        identitas $textType,
        FOREIGN KEY (id_ujian) REFERENCES ujian (id_ujian) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE jawaban (
        id_jawaban $idType,
        id_peserta $intType,
        id_soal $intType,
        jawaban $textType,
        waktu_jawab $textType,
        FOREIGN KEY (id_peserta) REFERENCES peserta (id_peserta) ON DELETE CASCADE,
        FOREIGN KEY (id_soal) REFERENCES soal (id_soal) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE pelanggaran (
        id_pelanggaran $idType,
        id_peserta $intType,
        waktu $textType,
        posisi_x $realType,
        posisi_y $realType,
        jenis_pelanggaran $textType,
        FOREIGN KEY (id_peserta) REFERENCES peserta (id_peserta) ON DELETE CASCADE
      )
    ''');
  }

  Future close() async {
    final db = await instance.database;
    db.close();
  }
}
