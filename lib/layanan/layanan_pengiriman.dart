mixin Terlacak {
  final List<String> _riwayat = [];

  List<String> get riwayat => List.unmodifiable(_riwayat);

  void catatPosisi(String lokasi) {
    final waktu = DateTime.now().toIso8601String().substring(11, 16);
    _riwayat.add('[$waktu] $lokasi');
  }

  String posisiTerakhir() =>
      _riwayat.isEmpty ? 'Belum ada data posisi' : _riwayat.last;
}

mixin Terasuransi {
  double persentasePremi = 0.005; // 0.5% dari nilai barang

  double hitungPremi(double nilaiBarang) => nilaiBarang * persentasePremi;
}

abstract class LayananPengiriman {
  final String kodeLayanan;
  final double jarakKm;
  final double beratKg;

  LayananPengiriman({
    required this.kodeLayanan,
    required this.jarakKm,
    required this.beratKg,
  });

  /// Wajib diisi oleh setiap moda pengiriman.
  double hitungTarif();

  /// Wajib diisi oleh setiap moda pengiriman.
  int estimasiHari();

  /// Implementasi umum yang diwarisi seluruh turunan.
  String ringkasan() {
    final tarif = hitungTarif().toStringAsFixed(0);
    return '$kodeLayanan | ${jarakKm.toStringAsFixed(0)} km | '
        '${beratKg.toStringAsFixed(1)} kg | Rp$tarif | ${estimasiHari()} hari';
  }
}

class HasilSimulasiLayanan {
  final String kodeLayanan;
  final double tarif;
  final double premi;
  final int estimasiHari;
  final String? kotaTujuan;
  final double? beratKg;

  const HasilSimulasiLayanan({
    required this.kodeLayanan,
    required this.tarif,
    required this.premi,
    required this.estimasiHari,
    this.kotaTujuan,
    this.beratKg,
  });

  double get totalTarif => tarif + premi;
}

double hitungVolumeM3({
  required double panjangCm,
  required double lebarCm,
  required double tinggiCm,
}) =>
    (panjangCm * lebarCm * tinggiCm) / 1000000;

String formatRupiah(double nilai) {
  final teks = nilai.round().toString();
  final hasil = teks.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return 'Rp$hasil';
}