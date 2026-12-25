import '../data/order_api.dart';
import '../data/stok_repository.dart';

/// Layanan sinkronisasi offline-first (Kode Program 13.2 Modul 13)
/// yang mengirim seluruh data stok tertunda ke layanan web [OrderApi].
class LayananSinkronisasi {
  final StokRepository _repo;
  final OrderApi _api;

  String? _pesanGagalTerakhir;

  LayananSinkronisasi({
    StokRepository? repo,
    OrderApi? api,
  }) : _repo = repo ?? StokRepository.instance,
       _api = api ?? OrderApi();

  /// Pesan kesalahan terakhir bila proses sinkronisasi terhenti karena [GagalApi].
  String? get pesanGagalTerakhir => _pesanGagalTerakhir;

  /// Mengirim seluruh item stok yang belum tersinkron secara berurutan.
  /// Menghentikan loop (`break`) saat terjadi [GagalApi] agar sisa antrean
  /// tetap tersimpan aman di penyimpanan lokal untuk percobaan berikutnya.
  Future<int> kirimYangTertunda() async {
    _pesanGagalTerakhir = null;
    final tertunda = await _repo.ambilBelumTersinkron();
    int berhasil = 0;

    for (final s in tertunda) {
      try {
        await _api.kirimOrder(s.keOrder());
        if (s.id != null) {
          await _repo.tandaiTersinkron(s.id!);
        }
        berhasil++;
      } on GagalApi catch (e) {
        _pesanGagalTerakhir = e.pesan;
        break;
      }
    }

    return berhasil;
  }
}
