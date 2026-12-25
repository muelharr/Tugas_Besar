import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';
import 'package:sembast_web/sembast_web.dart';
import '../model/mutasi_stok.dart';
import '../model/stok.dart';

class StokRepository {
  static final StokRepository instance = StokRepository._();
  StokRepository._();

  /// Konstruktor khusus pengujian (misalnya dengan database in-memory).
  StokRepository.denganDatabase(Database db) : _db = db;

  Database? _db;
  Future<Database>? _membukaDb;
  final _store = intMapStoreFactory.store('stok');
  final _mutasiStore = intMapStoreFactory.store('mutasi');

  Future<Database> get _database async {
    if (_db != null) return _db!;
    _membukaDb ??= _bukaDatabase();
    _db = await _membukaDb;
    return _db!;
  }

  Future<Database> _bukaDatabase() async {
    if (kIsWeb) {
      return databaseFactoryWeb.openDatabase('silog.db');
    }
    final dir = await getApplicationDocumentsDirectory();
    return databaseFactoryIo.openDatabase('${dir.path}/silog.db');
  }

  /// CREATE — opsional mencatat entri riwayat mutasi bila [sumberMutasi] diisi.
  Future<int> simpan(Stok stok, {String? sumberMutasi}) async {
    final db = await _database;
    final id = await _store.add(db, stok.toMap());
    if (sumberMutasi != null && stok.jumlah != 0) {
      await catatMutasi(
        MutasiStok(
          kodeBarang: stok.kodeBarang,
          namaBarang: stok.namaBarang,
          kodeGudang: stok.kodeGudang,
          delta: stok.jumlah,
          sumber: sumberMutasi,
          waktu: DateTime.now(),
        ),
      );
    }
    return id;
  }

  /// READ - seluruh data, diurutkan berdasarkan nama barang
  Future<List<Stok>> ambilSemua({String? kodeGudang, String? kataKunci}) async {
    final db = await _database;
    final daftarFilter = <Filter>[];
    if (kodeGudang != null) {
      daftarFilter.add(Filter.equals('kodeGudang', kodeGudang));
    }
    if (kataKunci != null && kataKunci.trim().isNotEmpty) {
      final pola = RegExp(
        RegExp.escape(kataKunci.trim()),
        caseSensitive: false,
      );
      daftarFilter.add(
        Filter.or([
          Filter.matchesRegExp('namaBarang', pola),
          Filter.matchesRegExp('kodeBarang', pola),
        ]),
      );
    }
    final Filter? filter = daftarFilter.isEmpty
        ? null
        : (daftarFilter.length == 1
              ? daftarFilter.first
              : Filter.and(daftarFilter));

    final finder = Finder(
      filter: filter,
      sortOrders: [SortOrder('namaBarang')],
    );
    final rekaman = await _store.find(db, finder: finder);
    return rekaman.map((r) => Stok.fromMap(r.key, r.value)).toList();
  }

  /// READ - satu data
  Future<Stok?> ambilSatu(int id) async {
    final db = await _database;
    final nilai = await _store.record(id).get(db);
    return nilai == null ? null : Stok.fromMap(id, nilai);
  }

  /// READ - seluruh data stok yang belum tersinkron ke layanan web
  Future<List<Stok>> ambilBelumTersinkron({String? kodeGudang}) async {
    final db = await _database;
    final daftarFilter = <Filter>[
      Filter.notEquals('tersinkron', true),
    ];
    if (kodeGudang != null) {
      daftarFilter.add(Filter.equals('kodeGudang', kodeGudang));
    }
    final finder = Finder(
      filter: daftarFilter.length == 1
          ? daftarFilter.first
          : Filter.and(daftarFilter),
      sortOrders: [SortOrder('diperbaruiPada')],
    );
    final rekaman = await _store.find(db, finder: finder);
    return rekaman.map((r) => Stok.fromMap(r.key, r.value)).toList();
  }

  /// Menandai satu entri stok sudah berhasil disinkronkan ke layanan web.
  Future<void> tandaiTersinkron(int id) async {
    final db = await _database;
    await _store.record(id).update(db, {'tersinkron': true});
  }

  /// Kontrak KPI Dashboard: jumlah data stok yang menunggu sinkronisasi.
  Future<int> hitungBelumTersinkron({String? kodeGudang}) async {
    final daftar = await ambilBelumTersinkron(kodeGudang: kodeGudang);
    return daftar.length;
  }

  /// Kontrak KPI Dashboard: jumlah item stok kritis (`jumlah <= stokMinimum`)
  /// pada gudang tertentu.
  Future<int> hitungStokKritis(String kodeGudang) async {
    final daftar = await ambilSemua(kodeGudang: kodeGudang);
    return daftar.where((s) => s.isKritis).length;
  }

  /// UPDATE
  Future<void> perbarui(Stok stok) async {
    if (stok.id == null) {
      throw ArgumentError('Data tanpa id tidak dapat diperbarui');
    }
    final db = await _database;
    await _store.record(stok.id!).update(db, stok.toMap());
  }

  /// Memperbarui jumlah stok berdasarkan [delta], menandai `tersinkron: false`,
  /// serta mencatat 1 baris log mutasi di store `'mutasi'`.
  Future<Stok> ubahJumlah(
    Stok stok,
    int delta, {
    String sumber = 'Manual',
  }) async {
    final jumlahBaru = stok.jumlah + delta;
    if (jumlahBaru < 0) {
      throw ArgumentError('Jumlah stok tidak boleh negatif');
    }
    final stokBaru = stok.salinDengan(jumlah: jumlahBaru, tersinkron: false);
    await perbarui(stokBaru);
    if (delta != 0) {
      await catatMutasi(
        MutasiStok(
          kodeBarang: stok.kodeBarang,
          namaBarang: stok.namaBarang,
          kodeGudang: stok.kodeGudang,
          delta: delta,
          sumber: sumber,
          waktu: DateTime.now(),
        ),
      );
    }
    return stokBaru;
  }

  /// DELETE
  Future<void> hapus(int id) async {
    final db = await _database;
    await _store.record(id).delete(db);
  }

  Future<int> totalStokGudang(String kodeGudang) async {
    final daftar = await ambilSemua(kodeGudang: kodeGudang);
    return daftar.fold<int>(0, (a, s) => a + s.jumlah);
  }

  Future<void> kosongkan() async {
    final db = await _database;
    await _store.delete(db);
  }

  /// Mencatat satu entri riwayat mutasi barang pada store `'mutasi'`.
  Future<int> catatMutasi(MutasiStok mutasi) async {
    final db = await _database;
    return _mutasiStore.add(db, mutasi.toMap());
  }

  /// Mengambil daftar riwayat mutasi diurutkan dari waktu terbaru.
  Future<List<MutasiStok>> ambilRiwayatMutasi({
    String? kodeGudang,
    String? sumber,
  }) async {
    final db = await _database;
    final daftarFilter = <Filter>[];
    if (kodeGudang != null && kodeGudang.isNotEmpty) {
      daftarFilter.add(Filter.equals('kodeGudang', kodeGudang));
    }
    if (sumber != null && sumber.isNotEmpty) {
      daftarFilter.add(Filter.equals('sumber', sumber));
    }
    final Filter? filter = daftarFilter.isEmpty
        ? null
        : (daftarFilter.length == 1
              ? daftarFilter.first
              : Filter.and(daftarFilter));

    final finder = Finder(
      filter: filter,
      sortOrders: [SortOrder('waktu', false)],
    );
    final rekaman = await _mutasiStore.find(db, finder: finder);
    return rekaman.map((r) => MutasiStok.fromMap(r.key, r.value)).toList();
  }

  Future<void> kosongkanMutasi() async {
    final db = await _database;
    await _mutasiStore.delete(db);
  }

  /// Menambah stok dari hasil pemindaian QR (`PindaiPage`).
  /// Otomatis menandai `tersinkron: false` dan mencatat 1 baris mutasi
  /// dengan sumber `'Scan QR'`.
  Future<Stok> tambahStokDariPindai({
    required String kodeBarang,
    required String namaBarang,
    required String kodeGudang,
  }) async {
    final db = await _database;
    final finder = Finder(
      filter: Filter.and([
        Filter.equals('kodeBarang', kodeBarang),
        Filter.equals('kodeGudang', kodeGudang),
      ]),
    );
    final ada = await _store.findFirst(db, finder: finder);
    if (ada != null) {
      final stokLama = Stok.fromMap(ada.key, ada.value);
      return ubahJumlah(stokLama, 1, sumber: 'Scan QR');
    }
    final baru = Stok(
      kodeBarang: kodeBarang,
      namaBarang: namaBarang,
      kodeGudang: kodeGudang,
      jumlah: 1,
      diperbaruiPada: DateTime.now(),
      tersinkron: false,
    );
    final id = await simpan(baru, sumberMutasi: 'Scan QR');
    return baru.salinDengan(id: id, tersinkron: false);
  }
}
