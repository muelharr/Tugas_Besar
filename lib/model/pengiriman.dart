import 'dart:convert';
import 'dart:typed_data';
import 'barang.dart';
import 'gudang.dart';
import 'pelanggan.dart';

class Pengiriman {
  final String resi;
  final Gudang asal;
  final String kotaTujuan;
  final Barang barang;
  final int jumlah;
  final DateTime tanggalKirim;
  final Pelanggan? pelanggan;
  String _status;
  double? latitudeDiterima;
  double? longitudeDiterima;
  Uint8List? fotoBuktiBytes;
  String? namaFotoBukti;
  String? kodeModa;
  final int? estimasiHari;
  double? ongkosKirim;
  final Map<String, DateTime> _riwayatWaktuStatus;

  Pengiriman({
    required this.resi,
    required this.asal,
    required this.kotaTujuan,
    required this.barang,
    required this.jumlah,
    required this.tanggalKirim,
    this.pelanggan,
    String status = 'Draft',
    this.latitudeDiterima,
    this.longitudeDiterima,
    this.fotoBuktiBytes,
    this.namaFotoBukti,
    this.kodeModa,
    this.estimasiHari,
    this.ongkosKirim,
    Map<String, DateTime>? riwayatWaktuStatus,
  }) : _status = status,
       _riwayatWaktuStatus = riwayatWaktuStatus != null
           ? Map<String, DateTime>.from(riwayatWaktuStatus)
           : {status: tanggalKirim};

  Pengiriman.baru({
    required this.resi,
    required this.asal,
    required this.kotaTujuan,
    required this.barang,
    required this.jumlah,
    this.pelanggan,
    this.kodeModa,
    this.estimasiHari,
    this.ongkosKirim,
  }) : tanggalKirim = DateTime.now(),
       _status = 'Menunggu Pickup',
       _riwayatWaktuStatus = {} {
    _riwayatWaktuStatus[_status] = tanggalKirim;
  }

  String get status => _status;
  double get nilaiBarang => barang.nilaiTotal(jumlah);
  Map<String, DateTime> get riwayatWaktuStatus =>
      Map.unmodifiable(_riwayatWaktuStatus);

  void ubahStatus(String statusBaru) {
    const urutan = [
      'Draft',
      'Menunggu Pickup',
      'Dalam Perjalanan',
      'Tiba di Kota Tujuan',
      'Diterima',
    ];

    if (!urutan.contains(statusBaru)) {
      throw ArgumentError('Status $statusBaru tidak dikenal');
    }
    if (urutan.indexOf(statusBaru) < urutan.indexOf(_status)) {
      throw StateError(
        'Status tidak dapat mundur dari $_status ke $statusBaru',
      );
    }
    _status = statusBaru;
    _riwayatWaktuStatus[statusBaru] = DateTime.now();
  }

  void catatSerahTerima({required double latitude, required double longitude}) {
    ubahStatus('Diterima');
    latitudeDiterima = latitude;
    longitudeDiterima = longitude;
  }

  Map<String, Object?> toMap() => {
    'resi': resi,
    'asal': _gudangToMap(asal),
    'kotaTujuan': kotaTujuan,
    'barang': _barangToMap(barang),
    'jumlah': jumlah,
    'tanggalKirim': tanggalKirim.toIso8601String(),
    'pelanggan': pelanggan?.toMap(),
    'status': _status,
    'latitudeDiterima': latitudeDiterima,
    'longitudeDiterima': longitudeDiterima,
    'fotoBuktiBase64':
        fotoBuktiBytes != null ? base64Encode(fotoBuktiBytes!) : null,
    'namaFotoBukti': namaFotoBukti,
    'kodeModa': kodeModa,
    'estimasiHari': estimasiHari,
    'ongkosKirim': ongkosKirim,
    'riwayatWaktuStatus': _riwayatWaktuStatus.map(
      (k, v) => MapEntry(k, v.toIso8601String()),
    ),
  };

  factory Pengiriman.fromMap(Map<String, Object?> map) {
    final pelangganMap = map['pelanggan'] as Map?;
    final fotoBase64 = map['fotoBuktiBase64'] as String?;
    final riwayatMentah = map['riwayatWaktuStatus'] as Map?;

    return Pengiriman(
      resi: map['resi'] as String,
      asal: _gudangFromMap(Map<String, Object?>.from(map['asal'] as Map)),
      kotaTujuan: map['kotaTujuan'] as String,
      barang: _barangFromMap(Map<String, Object?>.from(map['barang'] as Map)),
      jumlah: map['jumlah'] as int,
      tanggalKirim: DateTime.parse(map['tanggalKirim'] as String),
      pelanggan: pelangganMap != null
          ? Pelanggan.fromMap(Map<String, Object?>.from(pelangganMap))
          : null,
      status: map['status'] as String? ?? 'Draft',
      latitudeDiterima: (map['latitudeDiterima'] as num?)?.toDouble(),
      longitudeDiterima: (map['longitudeDiterima'] as num?)?.toDouble(),
      fotoBuktiBytes: fotoBase64 != null ? base64Decode(fotoBase64) : null,
      namaFotoBukti: map['namaFotoBukti'] as String?,
      kodeModa: map['kodeModa'] as String?,
      estimasiHari: map['estimasiHari'] as int?,
      ongkosKirim: (map['ongkosKirim'] as num?)?.toDouble(),
      riwayatWaktuStatus: riwayatMentah?.map(
        (k, v) => MapEntry(k.toString(), DateTime.parse(v as String)),
      ),
    );
  }

  static Map<String, Object?> _gudangToMap(Gudang gudang) => {
    'kode': gudang.kode,
    'nama': gudang.nama,
    'kota': gudang.kota,
    'kapasitas': gudang.kapasitas,
  };

  static Gudang _gudangFromMap(Map<String, Object?> map) => Gudang(
    kode: map['kode'] as String,
    nama: map['nama'] as String,
    kota: map['kota'] as String,
    kapasitas: map['kapasitas'] as int? ?? 1000,
  );

  static Map<String, Object?> _barangToMap(Barang barang) => {
    'kode': barang.kode,
    'nama': barang.nama,
    'satuan': barang.satuan,
    'hargaSatuan': barang.hargaSatuan,
    'beratKg': barang.beratKg,
  };

  static Barang _barangFromMap(Map<String, Object?> map) => Barang(
    kode: map['kode'] as String,
    nama: map['nama'] as String,
    satuan: map['satuan'] as String? ?? 'pcs',
    hargaSatuan: (map['hargaSatuan'] as num).toDouble(),
    beratKg: (map['beratKg'] as num?)?.toDouble() ?? 0,
  );

  @override
  String toString() {
    final infoPelanggan = pelanggan != null
        ? ' | Penerima: ${pelanggan!.nama}'
        : '';
    return '$resi | ${barang.nama} x$jumlah | ${asal.kota} -> $kotaTujuan | $_status$infoPelanggan';
  }
}
