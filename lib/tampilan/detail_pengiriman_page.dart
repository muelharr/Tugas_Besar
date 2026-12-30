import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../data/layanan_lokasi.dart';
import '../data/pengiriman_repository.dart';
import '../model/pengiriman.dart';
import '../widget/kartu_resi_dialog.dart';
import '../widget/timeline_status.dart';

class DetailPengirimanPage extends StatefulWidget {
  final Pengiriman pengiriman;
  final PengirimanRepository? repository;
  final LayananLokasi? layananLokasi;

  const DetailPengirimanPage({
    super.key,
    required this.pengiriman,
    this.repository,
    this.layananLokasi,
  });

  @override
  State<DetailPengirimanPage> createState() => _DetailPengirimanPageState();
}

class _DetailPengirimanPageState extends State<DetailPengirimanPage> {
  final _picker = ImagePicker();
  bool _sedangBacaLokasi = false;
  bool _sedangMenyimpan = false;

  LayananLokasi get _layananLokasi => widget.layananLokasi ?? LayananLokasi();

  PengirimanRepository get _repo =>
      widget.repository ?? PengirimanRepository.instance;

  static const _urutanStatus = [
    'Draft',
    'Menunggu Pickup',
    'Dalam Perjalanan',
    'Tiba di Kota Tujuan',
    'Diterima',
  ];

  String? get _statusBerikutnya {
    final idx = _urutanStatus.indexOf(widget.pengiriman.status);
    if (idx < 0 || idx >= _urutanStatus.length - 1) return null;
    return _urutanStatus[idx + 1];
  }

  String _formatTanggalIndonesia(DateTime dt) {
    const namaBulan = [
      '',
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    final bulan = (dt.month >= 1 && dt.month <= 12)
        ? namaBulan[dt.month]
        : '${dt.month}';
    return '${dt.day} $bulan ${dt.year}';
  }

  String _formatRupiah(double nilai) {
    final str = nilai.toStringAsFixed(0);
    final regExp = RegExp(r'\B(?=(\d{3})+(?!\d))');
    return 'Rp${str.replaceAllMapped(regExp, (m) => '.')}';
  }

  Widget _baris(
    String label,
    String nilai, {
    bool isBold = false,
    bool showDivider = true,
  }) {
    final skema = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 13, color: skema.onSurfaceVariant),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  nilai,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
                    color: skema.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          Divider(height: 1, thickness: 1, color: skema.outlineVariant),
      ],
    );
  }

  Widget _buildSectionCard({
    required String title,
    required List<Widget> children,
  }) {
    final skema = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: skema.surfaceContainerLow,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: skema.outline, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: skema.surfaceContainerHighest,
              border: Border(
                bottom: BorderSide(color: skema.outline, width: 1.5),
              ),
            ),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: skema.onSurfaceVariant,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(children: children),
          ),
        ],
      ),
    );
  }

  Future<void> _majukanStatus(String statusBaru) async {
    setState(() => _sedangMenyimpan = true);
    try {
      widget.pengiriman.ubahStatus(statusBaru);
      await _repo.perbarui(widget.pengiriman);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status diubah menjadi $statusBaru')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal memperbarui status: $e')));
    } finally {
      if (mounted) {
        setState(() => _sedangMenyimpan = false);
      }
    }
  }

  Future<void> _tandaiDiterima() async {
    setState(() => _sedangBacaLokasi = true);
    String? alasanGagal;
    try {
      final pos = await _layananLokasi.posisiSekarang().timeout(
        const Duration(seconds: 4),
      );
      widget.pengiriman.catatSerahTerima(
        latitude: pos.latitude,
        longitude: pos.longitude,
      );
      await _repo.perbarui(widget.pengiriman);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Status diubah menjadi Diterima '
            '(${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)})',
          ),
        ),
      );
    } on TimeoutException {
      alasanGagal =
          'Pembacaan lokasi GPS melebihi batas waktu (timeout). '
          'Browser atau perangkat mungkin tidak merespons permintaan lokasi.';
    } on LokasiDitolak catch (e) {
      alasanGagal = e.pesan;
    } catch (e) {
      alasanGagal = 'Gagal membaca lokasi: $e';
    } finally {
      if (mounted) {
        setState(() => _sedangBacaLokasi = false);
      }
    }

    if (alasanGagal != null && mounted) {
      await _konfirmasiDiterimaTanpaLokasi(alasanGagal);
    }
  }

  Future<void> _konfirmasiDiterimaTanpaLokasi(String alasan) async {
    final lanjut = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Lokasi GPS Tidak Tersedia',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          '$alasan\n\nTetap tandai pengiriman ini sebagai Diterima tanpa koordinat GPS?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tandai Diterima'),
          ),
        ],
      ),
    );

    if (lanjut != true || !mounted) return;
    await _majukanStatus('Diterima');
  }

  Future<void> _ambilFoto(ImageSource sumber) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: sumber,
        maxWidth: 1280,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      widget.pengiriman.fotoBuktiBytes = bytes;
      widget.pengiriman.namaFotoBukti = file.name;
      await _repo.perbarui(widget.pengiriman);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Foto bukti ${file.name} berhasil ditambahkan')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal mengambil foto: $e')));
    }
  }

  Future<void> _bukaKartuResi() async {
    await showDialog<void>(
      context: context,
      builder: (_) => KartuResiDialog(pengiriman: widget.pengiriman),
    );
  }

  Future<void> _konfirmasiHapus(BuildContext context) async {
    final setuju = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Konfirmasi Hapus',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus pengiriman dengan nomor resi ${widget.pengiriman.resi}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (setuju == true && context.mounted) {
      await _repo.hapus(widget.pengiriman.resi);
      if (!context.mounted) return;
      Navigator.pop(context, 'HAPUS');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pengiriman = widget.pengiriman;
    final adaKoordinat =
        pengiriman.latitudeDiterima != null &&
        pengiriman.longitudeDiterima != null;
    final tema = Theme.of(context);
    final skema = tema.colorScheme;

    return Scaffold(
      backgroundColor: tema.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: skema.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: skema.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Detail Pengiriman',
          style: TextStyle(
            color: skema.onSurface,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.qr_code_2, color: skema.onSurface),
            tooltip: 'Kartu Resi',
            onPressed: _bukaKartuResi,
          ),
          IconButton(
            icon: Icon(Icons.delete_outline, color: skema.error),
            tooltip: 'Hapus Pengiriman',
            onPressed: () => _konfirmasiHapus(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSectionCard(
              title: 'NOMOR RESI & STATUS TERKINI',
              children: [
                _baris('Nomor Resi:', pengiriman.resi, isBold: true),
                _baris(
                  'Status:',
                  pengiriman.status,
                  isBold: true,
                  showDivider: adaKoordinat,
                ),
                if (adaKoordinat)
                  _baris(
                    'Koordinat Diterima:',
                    '${pengiriman.latitudeDiterima!.toStringAsFixed(6)}, '
                        '${pengiriman.longitudeDiterima!.toStringAsFixed(6)}',
                    showDivider: false,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              title: 'PROGRES STATUS PENGIRIMAN',
              children: [
                TimelineStatusPengiriman(
                  statusSaatIni: pengiriman.status,
                  riwayatWaktuStatus: pengiriman.riwayatWaktuStatus,
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              title: 'TANGGAL KIRIM & ESTIMASI TIBA',
              children: [
                _baris(
                  'Tanggal Kirim:',
                  _formatTanggalIndonesia(pengiriman.tanggalKirim),
                ),
                _baris('Gudang Asal:', pengiriman.asal.nama),
                _baris('Kota Tujuan:', pengiriman.kotaTujuan),
                _baris(
                  'Estimasi Tiba:',
                  pengiriman.estimasiHari == null
                      ? '-'
                      : _formatTanggalIndonesia(
                          pengiriman.tanggalKirim.add(
                            Duration(days: pengiriman.estimasiHari!),
                          ),
                        ),
                  showDivider:
                      pengiriman.kodeModa != null ||
                      pengiriman.ongkosKirim != null,
                ),
                if (pengiriman.kodeModa != null)
                  _baris(
                    'Moda Layanan:',
                    pengiriman.kodeModa!,
                    isBold: true,
                    showDivider: pengiriman.ongkosKirim != null,
                  ),
                if (pengiriman.ongkosKirim != null)
                  _baris(
                    'Ongkos Kirim:',
                    _formatRupiah(pengiriman.ongkosKirim!),
                    isBold: true,
                    showDivider: false,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              title: 'RINCIAN BARANG & NILAI KIRIMAN',
              children: [
                _baris('Kode Barang:', pengiriman.barang.kode),
                _baris('Nama Barang:', pengiriman.barang.nama, isBold: true),
                if (pengiriman.barang.beratKg > 0)
                  _baris('Berat Barang:', '${pengiriman.barang.beratKg} kg'),
                _baris('Jumlah:', '${pengiriman.jumlah}'),
                _baris(
                  'Nilai Barang:',
                  _formatRupiah(pengiriman.nilaiBarang),
                  isBold: true,
                  showDivider: false,
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              title: 'DATA PENERIMA',
              children: [
                if (pengiriman.pelanggan != null) ...[
                  _baris(
                    'Nama Penerima:',
                    pengiriman.pelanggan!.nama,
                    isBold: true,
                  ),
                  _baris('Nomor Telepon:', pengiriman.pelanggan!.telepon),
                  _baris(
                    'Ringkasan Alamat:',
                    pengiriman.pelanggan!.alamatRingkas(),
                  ),
                  _baris(
                    'Alamat Lengkap:',
                    pengiriman.pelanggan!.alamat,
                    showDivider: false,
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Data penerima belum tersedia',
                      style: TextStyle(
                        color: skema.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _buildSectionCard(
              title: 'BUKTI SERAH TERIMA',
              children: [
                if (pengiriman.fotoBuktiBytes != null) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Image.memory(
                      pengiriman.fotoBuktiBytes!,
                      height: 220,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    pengiriman.namaFotoBukti ?? 'Foto bukti',
                    style: TextStyle(
                      fontSize: 12,
                      color: skema.onSurfaceVariant,
                    ),
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Belum ada foto bukti serah terima',
                      style: TextStyle(
                        color: skema.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: skema.onSurface,
                          side: BorderSide(color: skema.outline),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        onPressed: () => _ambilFoto(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined, size: 18),
                        label: const Text('Kamera'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: skema.onSurface,
                          side: BorderSide(color: skema.outline),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        onPressed: () => _ambilFoto(ImageSource.gallery),
                        icon: const Icon(
                          Icons.photo_library_outlined,
                          size: 18,
                        ),
                        label: const Text('Galeri'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
            ),
            const SizedBox(height: 24),
            if (_statusBerikutnya != null && _statusBerikutnya != 'Diterima') ...[
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: skema.onSurface,
                    side: BorderSide(color: skema.outline, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  onPressed: _sedangMenyimpan
                      ? null
                      : () => _majukanStatus(_statusBerikutnya!),
                  icon: const Icon(Icons.local_shipping_outlined, size: 18),
                  label: Text(
                    'UBAH KE ${_statusBerikutnya!.toUpperCase()}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_statusBerikutnya == 'Diterima') ...[
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF15803D),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    elevation: 0,
                  ),
                  onPressed: _sedangBacaLokasi ? null : _tandaiDiterima,
                  icon: _sedangBacaLokasi
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.where_to_vote_outlined, size: 18),
                  label: const Text(
                    'TANDAI DITERIMA & CATAT LOKASI',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: skema.primary,
                  side: BorderSide(color: skema.primary, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                onPressed: _bukaKartuResi,
                icon: const Icon(Icons.qr_code_2, size: 18),
                label: const Text(
                  'KARTU RESI',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: skema.primary,
                  foregroundColor: skema.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                  elevation: 0,
                ),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text(
                  'KEMBALI KE DAFTAR',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: skema.error,
                  side: BorderSide(color: skema.error, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                onPressed: () => _konfirmasiHapus(context),
                icon: Icon(
                  Icons.delete_outline,
                  color: skema.error,
                  size: 18,
                ),
                label: Text(
                  'HAPUS PENGIRIMAN',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                    color: skema.error,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
