import 'package:flutter/material.dart';
import '../data/order_api.dart';
import '../data/order_cache.dart';
import '../data/preferensi.dart';
import '../data/stok_repository.dart';
import '../layanan/layanan_sinkronisasi.dart';
import '../model/stok.dart';
import 'form_stok_page.dart';
import 'riwayat_mutasi_page.dart';

class StokPage extends StatefulWidget {
  final StokRepository? repo;
  final LayananSinkronisasi? layananSinkronisasi;
  final Preferensi? preferensi;
  final bool aktif;

  const StokPage({
    super.key,
    this.repo,
    this.layananSinkronisasi,
    this.preferensi,
    this.aktif = true,
  });

  @override
  State<StokPage> createState() => _StokPageState();
}

class _StokPageState extends State<StokPage> {
  static const _daftarGudang = ['GD-BDG', 'GD-JKT', 'GD-SBY', 'GD-MKS'];

  late final StokRepository _repo;
  late final OrderApi? _apiInternal;
  late final LayananSinkronisasi _layananSinkron;
  late final Preferensi _pref;
  final _cariC = TextEditingController();

  List<Stok> _daftar = [];
  String _gudang = 'GD-BDG';
  int _jumlahBelumTersinkron = 0;
  bool _hanyaStokKritis = false;
  bool _memuat = true;
  bool _sedangSinkron = false;
  String? _pesanError;

  @override
  void initState() {
    super.initState();
    _repo = widget.repo ?? StokRepository.instance;
    _pref = widget.preferensi ?? Preferensi();
    if (widget.layananSinkronisasi != null) {
      _apiInternal = null;
      _layananSinkron = widget.layananSinkronisasi!;
    } else {
      _apiInternal = OrderApi();
      _layananSinkron = LayananSinkronisasi(
        repo: _repo,
        api: _apiInternal,
        orderCache: OrderCache.instance,
      );
    }
    _muat();
  }

  @override
  void didUpdateWidget(StokPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.aktif && !oldWidget.aktif) _muat();
  }

  @override
  void dispose() {
    _cariC.dispose();
    _apiInternal?.tutup();
    super.dispose();
  }

  Future<void> _muat() async {
    setState(() {
      _memuat = true;
      _pesanError = null;
    });
    try {
      _gudang = await _pref.ambilGudangTerakhir();
      final data = await _repo.ambilSemua(
        kodeGudang: _gudang,
        kataKunci: _cariC.text,
      );
      final belumTersinkron = await _layananSinkron.hitungYangTertunda();
      if (!mounted) return;
      setState(() {
        _daftar = data;
        _jumlahBelumTersinkron = belumTersinkron;
        _memuat = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pesanError = 'Gagal memuat data stok lokal: $e';
        _memuat = false;
      });
    }
  }

  Future<void> _pilihGudang(String kodeGudangBaru) async {
    if (kodeGudangBaru == _gudang) return;
    await _pref.simpanGudangTerakhir(kodeGudangBaru);
    await _muat();
  }

  Future<void> _bukaRiwayatMutasi() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => RiwayatMutasiPage(
          repo: _repo,
          kodeGudangAwal: _gudang,
        ),
      ),
    );
  }

  Future<void> _sinkronkanSekarang() async {
    if (_sedangSinkron) return;
    if (_jumlahBelumTersinkron == 0) return;

    setState(() => _sedangSinkron = true);
    try {
      final berhasil = await _layananSinkron.kirimYangTertunda();
      await _muat();
      final sisa = _jumlahBelumTersinkron;
      if (!mounted) return;

      final pesanGagal = _layananSinkron.pesanGagalTerakhir;
      final String pesan;
      if (berhasil > 0 && sisa == 0) {
        pesan = '$berhasil data berhasil disinkronkan';
      } else if (berhasil > 0 && sisa > 0) {
        pesan =
            '$berhasil data disinkronkan, $sisa data tertunda (${pesanGagal ?? 'koneksi terputus'})';
      } else {
        pesan =
            'Sinkronisasi gagal: ${pesanGagal ?? 'periksa koneksi internet Anda'}. Data tetap aman di lokal.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(pesan)),
      );
    } finally {
      if (mounted) {
        setState(() => _sedangSinkron = false);
      }
    }
  }

  Future<void> _bukaFormulir() async {
    final hasil = await Navigator.push<Stok>(
      context,
      MaterialPageRoute(builder: (_) => FormStokPage(kodeGudang: _gudang)),
    );
    if (hasil != null) {
      if (hasil.kodeGudang != _gudang) {
        await _pref.simpanGudangTerakhir(hasil.kodeGudang);
      }
      await _repo.simpan(hasil, sumberMutasi: 'Manual');
      await _muat();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Stok ${hasil.namaBarang} berhasil ditambahkan'),
        ),
      );
    }
  }

  Future<void> _ubahJumlah(Stok stok, int delta) async {
    final baru = stok.jumlah + delta;
    if (baru < 0) return;
    await _repo.ubahJumlah(stok, delta, sumber: 'Manual');
    await _muat();
  }

  Future<void> _hapus(Stok stok) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus data stok'),
        content: Text('Hapus ${stok.namaBarang} dari gudang $_gudang?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ya == true && stok.id != null) {
      await _repo.hapus(stok.id!);
      await _muat();
    }
  }

  Widget _bangunSwitcherGudang(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          const Icon(Icons.warehouse_outlined, size: 18),
          const SizedBox(width: 8),
          for (final kode in _daftarGudang) ...[
            ChoiceChip(
              label: Text(kode),
              selected: _gudang == kode,
              onSelected: (_) => _pilihGudang(kode),
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }

  Widget _bangunBannerSinkron(BuildContext context) {
    if (_jumlahBelumTersinkron <= 0) return const SizedBox.shrink();

    final gelap = Theme.of(context).brightness == Brightness.dark;
    final warnaLatar = gelap
        ? const Color(0xFF451A03)
        : const Color(0xFFFEF3C7);
    final warnaBorder = gelap
        ? const Color(0xFFB45309)
        : const Color(0xFFF59E0B);
    final warnaTeks = gelap
        ? const Color(0xFFFDE68A)
        : const Color(0xFF92400E);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: warnaLatar,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: warnaBorder),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_upload_outlined, color: warnaTeks, size: 20),
                const SizedBox(width: 8),
                Text(
                  '$_jumlahBelumTersinkron data belum tersinkron',
                  style: TextStyle(
                    color: warnaTeks,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            FilledButton.icon(
              onPressed: _sedangSinkron ? null : _sinkronkanSekarang,
              icon: _sedangSinkron
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync, size: 16),
              label: Text(
                _sedangSinkron ? 'Menyinkronkan...' : 'Sinkronkan Sekarang',
              ),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badgeStatusStok(BuildContext context, Stok stok) {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    final String label = stok.statusStok;
    final Color warnaLatar;
    final Color warnaTeks;

    if (stok.jumlah <= 0) {
      warnaLatar = gelap ? const Color(0xFF450A0A) : const Color(0xFFFEE2E2);
      warnaTeks = gelap ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
    } else if (stok.jumlah <= stok.stokMinimum) {
      warnaLatar = gelap ? const Color(0xFF431407) : const Color(0xFFFFEDD5);
      warnaTeks = gelap ? const Color(0xFFFB923C) : const Color(0xFFC2410C);
    } else {
      warnaLatar = gelap ? const Color(0xFF052E16) : const Color(0xFFDCFCE7);
      warnaTeks = gelap ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: warnaLatar,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: warnaTeks,
        ),
      ),
    );
  }

  Widget _badgeSinkron(BuildContext context, bool tersinkron) {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    final warnaLatar = tersinkron
        ? (gelap ? const Color(0xFF172554) : const Color(0xFFEFF6FF))
        : (gelap ? const Color(0xFF451A03) : const Color(0xFFFEF3C7));
    final warnaTeks = tersinkron
        ? (gelap ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8))
        : (gelap ? const Color(0xFFFBBF24) : const Color(0xFFB45309));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: warnaLatar,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            tersinkron ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
            size: 12,
            color: warnaTeks,
          ),
          const SizedBox(width: 4),
          Text(
            tersinkron ? 'Tersinkron' : 'Belum tersinkron',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: warnaTeks,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final jumlahKritis = _daftar.where((s) => s.isKritis).length;
    final daftarTampil = _hanyaStokKritis
        ? _daftar.where((s) => s.isKritis).toList()
        : _daftar;
    final total = daftarTampil.fold<int>(0, (a, s) => a + s.jumlah);

    return Scaffold(
      appBar: AppBar(
        title: Text('Stok Gudang $_gudang'),
        actions: [
          IconButton(
            tooltip: 'Riwayat Mutasi',
            icon: const Icon(Icons.history),
            onPressed: _bukaRiwayatMutasi,
          ),
        ],
      ),
      body: Column(
        children: [
          _bangunSwitcherGudang(context),
          _bangunBannerSinkron(context),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
            child: TextField(
              controller: _cariC,
              decoration: InputDecoration(
                hintText: 'Cari nama atau kode barang...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _cariC.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _cariC.clear();
                          _muat();
                        },
                      ),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (_) => _muat(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                FilterChip(
                  avatar: Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: jumlahKritis > 0 ? Colors.orange : null,
                  ),
                  label: Text('Hanya Stok Kritis ($jumlahKritis)'),
                  selected: _hanyaStokKritis,
                  onSelected: (aktif) =>
                      setState(() => _hanyaStokKritis = aktif),
                  visualDensity: VisualDensity.compact,
                ),
                TextButton.icon(
                  onPressed: _bukaRiwayatMutasi,
                  icon: const Icon(Icons.history, size: 18),
                  label: const Text('Riwayat Mutasi'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Total stok: $total unit dari ${daftarTampil.length} jenis barang',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
          Expanded(
            child: _memuat
                ? const Center(child: CircularProgressIndicator())
                : _pesanError != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 48,
                            color: Colors.redAccent,
                          ),
                          const SizedBox(height: 12),
                          Text(_pesanError!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _muat,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  )
                : daftarTampil.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.inventory_2_outlined,
                            size: 56,
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _hanyaStokKritis
                                ? 'Tidak ada stok kritis di gudang $_gudang'
                                : (_cariC.text.trim().isEmpty
                                      ? 'Belum ada data stok di gudang $_gudang'
                                      : 'Barang tidak ditemukan'),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 14),
                          if (_hanyaStokKritis)
                            OutlinedButton(
                              onPressed: () =>
                                  setState(() => _hanyaStokKritis = false),
                              child: const Text('Tampilkan Semua Stok'),
                            )
                          else if (_cariC.text.trim().isEmpty)
                            FilledButton.icon(
                              onPressed: _bukaFormulir,
                              icon: const Icon(Icons.add),
                              label: const Text('Tambah Stok Pertama'),
                            ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _muat,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                      itemCount: daftarTampil.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final s = daftarTampil[i];
                        return Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            s.namaBarang,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${s.kodeBarang} • ${s.jumlah} unit (Min: ${s.stokMinimum})',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: 'Kurangi 1',
                                          visualDensity: VisualDensity.compact,
                                          icon: const Icon(
                                            Icons.remove_circle_outline,
                                          ),
                                          onPressed: s.jumlah > 0
                                              ? () => _ubahJumlah(s, -1)
                                              : null,
                                        ),
                                        IconButton(
                                          tooltip: 'Tambah 1',
                                          visualDensity: VisualDensity.compact,
                                          icon: const Icon(
                                            Icons.add_circle_outline,
                                          ),
                                          onPressed: () => _ubahJumlah(s, 1),
                                        ),
                                        IconButton(
                                          tooltip: 'Hapus Stok',
                                          visualDensity: VisualDensity.compact,
                                          icon: const Icon(
                                            Icons.delete_outline,
                                          ),
                                          onPressed: () => _hapus(s),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    _badgeStatusStok(context, s),
                                    _badgeSinkron(context, s.tersinkron),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab_stok',
        onPressed: _bukaFormulir,
        child: const Icon(Icons.add),
      ),
    );
  }
}
