import 'package:flutter/material.dart';
import '../data/data_contoh.dart';
import '../data/order_cache.dart';
import '../data/pengiriman_repository.dart';
import '../data/preferensi.dart';
import '../data/stok_repository.dart';
import '../model/pengiriman.dart';
import 'daftar_pengiriman_page.dart';
import 'dashboard_page.dart';
import 'order_page.dart';
import 'peta_armada_page.dart';
import 'pindai_page.dart';
import 'profil_pengaturan_page.dart';
import 'simulasi_layanan_page.dart';
import 'stok_page.dart';

class MainShellPage extends StatefulWidget {
  final bool modeGelap;
  final ValueChanged<bool>? onUbahModeGelap;
  final Future<DataDashboard> Function()? sumberDataDashboard;
  final Preferensi? preferensi;
  final PengirimanRepository? pengirimanRepo;
  final StokRepository? stokRepo;
  final OrderCache? orderCache;
  final Widget? halamanPengiriman;
  final Widget? halamanStok;
  final Widget? halamanSimulasiLayanan;
  final List<Pengiriman>? daftarPengirimanPeta;

  const MainShellPage({
    super.key,
    required this.modeGelap,
    this.onUbahModeGelap,
    this.sumberDataDashboard,
    this.preferensi,
    this.pengirimanRepo,
    this.stokRepo,
    this.orderCache,
    this.halamanPengiriman,
    this.halamanStok,
    this.halamanSimulasiLayanan,
    this.daftarPengirimanPeta,
  });

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  int _indeksTab = 0;
  int _refreshDashboard = 0;
  final Set<int> _tabDibuka = {0};

  void _pilihTab(int indeks) {
    setState(() {
      _indeksTab = indeks;
      _tabDibuka.add(indeks);
      if (indeks == 0) {
        _refreshDashboard++;
      }
    });
  }

  Future<void> _bukaPetaArmada() async {
    List<Pengiriman> daftar;
    if (widget.daftarPengirimanPeta != null) {
      daftar = widget.daftarPengirimanPeta!;
    } else {
      try {
        final repo = widget.pengirimanRepo ?? PengirimanRepository.instance;
        await repo.isiDataAwalJikaKosong();
        daftar = await repo.ambilSemua();
      } catch (_) {
        daftar = List<Pengiriman>.from(dataPengiriman);
      }
    }
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => PetaArmadaPage(daftarPengiriman: daftar),
      ),
    );
    if (!mounted) return;
    setState(() => _refreshDashboard++);
  }

  Future<void> _bukaPindai() async {
    await Navigator.push<Object?>(
      context,
      MaterialPageRoute(builder: (_) => const PindaiPage()),
    );
    if (!mounted) return;
    setState(() => _refreshDashboard++);
  }

  Future<void> _bukaOrderWeb() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const OrderPage()),
    );
    if (!mounted) return;
    setState(() => _refreshDashboard++);
  }

  Future<void> _bukaSimulasiLayanan() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            widget.halamanSimulasiLayanan ?? const SimulasiLayananPage(),
      ),
    );
    if (!mounted) return;
    setState(() => _refreshDashboard++);
  }

  Future<void> _bukaProfil() async {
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
    setState(() => _refreshDashboard++);
  }

  Widget _bangunTab(int indeks) {
    if (!_tabDibuka.contains(indeks)) {
      return const SizedBox.shrink();
    }
    switch (indeks) {
      case 0:
        return DashboardPage(
          modeGelap: widget.modeGelap,
          onUbahModeGelap: widget.onUbahModeGelap,
          sumberData: widget.sumberDataDashboard,
          preferensi: widget.preferensi,
          pengirimanRepo: widget.pengirimanRepo,
          stokRepo: widget.stokRepo,
          orderCache: widget.orderCache,
          refreshSignal: _refreshDashboard,
          onBukaPengiriman: () => _pilihTab(1),
          onBukaStok: () => _pilihTab(2),
          onBukaPeta: _bukaPetaArmada,
          onBukaPindai: _bukaPindai,
          onBukaHitungTarif: _bukaSimulasiLayanan,
          onBukaProfil: _bukaProfil,
        );
      case 1:
        return widget.halamanPengiriman ??
            DaftarPengirimanPage(
              modeGelap: widget.modeGelap,
              onUbahModeGelap: widget.onUbahModeGelap,
            );
      case 2:
        return widget.halamanStok ?? StokPage(aktif: _indeksTab == 2);
      case 3:
      default:
        return _LayananPetaTab(
          modeGelap: widget.modeGelap,
          onUbahModeGelap: widget.onUbahModeGelap,
          onBukaPeta: _bukaPetaArmada,
          onBukaOrder: _bukaOrderWeb,
          onBukaSimulasi: _bukaSimulasiLayanan,
          onBukaPindai: _bukaPindai,
          onBukaProfil: _bukaProfil,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _indeksTab,
        children: List.generate(4, _bangunTab),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indeksTab,
        onDestinationSelected: _pilihTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_shipping_outlined),
            selectedIcon: Icon(Icons.local_shipping),
            label: 'Pengiriman',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Stok',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Layanan',
          ),
        ],
      ),
    );
  }
}

class _LayananPetaTab extends StatelessWidget {
  final bool modeGelap;
  final ValueChanged<bool>? onUbahModeGelap;
  final VoidCallback onBukaPeta;
  final VoidCallback onBukaOrder;
  final VoidCallback onBukaSimulasi;
  final VoidCallback onBukaPindai;
  final VoidCallback onBukaProfil;

  const _LayananPetaTab({
    required this.modeGelap,
    required this.onUbahModeGelap,
    required this.onBukaPeta,
    required this.onBukaOrder,
    required this.onBukaSimulasi,
    required this.onBukaPindai,
    required this.onBukaProfil,
  });

  Widget _tileMenu({
    required BuildContext context,
    required IconData ikon,
    required String judul,
    required String deskripsi,
    required VoidCallback onTap,
    String? badge,
    bool unggulan = false,
  }) {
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
    final warnaAksenLatar = unggulan
        ? (gelap ? const Color(0xFF1E3A8A) : const Color(0xFFDBEAFE))
        : (gelap ? const Color(0xFF172554) : const Color(0xFFEFF6FF));

    return ListTile(
      contentPadding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: unggulan ? 10 : 6,
      ),
      leading: Container(
        width: unggulan ? 44 : 40,
        height: unggulan ? 44 : 40,
        decoration: BoxDecoration(
          color: warnaAksenLatar,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(ikon, size: unggulan ? 24 : 21, color: warnaAksen),
      ),
      title: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            judul,
            style: TextStyle(
              fontSize: unggulan ? 16 : 14,
              fontWeight: FontWeight.w700,
              color: warnaTeksUtama,
            ),
          ),
          if (badge != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: gelap
                    ? const Color(0xFF1F2937)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                badge,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: warnaTeksSekunder,
                ),
              ),
            ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          deskripsi,
          style: TextStyle(fontSize: 12, color: warnaTeksSekunder),
        ),
      ),
      trailing: Icon(Icons.chevron_right, color: warnaTeksSekunder),
      onTap: onTap,
    );
  }

  Widget _judulBagian(String teks, Color warna) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        teks,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: warna,
        ),
      ),
    );
  }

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
    final warnaUnggulanLatar = gelap
        ? const Color(0xFF172554)
        : const Color(0xFFEFF6FF);
    final warnaUnggulanBorder = gelap
        ? const Color(0xFF1D4ED8)
        : const Color(0xFFBFDBFE);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Layanan & Peta'),
        actions: [
          if (onUbahModeGelap != null)
            IconButton(
              tooltip: modeGelap ? 'Mode Terang' : 'Mode Gelap',
              icon: Icon(
                modeGelap
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
              ),
              onPressed: () => onUbahModeGelap!(!modeGelap),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Akses cepat modul pelacakan, layanan web, pemindai barang, dan keamanan akun petugas.',
                  style: TextStyle(fontSize: 13, color: warnaTeksSekunder),
                ),
                const SizedBox(height: 16),
                _judulBagian('Operasional & Pelacakan', warnaTeksUtama),
                Material(
                  color: warnaUnggulanLatar,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: warnaUnggulanBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _tileMenu(
                    context: context,
                    ikon: Icons.map_outlined,
                    judul: 'Peta Armada',
                    deskripsi:
                        'Pantau posisi armada, filter layer, dan lihat bukti serah terima pada peta.',
                    unggulan: true,
                    onTap: onBukaPeta,
                  ),
                ),
                const SizedBox(height: 12),
                Material(
                  color: warnaKartu,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: warnaBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      _tileMenu(
                        context: context,
                        ikon: Icons.cloud_outlined,
                        judul: 'Order Layanan Web',
                        deskripsi:
                            'Lihat, cari, kirim, dan kelola daftar order dengan cadangan lokal offline.',
                        onTap: onBukaOrder,
                      ),
                      Divider(height: 1, indent: 68, color: warnaBorder),
                      _tileMenu(
                        context: context,
                        ikon: Icons.calculate_outlined,
                        judul: 'Simulasi Tarif Multi-Moda',
                        deskripsi:
                            'Perbandingan tarif Truk, Kereta Api, Kapal, dan Udara beserta estimasi hari.',
                        onTap: onBukaSimulasi,
                      ),
                      Divider(height: 1, indent: 68, color: warnaBorder),
                      _tileMenu(
                        context: context,
                        ikon: Icons.qr_code_scanner,
                        judul: 'Pindai Kode Barang',
                        deskripsi:
                            'Gunakan kamera untuk memindai QR/barcode dan menambah stok gudang aktif.',
                        onTap: onBukaPindai,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _judulBagian('Akun & Keamanan', warnaTeksUtama),
                Material(
                  color: warnaKartu,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: warnaBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _tileMenu(
                    context: context,
                    ikon: Icons.verified_user_outlined,
                    judul: 'Profil & Keamanan Token',
                    deskripsi:
                        'Kelola nama petugas, tema aplikasi, dan token sesi terenkripsi.',
                    onTap: onBukaProfil,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
