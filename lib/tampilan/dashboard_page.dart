import 'package:flutter/material.dart';
import '../data/data_contoh.dart';
import '../data/order_cache.dart';
import '../data/pengiriman_repository.dart';
import '../data/preferensi.dart';
import '../data/stok_repository.dart';
import '../model/pengiriman.dart';
import '../model/stok.dart';
import '../widget/grafik_distribusi_card.dart';
import 'profil_pengaturan_page.dart';

/// Kapasitas penyimpanan per kode gudang (dalam unit barang).
const Map<String, int> kapasitasGudangMap = {
  'GD-BDG': 1000,
  'GD-JKT': 1500,
  'GD-SBY': 1200,
  'GD-MKS': 800,
};

/// Mengembalikan kapasitas gudang sesuai [kodeGudang], dengan fallback ke
/// kapasitas Gudang Utama Bandung jika kode belum terdaftar.
int kapasitasUntukGudang(String kodeGudang) =>
    kapasitasGudangMap[kodeGudang.trim().toUpperCase()] ??
    gudangBandung.kapasitas;

/// Ringkasan data operasional yang ditampilkan pada layar Beranda (Dashboard).
class DataDashboard {
  final String namaPetugas;
  final String kodeGudang;
  final List<Pengiriman> daftarPengiriman;
  final List<Stok> daftarStok;
  final int kapasitasGudang;
  final int ambangStokKritis;
  final int? jumlahStokKritis;
  final int jumlahAntreanSinkron;
  final bool sinkronisasiTerhubung;

  const DataDashboard({
    required this.namaPetugas,
    required this.kodeGudang,
    required this.daftarPengiriman,
    required this.daftarStok,
    this.kapasitasGudang = 1000,
    this.ambangStokKritis = 10,
    this.jumlahStokKritis,
    this.jumlahAntreanSinkron = 0,
    this.sinkronisasiTerhubung = false,
  });

  int get totalPengiriman => daftarPengiriman.length;

  double get totalNilaiBarang =>
      daftarPengiriman.fold(0.0, (total, p) => total + p.nilaiBarang);

  int get totalStok => daftarStok.fold(0, (total, s) => total + s.jumlah);

  int get stokKritis =>
      jumlahStokKritis ?? daftarStok.where((s) => s.isKritis).length;

  bool get kosong => daftarPengiriman.isEmpty && daftarStok.isEmpty;

  RingkasanDistribusi get ringkasanDistribusi => RingkasanDistribusi.dariData(
    daftarPengiriman: daftarPengiriman,
    totalStok: totalStok,
    kapasitasGudang: kapasitasGudang,
  );
}

class DashboardPage extends StatefulWidget {
  final bool modeGelap;
  final ValueChanged<bool>? onUbahModeGelap;
  final Future<DataDashboard> Function()? sumberData;
  final Preferensi? preferensi;
  final PengirimanRepository? pengirimanRepo;
  final StokRepository? stokRepo;
  final OrderCache? orderCache;
  final VoidCallback? onBukaPengiriman;
  final VoidCallback? onBukaStok;
  final VoidCallback? onBukaPeta;
  final VoidCallback? onBukaPindai;
  final VoidCallback? onBukaHitungTarif;
  final VoidCallback? onBukaProfil;
  final int refreshSignal;

  const DashboardPage({
    super.key,
    required this.modeGelap,
    this.onUbahModeGelap,
    this.sumberData,
    this.preferensi,
    this.pengirimanRepo,
    this.stokRepo,
    this.orderCache,
    this.onBukaPengiriman,
    this.onBukaStok,
    this.onBukaPeta,
    this.onBukaPindai,
    this.onBukaHitungTarif,
    this.onBukaProfil,
    this.refreshSignal = 0,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final Preferensi _pref;
  late final PengirimanRepository _pengirimanRepo;
  late final StokRepository _stokRepo;
  late final OrderCache _orderCache;
  late Future<DataDashboard> _future;

  @override
  void initState() {
    super.initState();
    _pref = widget.preferensi ?? Preferensi();
    _pengirimanRepo = widget.pengirimanRepo ?? PengirimanRepository.instance;
    _stokRepo = widget.stokRepo ?? StokRepository.instance;
    _orderCache = widget.orderCache ?? OrderCache.instance;
    _future = _ambilData();
  }

  @override
  void didUpdateWidget(covariant DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      _muatUlang();
    }
  }

  Future<DataDashboard> _ambilData() async {
    if (widget.sumberData != null) {
      return widget.sumberData!();
    }
    await _pengirimanRepo.isiDataAwalJikaKosong();
    final nama = await _pref.ambilPetugas();
    final gudang = await _pref.ambilGudangTerakhir();
    final daftarPengiriman = await _pengirimanRepo.ambilSemua();
    final stok = await _stokRepo.ambilSemua(kodeGudang: gudang);
    final jumlahStokKritis = await _stokRepo.hitungStokKritis(gudang);
    final stokBelumTersinkron = await _stokRepo.hitungBelumTersinkron();
    final orderTertunda = await _orderCache.hitungOrderTertunda();

    return DataDashboard(
      namaPetugas: (nama == null || nama.trim().isEmpty)
          ? 'Petugas'
          : nama.trim(),
      kodeGudang: gudang,
      daftarPengiriman: daftarPengiriman,
      daftarStok: stok,
      kapasitasGudang: kapasitasUntukGudang(gudang),
      jumlahStokKritis: jumlahStokKritis,
      jumlahAntreanSinkron: stokBelumTersinkron + orderTertunda,
      sinkronisasiTerhubung: true,
    );
  }

  Future<void> _muatUlang() async {
    setState(() {
      _future = _ambilData();
    });
    try {
      await _future;
    } catch (_) {
      // Ditangani oleh FutureBuilder pada kondisi gagal.
    }
  }

  Future<void> _bukaProfilDefault() async {
    if (widget.onBukaProfil != null) {
      widget.onBukaProfil!();
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ProfilPengaturanPage(
          modeGelap: widget.modeGelap,
          onUbahModeGelap: widget.onUbahModeGelap,
        ),
      ),
    );
    if (!mounted) return;
    _muatUlang();
  }

  String _formatRupiah(double nilai) {
    final teks = nilai.round().toString();
    final hasil = teks.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    return 'Rp$hasil';
  }

  String _inisial(String nama) {
    final bersih = nama.trim();
    if (bersih.isEmpty) return 'P';
    final kata = bersih.split(RegExp(r'\s+'));
    if (kata.length == 1) return kata.first.substring(0, 1).toUpperCase();
    return (kata[0].substring(0, 1) + kata[1].substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    final warnaTeksUtama = gelap
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final warnaTeksSekunder = gelap
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);
    final warnaAksen = gelap
        ? const Color(0xFF60A5FA)
        : const Color(0xFF1D4ED8);
    final warnaAksenLatar = gelap
        ? const Color(0xFF172554)
        : const Color(0xFFEFF6FF);

    return Scaffold(
      appBar: AppBar(
        title: const Text('SiLog'),
        actions: [
          if (widget.onUbahModeGelap != null)
            IconButton(
              tooltip: widget.modeGelap ? 'Mode Terang' : 'Mode Gelap',
              icon: Icon(
                widget.modeGelap
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
              ),
              onPressed: () => widget.onUbahModeGelap!(!widget.modeGelap),
            ),
          IconButton(
            tooltip: 'Profil & Pengaturan',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: _bukaProfilDefault,
          ),
        ],
      ),
      body: FutureBuilder<DataDashboard>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 48,
                      color: gelap
                          ? const Color(0xFFF87171)
                          : const Color(0xFFB91C1C),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Gagal memuat ringkasan operasional',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: warnaTeksUtama,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${snapshot.error}',
                      style: TextStyle(fontSize: 13, color: warnaTeksSekunder),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _muatUlang,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Muat Ulang'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final data = snapshot.data!;
          if (data.kosong) {
            return RefreshIndicator(
              onRefresh: _muatUlang,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 64),
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 56,
                    color: warnaTeksSekunder,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Belum ada data operasional',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: warnaTeksUtama,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tambahkan data pengiriman atau stok gudang ${data.kodeGudang} untuk melihat ringkasan KPI.',
                    style: TextStyle(fontSize: 13, color: warnaTeksSekunder),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      if (widget.onBukaPengiriman != null)
                        SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: widget.onBukaPengiriman,
                            icon: const Icon(Icons.local_shipping_outlined),
                            label: const Text('Buka Pengiriman'),
                          ),
                        ),
                      if (widget.onBukaStok != null)
                        SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: widget.onBukaStok,
                            icon: const Icon(Icons.inventory_2_outlined),
                            label: const Text('Buka Stok'),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }

          final warnaKartu = gelap ? const Color(0xFF111827) : Colors.white;
          final warnaBorder = gelap
              ? const Color(0xFF1F2937)
              : const Color(0xFFE2E8F0);
          final warnaKritis = gelap
              ? const Color(0xFFF87171)
              : const Color(0xFFB91C1C);
          final warnaPeringatan = gelap
              ? const Color(0xFFFBBF24)
              : const Color(0xFFB45309);
          final warnaAman = gelap
              ? const Color(0xFF4ADE80)
              : const Color(0xFF15803D);

          final nilaiAntrean = data.sinkronisasiTerhubung
              ? '${data.jumlahAntreanSinkron}'
              : '-';
          final sublabelAntrean = data.sinkronisasiTerhubung
              ? 'Menunggu kirim ke API'
              : 'Menunggu integrasi sync';
          final warnaIkonAntrean =
              (data.sinkronisasiTerhubung && data.jumlahAntreanSinkron > 0)
              ? warnaPeringatan
              : warnaTeksSekunder;

          final secondaryKpis = [
            _KpiCardData(
              label: 'Stok Kritis',
              nilai: '${data.stokKritis}',
              sublabel: 'Di bawah stok minimum',
              ikon: Icons.warning_amber_rounded,
              warnaIkon: data.stokKritis > 0 ? warnaKritis : warnaAman,
              onTap: widget.onBukaStok,
            ),
            _KpiCardData(
              label: 'Antrean Sinkronisasi',
              nilai: nilaiAntrean,
              sublabel: sublabelAntrean,
              ikon: Icons.cloud_upload_outlined,
              warnaIkon: warnaIkonAntrean,
              onTap: widget.onBukaStok,
            ),
          ];

          return RefreshIndicator(
            onRefresh: _muatUlang,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Material(
                        color: warnaKartu,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: warnaBorder),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: warnaAksenLatar,
                                foregroundColor: warnaAksen,
                                child: Text(
                                  _inisial(data.namaPetugas),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Halo, ${data.namaPetugas}',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: warnaTeksUtama,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: warnaAksenLatar,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: Text(
                                            data.kodeGudang,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: warnaAksen,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          'Ringkasan operasional gudang aktif',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: warnaTeksSekunder,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _KartuKpiUtama(
                        nilaiBarang: _formatRupiah(data.totalNilaiBarang),
                        totalPengiriman: '${data.totalPengiriman}',
                        onTap: widget.onBukaPengiriman,
                      ),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final lebar = constraints.maxWidth;
                          const spasi = 12.0;
                          final lebarKartu = (lebar - spasi) / 2;
                          return Wrap(
                            spacing: spasi,
                            runSpacing: spasi,
                            children: secondaryKpis.map((item) {
                              return SizedBox(
                                width: lebarKartu,
                                child: _KartuKpi(data: item),
                              );
                            }).toList(),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      GrafikDistribusiCard(
                        ringkasan: data.ringkasanDistribusi,
                        kodeGudang: data.kodeGudang,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Aksi Cepat',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: warnaTeksUtama,
                        ),
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final lebar = constraints.maxWidth;
                          final satuBaris = lebar >= 520;
                          final aksi = [
                            _AksiCepatButton(
                              label: 'Pindai QR',
                              ikon: Icons.qr_code_scanner,
                              onPressed: widget.onBukaPindai,
                            ),
                            _AksiCepatButton(
                              label: 'Hitung Tarif',
                              ikon: Icons.calculate_outlined,
                              onPressed: widget.onBukaHitungTarif,
                            ),
                            _AksiCepatButton(
                              label: 'Peta Armada',
                              ikon: Icons.map_outlined,
                              onPressed: widget.onBukaPeta,
                            ),
                          ];
                          if (satuBaris) {
                            return Row(
                              children: [
                                Expanded(child: aksi[0]),
                                const SizedBox(width: 10),
                                Expanded(child: aksi[1]),
                                const SizedBox(width: 10),
                                Expanded(child: aksi[2]),
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: aksi[0]),
                                  const SizedBox(width: 10),
                                  Expanded(child: aksi[1]),
                                ],
                              ),
                              const SizedBox(height: 10),
                              aksi[2],
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _KpiCardData {
  final String label;
  final String nilai;
  final String sublabel;
  final IconData ikon;
  final Color warnaIkon;
  final VoidCallback? onTap;

  const _KpiCardData({
    required this.label,
    required this.nilai,
    required this.sublabel,
    required this.ikon,
    required this.warnaIkon,
    this.onTap,
  });
}

class _KartuKpiUtama extends StatelessWidget {
  final String nilaiBarang;
  final String totalPengiriman;
  final VoidCallback? onTap;

  const _KartuKpiUtama({
    required this.nilaiBarang,
    required this.totalPengiriman,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    final warnaLatar = gelap
        ? const Color(0xFF172554)
        : const Color(0xFFEFF6FF);
    final warnaBorder = gelap
        ? const Color(0xFF1D4ED8)
        : const Color(0xFFBFDBFE);
    final warnaAksen = gelap
        ? const Color(0xFF93C5FD)
        : const Color(0xFF1E40AF);
    final warnaTeksUtama = gelap
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final warnaTeksSekunder = gelap
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF334155);
    final warnaPemisah = gelap
        ? const Color(0xFF1E3A8A)
        : const Color(0xFFBFDBFE);

    return Material(
      color: warnaLatar,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: warnaBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final sempit = constraints.maxWidth < 310;
              final blokNilai = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.payments_outlined, size: 16, color: warnaAksen),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Total Nilai Barang',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: warnaAksen,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      nilaiBarang,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: warnaTeksUtama,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Nilai kiriman aktif',
                    style: TextStyle(fontSize: 12, color: warnaTeksSekunder),
                  ),
                ],
              );

              final blokJumlah = Column(
                crossAxisAlignment: sempit
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.local_shipping_outlined,
                        size: 16,
                        color: warnaAksen,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Total Pengiriman',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: warnaAksen,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    totalPengiriman,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: warnaTeksUtama,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Resi tercatat',
                    style: TextStyle(fontSize: 12, color: warnaTeksSekunder),
                  ),
                ],
              );

              if (sempit) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    blokNilai,
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1, color: warnaPemisah),
                    ),
                    blokJumlah,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: blokNilai),
                  Container(
                    width: 1,
                    height: 64,
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    color: warnaPemisah,
                  ),
                  blokJumlah,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _KartuKpi extends StatelessWidget {
  final _KpiCardData data;

  const _KartuKpi({required this.data});

  @override
  Widget build(BuildContext context) {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    final warnaKartu = gelap ? const Color(0xFF111827) : Colors.white;
    final warnaBorder = gelap
        ? const Color(0xFF1F2937)
        : const Color(0xFFE2E8F0);
    final warnaTeksUtama = gelap
        ? const Color(0xFFF8FAFC)
        : const Color(0xFF0F172A);
    final warnaTeksSekunder = gelap
        ? const Color(0xFF94A3B8)
        : const Color(0xFF475569);

    return Material(
      color: warnaKartu,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: warnaBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: data.onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      data.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: warnaTeksSekunder,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(data.ikon, size: 18, color: data.warnaIkon),
                ],
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  data.nilai,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: warnaTeksUtama,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                data.sublabel,
                style: TextStyle(fontSize: 11, color: warnaTeksSekunder),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AksiCepatButton extends StatelessWidget {
  final String label;
  final IconData ikon;
  final VoidCallback? onPressed;

  const _AksiCepatButton({
    required this.label,
    required this.ikon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 48,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: gelap ? const Color(0xFF111827) : Colors.white,
          foregroundColor: gelap
              ? const Color(0xFFF8FAFC)
              : const Color(0xFF0F172A),
          side: BorderSide(
            color: gelap ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        icon: Icon(
          ikon,
          size: 18,
          color: gelap ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
        ),
        label: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
