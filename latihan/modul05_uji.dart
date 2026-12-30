import 'package:silog_app/layanan/layanan_pengiriman.dart';
import 'package:silog_app/layanan/moda.dart';

void main() {
  final List<LayananPengiriman> daftarLayanan = [
    PengirimanTruk(
      kodeLayanan: 'TRK-REG',
      jarakKm: 780,
      beratKg: 1200,
    ),
    PengirimanTruk(
      kodeLayanan: 'TRK-EXP',
      jarakKm: 780,
      beratKg: 1200,
      ekspres: true,
    ),
    PengirimanKeretaApi(
      kodeLayanan: 'KA-CARGO',
      jarakKm: 780,
      beratKg: 1200,
      stasiunAsal: 'Kiaracondong',
      stasiunTujuan: 'Pasar Turi',
    ),
    PengirimanKapal(
      kodeLayanan: 'KPL-PETI',
      jarakKm: 1450,
      beratKg: 1200,
      volumeM3: 8.5,
    ),
    PengirimanUdara(
      kodeLayanan: 'UDR-KRG',
      jarakKm: 1450,
      beratKg: 1200,
      bandara: 'Bandara Kertajati (KJT)',
      volumeM3: 2.0,
    ),
  ];

  print('=== Perbandingan Layanan Pengiriman ===');
  for (final layanan in daftarLayanan) {
    print(layanan.ringkasan());
  }

  daftarLayanan.sort((a, b) => a.hitungTarif().compareTo(b.hitungTarif()));
  print('\nLayanan termurah: ${daftarLayanan.first.kodeLayanan}');
  print(
    'Layanan tercepat : ${daftarLayanan.reduce((a, b) => a.estimasiHari() <= b.estimasiHari() ? a : b).kodeLayanan}',
  );

  // Pemanfaatan mixin Terlacak
  final truk = daftarLayanan.whereType<PengirimanTruk>().first;
  truk.catatPosisi('Gudang Utama Bandung');
  truk.catatPosisi('Rest Area KM 207');
  truk.catatPosisi('Gudang Transit Semarang');

  print('\nRiwayat posisi ${truk.kodeLayanan}:');
  for (final r in truk.riwayat) {
    print(' $r');
  }
  print('Posisi terakhir: ${truk.posisiTerakhir()}');

  // Pengujian Tugas Praktikum: mixin Terasuransi
  final kapal = daftarLayanan.whereType<PengirimanKapal>().first;
  final udara = daftarLayanan.whereType<PengirimanUdara>().first;
  const nilaiBarang = 50000000.0;

  print('\n=== Pengujian Mixin Terasuransi ===');
  print('Premi Kapal (${kapal.kodeLayanan}): Rp${kapal.hitungPremi(nilaiBarang).toStringAsFixed(0)}');
  print('Premi Udara (${udara.kodeLayanan}): Rp${udara.hitungPremi(nilaiBarang).toStringAsFixed(0)}');

  // Pembuktian tipe runtime: truk tidak mengimplementasikan Terasuransi
  if (truk is! Terasuransi) {
    print('Terbukti: ${truk.kodeLayanan} (Truk) TIDAK memiliki mixin Terasuransi.');
  }
}