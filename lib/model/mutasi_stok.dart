/// Model catatan riwayat perubahan (mutasi) jumlah stok barang di gudang.
class MutasiStok {
  final int? id;
  final String kodeBarang;
  final String namaBarang;
  final String kodeGudang;
  final int delta;
  final String sumber;
  final DateTime waktu;

  const MutasiStok({
    this.id,
    required this.kodeBarang,
    required this.namaBarang,
    required this.kodeGudang,
    required this.delta,
    required this.sumber,
    required this.waktu,
  });

  Map<String, Object?> toMap() => {
    'kodeBarang': kodeBarang,
    'namaBarang': namaBarang,
    'kodeGudang': kodeGudang,
    'delta': delta,
    'sumber': sumber,
    'waktu': waktu.toIso8601String(),
  };

  factory MutasiStok.fromMap(int id, Map<String, Object?> map) {
    final kode = map['kodeBarang'] as String;
    return MutasiStok(
      id: id,
      kodeBarang: kode,
      namaBarang: (map['namaBarang'] as String?) ?? kode,
      kodeGudang: (map['kodeGudang'] as String?) ?? '',
      delta: map['delta'] as int,
      sumber: (map['sumber'] as String?) ?? 'Manual',
      waktu: DateTime.parse(map['waktu'] as String),
    );
  }

  String get teksDelta => delta >= 0 ? '+$delta' : '$delta';

  @override
  String toString() =>
      '[$kodeBarang] $teksDelta ($sumber @ $kodeGudang pada ${waktu.toIso8601String()})';
}
