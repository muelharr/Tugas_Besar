import '../data/order_api.dart';
import '../data/order_cache.dart';
import '../data/stok_repository.dart';

/// Layanan sinkronisasi offline-first (Kode Program 13.2 Modul 13)
/// yang mengirim seluruh data stok tertunda maupun antrean order offline
/// ke layanan web [OrderApi].
class LayananSinkronisasi {
  final StokRepository? _repo;
  final OrderCache? _orderCache;
  final OrderApi _api;

  String? _pesanGagalTerakhir;

  LayananSinkronisasi({
    StokRepository? repo,
    OrderApi? api,
    OrderCache? orderCache,
  }) : _repo = repo ?? (orderCache == null ? StokRepository.instance : null),
       _orderCache = orderCache ?? (repo == null ? OrderCache.instance : null),
       _api = api ?? OrderApi();

  /// Pesan kesalahan terakhir bila proses sinkronisasi terhenti karena [GagalApi].
  String? get pesanGagalTerakhir => _pesanGagalTerakhir;

  /// Mengirim seluruh item stok yang belum tersinkron secara berurutan.
  /// Menghentikan loop (`break`) saat terjadi [GagalApi] agar sisa antrean
  /// tetap tersimpan aman di penyimpanan lokal.
  Future<int> kirimStokTertunda() async {
    _pesanGagalTerakhir = null;
    return _prosesStokTertunda();
  }

  /// Mengirim seluruh antrean order offline lokal (`OrderCache`) secara berurutan.
  /// Setelah sukses terkirim, entri dihapus dari antrean tertunda dan hasil
  /// server disimpan ke cache order. Berhenti (`break`) saat terjadi [GagalApi].
  Future<int> kirimOrderTertunda() async {
    _pesanGagalTerakhir = null;
    return _prosesOrderTertunda();
  }

  Future<int> hitungYangTertunda() async {
    final stok = await _repo?.hitungBelumTersinkron() ?? 0;
    final order = await _orderCache?.hitungOrderTertunda() ?? 0;
    return stok + order;
  }

  /// Mengirim seluruh data tertunda (antrean stok dan antrean order offline)
  /// secara berurutan ke layanan web [OrderApi].
  /// Mengembalikan total jumlah data yang berhasil disinkronkan.
  Future<int> kirimYangTertunda() async {
    _pesanGagalTerakhir = null;
    final berhasilStok = await _prosesStokTertunda();
    if (_pesanGagalTerakhir != null) {
      return berhasilStok;
    }
    final berhasilOrder = await _prosesOrderTertunda();
    return berhasilStok + berhasilOrder;
  }

  Future<int> _prosesStokTertunda() async {
    final repo = _repo;
    if (repo == null) return 0;

    final tertunda = await repo.ambilBelumTersinkron();
    int berhasil = 0;

    for (final s in tertunda) {
      try {
        await _api.kirimOrder(s.keOrder());
        if (s.id != null) {
          await repo.tandaiTersinkron(s.id!);
        }
        berhasil++;
      } on GagalApi catch (e) {
        _pesanGagalTerakhir = e.pesan;
        break;
      }
    }

    return berhasil;
  }

  Future<int> _prosesOrderTertunda() async {
    final cache = _orderCache;
    if (cache == null) return 0;

    final antrean = await cache.ambilOrderTertunda();
    int berhasil = 0;

    for (final item in antrean) {
      try {
        final hasil = await _api.kirimOrder(item.order);
        await cache.hapusOrderTertunda(item.idLokal);
        await cache.tambahOrder(hasil);
        berhasil++;
      } on GagalApi catch (e) {
        _pesanGagalTerakhir = e.pesan;
        break;
      }
    }

    return berhasil;
  }
}
