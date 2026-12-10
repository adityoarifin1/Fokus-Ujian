import 'package:flutter/material.dart';
import '../../models/ujian.dart';
import '../../models/soal.dart';
import '../../repositories/ujian_repository.dart';
import '../../repositories/soal_repository.dart';
import 'manajemen_soal_screen.dart';
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart' hide Border;
import 'dart:typed_data';
import 'package:desktop_drop/desktop_drop.dart';


class KelolaUjianScreen extends StatefulWidget {
  final Ujian? ujian;

  const KelolaUjianScreen({super.key, this.ujian});

  @override
  State<KelolaUjianScreen> createState() => _KelolaUjianScreenState();
}

class _KelolaUjianScreenState extends State<KelolaUjianScreen> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _mapelController = TextEditingController();
  final _durasiController = TextEditingController();
  final _kodeController = TextEditingController();
  
  final _ujianRepo = UjianRepository();
  final _soalRepo = SoalRepository();

  bool _isEdit = false;
  List<Soal> _soalList = [];

  @override
  void initState() {
    super.initState();
    if (widget.ujian != null) {
      _isEdit = true;
      _namaController.text = widget.ujian!.namaUjian;
      _mapelController.text = widget.ujian!.mataPelajaran;
      _durasiController.text = widget.ujian!.durasi.toString();
      _kodeController.text = widget.ujian!.kodeUjian;
      _loadSoal();
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _mapelController.dispose();
    _durasiController.dispose();
    _kodeController.dispose();
    super.dispose();
  }

  Future<void> _loadSoal() async {
    if (widget.ujian?.idUjian != null) {
      final list = await _soalRepo.getSoalByUjian(widget.ujian!.idUjian!);
      if (!mounted) return;
      setState(() {
        _soalList = list;
      });
    }
  }

  void _simpan() async {
    if (_formKey.currentState!.validate()) {
      final durasi = int.tryParse(_durasiController.text.trim()) ?? 0;
      if (durasi <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Durasi harus lebih dari 0 menit.')),
        );
        return;
      }

      final kodeUjian = _kodeController.text.trim();
      final existing = await _ujianRepo.getUjianByKode(kodeUjian);
      if (!mounted) return;
      if (existing != null && existing.idUjian != widget.ujian?.idUjian) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kode ujian "$kodeUjian" sudah digunakan.')),
        );
        return;
      }

      final u = Ujian(
        idUjian: widget.ujian?.idUjian,
        namaUjian: _namaController.text.trim(),
        mataPelajaran: _mapelController.text.trim(),
        durasi: durasi,
        tanggal: DateTime.now().toIso8601String(),
        status: widget.ujian?.status ?? 'Draft',
        kodeUjian: kodeUjian,
      );

      try {
        if (_isEdit) {
          await _ujianRepo.updateUjian(u);
        } else {
          await _ujianRepo.insertUjian(u);
        }
        if (mounted) Navigator.pop(context);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menyimpan: $e')),
          );
        }
      }
    }
  }

  void _hapus() async {
    if (_isEdit && widget.ujian?.idUjian != null) {
      await _ujianRepo.deleteUjian(widget.ujian!.idUjian!);
      if (mounted) Navigator.pop(context);
    }
  }

  bool _isDragging = false;

  String _normalizeKunci(String raw) {
    final upper = raw.trim().toUpperCase();
    if (const ['A', 'B', 'C', 'D'].contains(upper)) {
      return upper;
    }
    return 'A';
  }

  Future<void> _processExcelBytes(Uint8List bytes) async {
    try {
      final idUjian = widget.ujian?.idUjian;
      if (idUjian == null) {
        throw StateError('Simpan ujian terlebih dahulu sebelum mengimpor soal.');
      }

      var excel = Excel.decodeBytes(bytes);
      int importedCount = 0;

      for (var table in excel.tables.keys) {
        var sheet = excel.tables[table];
        if (sheet == null) continue;
        
        // Mulai dari row 1 (mengabaikan row 0 sebagai header)
        for (int i = 1; i < sheet.maxRows; i++) {
          var row = sheet.row(i);
          String getStr(int index) {
            if (index >= row.length) return '';
            return row[index]?.value?.toString().trim() ?? '';
          }

          final teksSoal = getStr(0);
          final opsiA = getStr(1);
          final opsiB = getStr(2);
          final opsiC = getStr(3);
          final opsiD = getStr(4);
          final kunci = _normalizeKunci(getStr(5));

          if (teksSoal.isNotEmpty) {
            final s = Soal(
              idUjian: idUjian,
              teksSoal: teksSoal,
              opsiA: opsiA,
              opsiB: opsiB,
              opsiC: opsiC,
              opsiD: opsiD,
              jawabanBenar: kunci,
            );
            await _soalRepo.insertSoal(s);
            importedCount++;
          }
        }
      }
      
      if (!mounted) return;
      if (importedCount == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tidak ada soal ditemukan. Pastikan baris 1 header dan baris 2+ berisi kolom Soal, Opsi A-D, Kunci (A/B/C/D).',
            ),
          ),
        );
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Berhasil mengimpor $importedCount soal dari Excel!')),
      );
      _loadSoal();
    } on UnsupportedError catch (e, st) {
      debugPrint('Error Excel format: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Format file tidak didukung. Pastikan file benar-benar disimpan sebagai .xlsx (bukan .xls atau .csv).',
            ),
          ),
        );
      }
    } catch (e, st) {
      debugPrint('Error Excel: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal impor Excel: $e')),
        );
      }
    }
  }

  Future<void> _importExcel() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.any,
      );

      if (files.isNotEmpty) {
        final file = files.single;
        if (!file.name.toLowerCase().endsWith('.xlsx')) {
          throw Exception('File harus berformat .xlsx');
        }
        await _processExcelBytes(await file.readAsBytes());
      }
    } catch (e, st) {
      if (mounted) {
        debugPrint('Error FilePicker: $e\n$st');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal pilih file: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Kelola Ujian' : 'Buat Ujian Baru'),
        actions: [
          if (_isEdit)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _hapus,
            )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _namaController,
                    decoration: const InputDecoration(labelText: 'Nama Ujian'),
                    validator: (v) => v!.isEmpty ? 'Wajib diisi' : null,
                  ),
                  TextFormField(
                    controller: _mapelController,
                    decoration: const InputDecoration(labelText: 'Mata Pelajaran'),
                    validator: (v) => v!.isEmpty ? 'Wajib diisi' : null,
                  ),
                  TextFormField(
                    controller: _durasiController,
                    decoration: const InputDecoration(labelText: 'Durasi (menit)'),
                    keyboardType: TextInputType.number,
                    validator: (v) => v!.isEmpty ? 'Wajib diisi' : null,
                  ),
                  TextFormField(
                    controller: _kodeController,
                    decoration: const InputDecoration(labelText: 'Kode Ujian'),
                    validator: (v) => v!.isEmpty ? 'Wajib diisi' : null,
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _simpan,
                    child: const Text('Simpan Ujian'),
                  ),
                ],
              ),
            ),
            if (_isEdit) ...[
              const Divider(height: 40),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    const Text('Daftar Soal', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _importExcel,
                          icon: const Icon(Icons.upload_file),
                          label: const Text('Import Excel'),
                        ),
                        ElevatedButton.icon(
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ManajemenSoalScreen(idUjian: widget.ujian!.idUjian!),
                              ),
                            );
                            _loadSoal();
                          },
                          icon: const Icon(Icons.add),
                          label: const Text('Tambah Soal'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              DropTarget(
                onDragEntered: (details) {
                  setState(() => _isDragging = true);
                },
                onDragExited: (details) {
                  setState(() => _isDragging = false);
                },
                onDragDone: (details) async {
                  final messenger = ScaffoldMessenger.of(context);
                  setState(() => _isDragging = false);
                  if (details.files.isNotEmpty) {
                    final file = details.files.first;
                    if (!file.name.toLowerCase().endsWith('.xlsx')) {
                      messenger.showSnackBar(
                        const SnackBar(content: Text('Hanya file .xlsx yang didukung')),
                      );
                      return;
                    }
                    try {
                      final bytes = await file.readAsBytes();
                      await _processExcelBytes(bytes);
                    } catch (e) {
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(content: Text('Gagal membaca file: $e')),
                      );
                    }
                  }
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: _isDragging ? Colors.green.withValues(alpha: 0.1) : Colors.transparent,
                    border: _isDragging 
                      ? Border.all(color: Colors.green, width: 2)
                      : Border.all(color: Colors.transparent, width: 2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: _soalList.isEmpty 
                    ? const Padding(
                        padding: EdgeInsets.all(32.0),
                        child: Center(
                          child: Text(
                            'Belum ada soal. Anda bisa menambahkan soal secara manual atau drag-and-drop file .xlsx ke sini.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _soalList.length,
                        itemBuilder: (itemContext, index) {
                          final soal = _soalList[index];
                          return Card(
                            child: ListTile(
                              title: Text(soal.teksSoal),
                              subtitle: Text('Kunci: ${soal.jawabanBenar}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit),
                                    onPressed: () async {
                                      await Navigator.push(
                                        itemContext,
                                        MaterialPageRoute(
                                          builder: (_) => ManajemenSoalScreen(
                                            idUjian: widget.ujian!.idUjian!,
                                            soal: soal,
                                          ),
                                        ),
                                      );
                                      _loadSoal();
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () async {
                                      final messenger = ScaffoldMessenger.of(itemContext);
                                      final confirm = await showDialog<bool>(
                                        context: itemContext,
                                        builder: (dialogContext) => AlertDialog(
                                          title: const Text('Hapus Soal'),
                                          content: const Text('Apakah Anda yakin ingin menghapus soal ini?'),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(dialogContext, false),
                                              child: const Text('Batal'),
                                            ),
                                            TextButton(
                                              onPressed: () => Navigator.pop(dialogContext, true),
                                              child: const Text('Hapus', style: TextStyle(color: Colors.red)),
                                            ),
                                          ],
                                        ),
                                      );
                                      
                                      if (confirm == true && soal.idSoal != null) {
                                        await _soalRepo.deleteSoal(soal.idSoal!);
                                        if (!mounted) return;
                                        messenger.showSnackBar(
                                          const SnackBar(content: Text('Soal berhasil dihapus')),
                                        );
                                        _loadSoal();
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }
}
