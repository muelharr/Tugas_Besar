import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../data/preferensi.dart';
import '../data/stok_repository.dart';

class PindaiPage extends StatefulWidget {
  const PindaiPage({super.key});

  @override
  State<PindaiPage> createState() => _PindaiPageState();
}

class _PindaiPageState extends State<PindaiPage> {
  final MobileScannerController _kontrol = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final _repo = StokRepository.instance;
  final _pref = Preferensi();

  final List<String> _hasilPindai = [];
  String _gudang = 'GD-BDG';
  DateTime _terakhir = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _muatGudang();
  }

  Future<void> _muatGudang() async {
    final gudang = await _pref.ambilGudangTerakhir();
    if (!mounted) return;
    setState(() => _gudang = gudang);
  }

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  Future<void> _prosesKode(String nilai) async {
    final teks = nilai.trim();
    if (teks.isEmpty) return;

    final bagian = teks.split(';');
    final kodeBarang = bagian[0].trim().toUpperCase();
    final namaBarang = (bagian.length > 1 && bagian[1].trim().isNotEmpty)
        ? bagian[1].trim()
        : 'Barang $kodeBarang';

    final stok = await _repo.tambahStokDariPindai(
      kodeBarang: kodeBarang,
      namaBarang: namaBarang,
      kodeGudang: _gudang,
    );
    if (!mounted) return;
    setState(
      () => _hasilPindai.insert(
        0,
        '${stok.kodeBarang} - ${stok.namaBarang} (${stok.jumlah} unit)',
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Stok ${stok.kodeBarang} di $_gudang menjadi ${stok.jumlah} unit',
        ),
      ),
    );
  }

  void _onDeteksi(BarcodeCapture capture) {
    final sekarang = DateTime.now();
    if (sekarang.difference(_terakhir) < const Duration(milliseconds: 800)) {
      return; // peredam pengulangan
    }
    _terakhir = sekarang;

    for (final kode in capture.barcodes) {
      final nilai = kode.rawValue;
      if (nilai == null) continue;
      _prosesKode(nilai);
      break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pindai Kode Barang'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on),
            onPressed: () => _kontrol.toggleTorch(),
          ),
          IconButton(
            icon: const Icon(Icons.cameraswitch),
            onPressed: () => _kontrol.switchCamera(),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 280,
            child: MobileScanner(
              controller: _kontrol,
              onDetect: _onDeteksi,
              errorBuilder: (context, error) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Kamera tidak dapat diakses.\n'
                    'Pastikan izin kamera telah diberikan pada browser.\n'
                    '(${error.errorCode})',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Gudang aktif: $_gudang | Barang terpindai: ${_hasilPindai.length}',
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _hasilPindai.length,
              itemBuilder: (context, i) => ListTile(
                leading: const Icon(Icons.qr_code_2),
                title: Text(_hasilPindai[i]),
                subtitle: Text(
                  'Urutan bongkar muat ke-${_hasilPindai.length - i}',
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_pindai',
        onPressed: () => Navigator.pop(context, _hasilPindai),
        icon: const Icon(Icons.check),
        label: const Text('Selesai'),
      ),
    );
  }
}
