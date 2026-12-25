import 'package:flutter/material.dart';
import '../data/stok_repository.dart';
import '../model/mutasi_stok.dart';

class RiwayatMutasiPage extends StatefulWidget {
  final StokRepository? repo;
  final String? kodeGudangAwal;

  const RiwayatMutasiPage({
    super.key,
    this.repo,
    this.kodeGudangAwal,
  });

  @override
  State<RiwayatMutasiPage> createState() => _RiwayatMutasiPageState();
}

class _RiwayatMutasiPageState extends State<RiwayatMutasiPage> {
  late final StokRepository _repo;
  List<MutasiStok> _daftar = [];
  bool _memuat = true;
  String? _pesanError;
  String? _filterSumber; // null = Semua, 'Scan QR', 'Manual'
  bool _hanyaGudangAktif = false;

  @override
  void initState() {
    super.initState();
    _repo = widget.repo ?? StokRepository.instance;
    _hanyaGudangAktif = widget.kodeGudangAwal != null;
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _memuat = true;
      _pesanError = null;
    });
    try {
      final data = await _repo.ambilRiwayatMutasi(
        kodeGudang: _hanyaGudangAktif ? widget.kodeGudangAwal : null,
        sumber: _filterSumber,
      );
      if (!mounted) return;
      setState(() {
        _daftar = data;
        _memuat = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pesanError = 'Gagal memuat riwayat mutasi: $e';
        _memuat = false;
      });
    }
  }

  String _formatWaktu(DateTime dt) {
    String dua(int n) => n.toString().padLeft(2, '0');
    return '${dua(dt.day)}/${dua(dt.month)}/${dt.year} ${dua(dt.hour)}:${dua(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    final warnaMasukLatar = gelap
        ? const Color(0xFF052E16)
        : const Color(0xFFDCFCE7);
    final warnaMasukTeks = gelap
        ? const Color(0xFF4ADE80)
        : const Color(0xFF15803D);
    final warnaKeluarLatar = gelap
        ? const Color(0xFF450A0A)
        : const Color(0xFFFEE2E2);
    final warnaKeluarTeks = gelap
        ? const Color(0xFFF87171)
        : const Color(0xFFB91C1C);
    final warnaQrLatar = gelap
        ? const Color(0xFF172554)
        : const Color(0xFFDBEAFE);
    final warnaQrTeks = gelap
        ? const Color(0xFF93C5FD)
        : const Color(0xFF1D4ED8);
    final warnaManualLatar = gelap
        ? const Color(0xFF1F2937)
        : const Color(0xFFF1F5F9);
    final warnaManualTeks = gelap
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF475569);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Mutasi Barang'),
        actions: [
          IconButton(
            tooltip: 'Muat Ulang',
            icon: const Icon(Icons.refresh),
            onPressed: _muat,
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Semua Sumber'),
                  selected: _filterSumber == null,
                  onSelected: (_) {
                    setState(() => _filterSumber = null);
                    _muat();
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.qr_code_scanner, size: 16),
                  label: const Text('Scan QR'),
                  selected: _filterSumber == 'Scan QR',
                  onSelected: (_) {
                    setState(() => _filterSumber = 'Scan QR');
                    _muat();
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Manual'),
                  selected: _filterSumber == 'Manual',
                  onSelected: (_) {
                    setState(() => _filterSumber = 'Manual');
                    _muat();
                  },
                ),
                if (widget.kodeGudangAwal != null) ...[
                  const SizedBox(width: 8),
                  FilterChip(
                    label: Text('Gudang ${widget.kodeGudangAwal}'),
                    selected: _hanyaGudangAktif,
                    onSelected: (aktif) {
                      setState(() => _hanyaGudangAktif = aktif);
                      _muat();
                    },
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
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
                : _daftar.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.history_toggle_off,
                            size: 56,
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Belum ada catatan mutasi barang',
                            style: TextStyle(fontWeight: FontWeight.w600),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Perubahan stok lewat tombol +/-, Form Stok, atau Scan QR akan muncul di sini.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _muat,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _daftar.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final m = _daftar[i];
                        final masuk = m.delta >= 0;
                        final dariQr = m.sumber == 'Scan QR';

                        return Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: masuk
                                  ? warnaMasukLatar
                                  : warnaKeluarLatar,
                              foregroundColor: masuk
                                  ? warnaMasukTeks
                                  : warnaKeluarTeks,
                              child: Text(
                                m.teksDelta,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            title: Text(
                              '${m.kodeBarang} • ${m.namaBarang}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: dariQr
                                          ? warnaQrLatar
                                          : warnaManualLatar,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      m.sumber,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: dariQr
                                            ? warnaQrTeks
                                            : warnaManualTeks,
                                      ),
                                    ),
                                  ),
                                  if (m.kodeGudang.isNotEmpty)
                                    Text(
                                      m.kodeGudang,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelSmall,
                                    ),
                                  Text(
                                    _formatWaktu(m.waktu),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
