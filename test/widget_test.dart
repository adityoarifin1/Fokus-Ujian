import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flutter_application_1/database/db_helper.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/models/ujian.dart';
import 'package:flutter_application_1/repositories/admin_repository.dart';
import 'package:flutter_application_1/repositories/ujian_repository.dart';
import 'package:flutter_application_1/ui/screens/exam_screen.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;

    // Bersihkan database test sebelumnya agar skema & akun default teruji dari kondisi fresh
    final dbDir = await databaseFactory.getDatabasesPath();
    final dbFile = File(p.join(dbDir, 'fokusujian.db'));
    if (await dbFile.exists()) {
      await dbFile.delete();
    }
    await DatabaseHelper.instance.database;
  });

  test('Edge touch detector triggers only inside margin', () {
    const screenSize = Size(400, 800);
    expect(ExamScreen.isEdgeTouch(const Offset(10, 400), screenSize), isTrue);
    expect(ExamScreen.isEdgeTouch(const Offset(390, 400), screenSize), isTrue);
    expect(ExamScreen.isEdgeTouch(const Offset(200, 12), screenSize), isTrue);
    expect(ExamScreen.isEdgeTouch(const Offset(200, 785), screenSize), isTrue);
    expect(ExamScreen.isEdgeTouch(const Offset(200, 400), screenSize), isFalse);
  });

  test('Default admin and guru credentials are hashed and valid', () async {
    final repo = AdminRepository();
    final admin = await repo.validateLogin('admin', 'admin123');
    final guru = await repo.validateLogin('guru', 'guru123');
    final invalid = await repo.validateLogin('guru', 'salah');

    expect(admin, isNotNull);
    expect(admin!.role, 'admin');
    expect(guru, isNotNull);
    expect(guru!.role, 'guru');
    expect(invalid, isNull);
  });

  test('Ujian lookup by code is case-insensitive and trimmed', () async {
    final ujianRepo = UjianRepository();
    final insertedId = await ujianRepo.insertUjian(
      Ujian(
        namaUjian: 'Ujian Test',
        mataPelajaran: 'Mobile Programming',
        durasi: 30,
        tanggal: '2026-12-10',
        status: 'Aktif',
        kodeUjian: 'FOKUS2026',
      ),
    );
    final found = await ujianRepo.getUjianByKode('  fokus2026 ');
    expect(found, isNotNull);
    expect(found!.kodeUjian, 'FOKUS2026');
    await ujianRepo.deleteUjian(insertedId);
  });

  testWidgets('admin can login and open dashboard', (WidgetTester tester) async {
    await tester.pumpWidget(const FokusUjianApp());

    expect(find.text('Login Pengawas'), findsOneWidget);
    await tester.tap(find.text('Login Pengawas'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('username')), 'admin');
    await tester.enterText(find.byKey(const Key('password')), 'admin123');
    await tester.tap(find.text('Masuk'));

    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Admin'), findsOneWidget);
  });

  testWidgets('guru can login and open dashboard', (WidgetTester tester) async {
    await tester.pumpWidget(const FokusUjianApp());

    await tester.tap(find.text('Login Pengawas'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('username')), 'guru');
    await tester.enterText(find.byKey(const Key('password')), 'guru123');
    await tester.tap(find.text('Masuk'));

    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Guru'), findsOneWidget);
  });
}