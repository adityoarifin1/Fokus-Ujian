import 'package:flutter/material.dart';
import 'dart:async';
import '../../models/ujian.dart';
import '../../models/soal.dart';
import '../../models/jawaban.dart';
import '../../repositories/soal_repository.dart';
import '../../repositories/jawaban_repository.dart';
import '../../models/pelanggaran.dart';
import '../../repositories/pelanggaran_repository.dart';
import 'hasil_ujian_screen.dart';
import 'warning_screen.dart';
import '../../services/kiosk_mode_service.dart';

class ExamScreen extends StatefulWidget {
  final Ujian ujian;
  final int idPeserta;

  static const double edgeMarginDp = 24.0;

  static bool isEdgeTouch(
    Offset position,
    Size screenSize, {
    double margin = edgeMarginDp,
  }) {
    return position.dx <= margin ||
        position.dx >= screenSize.width - margin ||
        position.dy <= margin ||
        position.dy >= screenSize.height - margin;
  }

  const ExamScreen({super.key, required this.ujian, required this.idPeserta});

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  final _soalRepo = SoalRepository();
  final _jawabanRepo = JawabanRepository();
  final _pelanggaranRepo = PelanggaranRepository();

  List<Soal> _soalList = [];
  Map<int, String> _jawabanPeserta = {}; // Menyimpan sementara jawaban per soal
  int _currentIndex = 0;
  bool _isLoading = true;
  bool _isSubmitting = false;

  Timer? _timer;
  int _sisaWaktuDetik = 0;

  @override
  void initState() {
    super.initState();
    KioskModeService.enable();
    _sisaWaktuDetik = widget.ujian.durasi * 60;
    _loadSoal();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_sisaWaktuDetik > 0) {
        setState(() {
          _sisaWaktuDetik--;
        });
      } else {
        timer.cancel();
        _submitUjian();
      }
    });
  }

  Future<void> _loadSoal() async {
    final list = await _soalRepo.getSoalByUjian(widget.ujian.idUjian!);
    // Tarik jawaban sebelumnya jika ada (opsional jika terputus)
    final jawabanList = await _jawabanRepo.getJawabanPeserta(widget.idPeserta);
    if (!mounted) return;

    Map<int, String> initJawaban = {};
    for (var j in jawabanList) {
      initJawaban[j.idSoal] = j.jawaban;
    }

    setState(() {
      _soalList = list;
      _jawabanPeserta = initJawaban;
      _isLoading = false;
    });

    if (list.isNotEmpty) {
      _startTimer();
    } else {
      KioskModeService.disable();
    }
  }

  Future<void>? _pendingSave;

  void _pilihJawaban(int idSoal, String opsi) {
    setState(() {
      _jawabanPeserta[idSoal] = opsi;
    });
    
    // Simpan ke SQLite secara lokal
    final jwb = Jawaban(
      idPeserta: widget.idPeserta,
      idSoal: idSoal,
      jawaban: opsi,
      waktuJawab: DateTime.now().toIso8601String(),
    );
    _pendingSave = _jawabanRepo.saveAnswer(jwb);
  }

  void _submitUjian() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    if (_pendingSave != null) {
      await _pendingSave;
    }
    _timer?.cancel();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => HasilUjianScreen(
          ujian: widget.ujian,
          idPeserta: widget.idPeserta,
        ),
      ),
    );
  }

  String _formatWaktu(int detik) {
    final m = (detik / 60).floor().toString().padLeft(2, '0');
    final s = (detik % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _timer?.cancel();
    KioskModeService.disable();
    super.dispose();
  }

  bool _isViolationOnCooldown = false;

  void _checkEdgeTouch(PointerDownEvent event) {
    if (_isLoading || _soalList.isEmpty || _isSubmitting) return;
    // Cegah double-trigger pelanggaran dalam waktu singkat (debounce 3 detik)
    if (_isViolationOnCooldown) return;

    final size = MediaQuery.of(context).size;
    final pos = event.position;

    if (ExamScreen.isEdgeTouch(pos, size)) {
      // Aktifkan cooldown
      _isViolationOnCooldown = true;
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) setState(() => _isViolationOnCooldown = false);
      });

      // Log pelanggaran
      final p = Pelanggaran(
        idPeserta: widget.idPeserta,
        waktu: DateTime.now().toIso8601String(),
        posisiX: pos.dx,
        posisiY: pos.dy,
        jenisPelanggaran: 'Edge Touch',
      );
      _pelanggaranRepo.logViolation(p);

      // Navigasi ke peringatan
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const WarningScreen()),
      ).then((_) {
        // Reset cooldown setelah kembali dari warning screen
        if (mounted) setState(() => _isViolationOnCooldown = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const PopScope(
        canPop: false,
        child: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    if (_soalList.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.ujian.namaUjian)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Tidak ada soal dalam ujian ini.'),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Kembali'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final soal = _soalList[_currentIndex];
    final jawabanTerpilih = _jawabanPeserta[soal.idSoal];

    return PopScope(
      canPop: false,
      child: Listener(
        onPointerDown: _checkEdgeTouch,
        child: Scaffold(
          appBar: AppBar(
            title: Text(widget.ujian.namaUjian),
            automaticallyImplyLeading: false, // Matikan tombol back native
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header waktu dan progress
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Sisa waktu: ${_formatWaktu(_sisaWaktuDetik)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                      ),
                      Text('Soal ${_currentIndex + 1}/${_soalList.length}'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: (_currentIndex + 1) / _soalList.length,
                  ),
                  const SizedBox(height: 16),
                  // Area soal & opsi dapat di-scroll agar aman pada layar HP kecil
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${_currentIndex + 1}. ${soal.teksSoal}',
                            style: const TextStyle(fontSize: 18),
                          ),
                          const SizedBox(height: 20),
                          RadioGroup<String>(
                            groupValue: jawabanTerpilih ?? '',
                            onChanged: (val) {
                              if (val != null) _pilihJawaban(soal.idSoal!, val);
                            },
                            child: Column(
                              children: [
                                RadioListTile<String>(
                                  title: Text(soal.opsiA),
                                  value: 'A',
                                ),
                                RadioListTile<String>(
                                  title: Text(soal.opsiB),
                                  value: 'B',
                                ),
                                RadioListTile<String>(
                                  title: Text(soal.opsiC),
                                  value: 'C',
                                ),
                                RadioListTile<String>(
                                  title: Text(soal.opsiD),
                                  value: 'D',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Navigasi
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      ElevatedButton(
                        onPressed: _currentIndex > 0
                            ? () => setState(() => _currentIndex--)
                            : null,
                        child: const Text('Sebelumnya'),
                      ),
                      if (_currentIndex < _soalList.length - 1)
                        ElevatedButton(
                          onPressed: () => setState(() => _currentIndex++),
                          child: const Text('Berikutnya'),
                        )
                      else
                        ElevatedButton(
                          onPressed: _isSubmitting ? null : _submitUjian,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('SUBMIT UJIAN'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
