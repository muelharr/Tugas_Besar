import 'package:silog_app/model/barang.dart';
import 'package:silog_app/model/gudang.dart';
import 'package:silog_app/model/pelanggan.dart';
import 'package:silog_app/model/pengiriman.dart';

void main() {
  final sepatu = Barang(
    kode: 'B-1024',
    nama: 'Sepatu Lari Pria',
    hargaSatuan: 450000,
    beratKg: 0.9,
  );

  final kaos = Barang.dariPemindaian('B-2048; Kaos Katun; 85000');

  final gudangBandung = Gudang(
    kode: 'GD-BDG',
    nama: 'Gudang Utama Bandung',
    kota: 'Bandung',
    kapasitas: 500,
  );

  gudangBandung.terimaBarang(sepatu, 120);
  gudangBandung.terimaBarang(kaos, 300);
  print(gudangBandung);
  print('Rincian stok: ${gudangBandung.stok}');

  // Implementasi Tugas: Objek Pelanggan
  final pembeli = Pelanggan(
    kode: 'P-001',
    nama: 'Budi Santoso',
    telepon: '081234567890',
    alamat: 'Jl. Merdeka No. 10, Bandung, Jawa Barat, Indonesia',
  );

  final kirim = Pengiriman.baru(
    resi: 'SLG-2026-0007',
    asal: gudangBandung,
    kotaTujuan: 'Surabaya',
    barang: sepatu,
    jumlah: 10,
    pelanggan: pembeli,
  );

  gudangBandung.keluarkanBarang(sepatu, kirim.jumlah);
  print(kirim);
  print('Alamat ringkas tujuan: ${pembeli.alamatRingkas()}');
  print('Nilai barang: Rp${kirim.nilaiBarang.toStringAsFixed(0)}');

  kirim.ubahStatus('Dalam Perjalanan');
  print('Status terbaru: ${kirim.status}');

  try {
    kirim.ubahStatus('Draft');
  } on StateError catch (e) {
    print('Ditolak: ${e.message}');
  }

  try {
    gudangBandung.keluarkanBarang(sepatu, 9999);
  } on StateError catch (e) {
    print('Ditolak: ${e.message}');
  }
}