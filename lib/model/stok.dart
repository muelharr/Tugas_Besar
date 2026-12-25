import 'order.dart';

/// Model data stok barang per gudang beserta serialisasi Map untuk penyimpanan lokal.
class Stok {
  final int? id;
  final String kodeBarang;
  final String namaBarang;
  final String kodeGudang;
  final int jumlah;
  final int stokMinimum;
  final DateTime diperbaruiPada;
  final bool tersinkron;

  Stok({
    this.id,
    required this.kodeBarang,
    required this.namaBarang,
    required this.kodeGudang,
    required this.jumlah,
    required this.diperbaruiPada,
    this.stokMinimum = 10,
    this.tersinkron = false,
  });

  /// Status ketersediaan stok berdasarkan ambang [stokMinimum].
  String get statusStok {
    if (jumlah <= 0) return 'Habis';
    if (jumlah <= stokMinimum) return 'Menipis';
    return 'Aman';
  }

  /// Bernilai `true` apabila stok habis atau menipis (`jumlah <= stokMinimum`).
  bool get isKritis => jumlah <= stokMinimum;

  Map<String, Object?> toMap() => {
    'kodeBarang': kodeBarang,
    'namaBarang': namaBarang,
    'kodeGudang': kodeGudang,
    'jumlah': jumlah,
    'stokMinimum': stokMinimum,
    'diperbaruiPada': diperbaruiPada.toIso8601String(),
    'tersinkron': tersinkron,
  };

  factory Stok.fromMap(int id, Map<String, Object?> map) => Stok(
    id: id,
    kodeBarang: map['kodeBarang'] as String,
    namaBarang: map['namaBarang'] as String,
    kodeGudang: map['kodeGudang'] as String,
    jumlah: map['jumlah'] as int,
    stokMinimum: (map['stokMinimum'] as int?) ?? 10,
    diperbaruiPada: DateTime.parse(map['diperbaruiPada'] as String),
    tersinkron: (map['tersinkron'] as bool?) ?? false,
  );

  /// Membuat salinan objek Stok.
  /// Secara default [tersinkron] menjadi `false` setiap kali jumlah berubah.
  Stok salinDengan({
    int? id,
    String? kodeBarang,
    String? namaBarang,
    String? kodeGudang,
    int? jumlah,
    int? stokMinimum,
    DateTime? diperbaruiPada,
    bool? tersinkron,
  }) => Stok(
    id: id ?? this.id,
    kodeBarang: kodeBarang ?? this.kodeBarang,
    namaBarang: namaBarang ?? this.namaBarang,
    kodeGudang: kodeGudang ?? this.kodeGudang,
    jumlah: jumlah ?? this.jumlah,
    stokMinimum: stokMinimum ?? this.stokMinimum,
    diperbaruiPada:
        diperbaruiPada ?? (jumlah != null ? DateTime.now() : this.diperbaruiPada),
    tersinkron: tersinkron ?? (jumlah != null ? false : this.tersinkron),
  );

  /// Mengonversi data stok menjadi objek [Order] untuk dikirim saat sinkronisasi.
  Order keOrder({int idPelanggan = 1}) => Order(
    idPelanggan: idPelanggan,
    judul: 'Sinkronisasi Stok $kodeBarang ($kodeGudang)',
    keterangan: '$namaBarang: $jumlah unit di gudang $kodeGudang',
  );

  @override
  String toString() =>
      '[$kodeBarang] $namaBarang @ $kodeGudang = $jumlah (min: $stokMinimum, tersinkron: $tersinkron)';
}
