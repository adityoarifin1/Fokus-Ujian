import 'package:flutter/material.dart';
import '../../models/ujian.dart';
import '../../models/peserta.dart';
import '../../models/pelanggaran.dart';
import '../../repositories/peserta_repository.dart';
import '../../repositories/pelanggaran_repository.dart';
import '../../repositories/jawaban_repository.dart';
import '../../repositories/soal_repository.dart';

class MonitoringUjianScreen extends StatefulWidget {
  final Ujian ujian;

  const MonitoringUjianScreen({super.key, required this.ujian});

  @override
  State<MonitoringUjianScreen> createState() => _MonitoringUjianScreenState();
}

class _MonitoringUjianScreenState extends State<MonitoringUjianScreen> {
  final _pesertaRepo = PesertaRepository();
  final _pelanggaranRepo = PelanggaranRepository();
  final _jawabanRepo = JawabanRepository();
  final _soalRepo = SoalRepository();

  List<Peserta> _pesertaList = [];
  Map<int, List<Pelanggaran>> _pelanggaranMap = {};
  Map<int, double> _nilaiPeserta = {};
  Map<int, bool> _hasJawaban = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    final soalList = await _soalRepo.getSoalByUjian(widget.ujian.idUjian!);
    final kunciJawaban = {for (var s in soalList) s.idSoal!: s.jawabanBenar};

    final list = await _pesertaRepo.getPesertaByUjian(widget.ujian.idUjian!);
    Map<int, List<Pelanggaran>> pelanggaranMap = {};
    Map<int, double> nilai = {};
    Map<int, bool> hasJwb = {};

    for (var p in list) {
      final pelanggaran = await _pelanggaranRepo.getPelanggaranPeserta(p.idPeserta!);
      pelanggaranMap[p.idPeserta!] = pelanggaran;

      // Hitung nilai peserta
      final jawabanList = await _jawabanRepo.getJawabanPeserta(p.idPeserta!);
      hasJwb[p.idPeserta!] = jawabanList.isNotEmpty;
      final jawabanPeserta = {for (var j in jawabanList) j.idSoal: j.jawaban};
      int benar = 0;
      for (var soal in soalList) {
        final jwb = jawabanPeserta[soal.idSoal];
        final kunci = kunciJawaban[soal.idSoal];
        if (jwb != null && kunci != null && jwb.toUpperCase() == kunci.toUpperCase()) {
          benar++;
        }
      }
      nilai[p.idPeserta!] = soalList.isNotEmpty ? (benar / soalList.length) * 100 : 0.0;
    }

    if (!mounted) return;
    setState(() {
      _pesertaList = list;
      _pelanggaranMap = pelanggaranMap;
      _nilaiPeserta = nilai;
      _hasJawaban = hasJwb;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Monitoring: ${widget.ujian.namaUjian}'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _pesertaList.isEmpty
              ? const Center(child: Text('Belum ada peserta yang mengikuti ujian ini.'))
              : ListView.builder(
                  itemCount: _pesertaList.length,
                  itemBuilder: (context, index) {
                    final p = _pesertaList[index];
                    final pelanggaranList = _pelanggaranMap[p.idPeserta] ?? [];
                    final pCount = pelanggaranList.length;
                    final hasAnswered = _hasJawaban[p.idPeserta] ?? false;
                    final nilai = _nilaiPeserta[p.idPeserta] ?? 0.0;

                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: !hasAnswered
                              ? Colors.grey
                              : (nilai >= 75 ? Colors.green : Colors.orange),
                          child: Text(
                            hasAnswered ? nilai.toStringAsFixed(0) : '-',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                        title: Text(p.nama, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Kelas: ${p.kelas} | NIS: ${p.identitas}'),
                        trailing: pCount > 0
                            ? Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade100,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.red),
                                ),
                                child: Text(
                                  '$pCount ⚠',
                                  style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                                ),
                              )
                            : Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade100,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.green),
                                ),
                                child: const Text('Aman ✓',
                                    style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                              ),
                        onTap: () => _showDetailDialog(p, pelanggaranList, nilai, hasAnswered),
                      ),
                    );
                  },
                ),
    );
  }

  void _showDetailDialog(
    Peserta p,
    List<Pelanggaran> pelanggaranList,
    double nilai,
    bool hasAnswered,
  ) {
    final pelanggaranCount = pelanggaranList.length;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Detail: ${p.nama}'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Identitas / NIS: ${p.identitas}'),
                Text('Kelas: ${p.kelas}'),
                const Divider(),
                Row(
                  children: [
                    const Text('Nilai Akhir: ', style: TextStyle(fontWeight: FontWeight.bold)),
                    Text(
                      hasAnswered ? nilai.toStringAsFixed(0) : '-',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                        color: !hasAnswered
                            ? Colors.grey
                            : (nilai >= 75 ? Colors.green : Colors.red),
                      ),
                    ),
                    if (hasAnswered)
                      Text(
                        nilai >= 75 ? ' (LULUS)' : ' (TIDAK LULUS)',
                        style: TextStyle(color: nilai >= 75 ? Colors.green : Colors.red),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Total Pelanggaran (Edge Touch): $pelanggaranCount',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: pelanggaranCount > 0 ? Colors.red : Colors.green,
                  ),
                ),
                if (pelanggaranList.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text('Riwayat Pelanggaran:', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  ...pelanggaranList.map(
                    (log) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '• ${log.jenisPelanggaran} (${log.posisiX.toStringAsFixed(0)}, ${log.posisiY.toStringAsFixed(0)}) — ${log.waktu}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('TUTUP'),
          )
        ],
      ),
    );
  }
}
