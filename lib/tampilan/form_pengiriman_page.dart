import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/data_contoh.dart';
import '../data/pengiriman_repository.dart';
import '../layanan/layanan_pengiriman.dart';
import '../model/barang.dart';
import '../model/pelanggan.dart';
import '../model/pengiriman.dart';
import 'simulasi_layanan_page.dart';

class FormPengirimanPage extends StatefulWidget {
  final List<String>? daftarResiAda;
  final PengirimanRepository? repository;
  final HasilSimulasiLayanan? hasilSimulasi;

  const FormPengirimanPage({
    super.key,
    this.daftarResiAda,
    this.repository,
    this.hasilSimulasi,
  });

  @override
  State<FormPengirimanPage> createState() => _FormPengirimanPageState();
}

class _FormPengirimanPageState extends State<FormPengirimanPage> {
  final _formKey = GlobalKey<FormState>();
  final _resiC = TextEditingController();
  final _namaBarangC = TextEditingController();
  final _beratC = TextEditingController();
  final _hargaC = TextEditingController();
  final _jumlahC = TextEditingController();
  final _namaPenerimaC = TextEditingController();
  final _teleponC = TextEditingController();
  final _alamatC = TextEditingController();
  String _kotaTujuan = 'Surabaya';
  DateTime _tanggalKirim = DateTime.now();
  bool _sedangMenyimpan = false;
  HasilSimulasiLayanan? _hasilSimulasi;

  static const _daftarKota = [
    'Surabaya',
    'Makassar',
    'Medan',
    'Denpasar',
    'Jayapura',
  ];

  PengirimanRepository get _repo =>
      widget.repository ?? PengirimanRepository.instance;

  @override
  void initState() {
    super.initState();
    _hasilSimulasi = widget.hasilSimulasi;
    final kota = _hasilSimulasi?.kotaTujuan;
    if (kota != null && _daftarKota.contains(kota)) {
      _kotaTujuan = kota;
    }
    final berat = _hasilSimulasi?.beratKg;
    if (berat != null && berat > 0) {
      _beratC.text = berat.toStringAsFixed(1);
    }
  }

  Future<void> _bukaSimulasi() async {
    final beratAwal = double.tryParse(_beratC.text.trim().replaceAll(',', '.'));
    final hasil = await Navigator.push<HasilSimulasiLayanan>(
      context,
      MaterialPageRoute(
        builder: (_) => SimulasiLayananPage(
          modePilih: true,
          kotaTujuanAwal: _kotaTujuan,
          beratAwalKg: beratAwal,
        ),
      ),
    );
    if (!mounted || hasil == null) return;
    setState(() {
      _hasilSimulasi = hasil;
      if (hasil.kotaTujuan != null && _daftarKota.contains(hasil.kotaTujuan)) {
        _kotaTujuan = hasil.kotaTujuan!;
      }
      if (hasil.beratKg != null && hasil.beratKg! > 0) {
        _beratC.text = hasil.beratKg!.toStringAsFixed(1);
      }
    });
  }

  @override
  void dispose() {
    _resiC.dispose();
    _namaBarangC.dispose();
    _beratC.dispose();
    _hargaC.dispose();
    _jumlahC.dispose();
    _namaPenerimaC.dispose();
    _teleponC.dispose();
    _alamatC.dispose();
    super.dispose();
  }

  String? _wajib(String? v, String label) {
    if (v == null || v.trim().isEmpty) return '$label wajib diisi';
    return null;
  }

  String? _validasiResi(String? v) {
    final dasar = _wajib(v, 'Nomor resi');
    if (dasar != null) return dasar;
    final resi = v!.trim().toUpperCase();
    final pola = RegExp(r'^SLG-\d{4}-\d{4}$');
    if (!pola.hasMatch(resi)) {
      return 'Format resi harus SLG-TAHUN-NOMOR, contoh SLG-2026-0010';
    }
    final listResi =
        widget.daftarResiAda ?? dataPengiriman.map((p) => p.resi).toList();
    if (listResi.contains(resi)) {
      return 'Nomor resi sudah terdaftar, gunakan nomor lain';
    }
    return null;
  }

  String? _validasiBerat(String? v) {
    final dasar = _wajib(v, 'Berat barang');
    if (dasar != null) return dasar;
    final normal = v!.trim().replaceAll(',', '.');
    final berat = double.tryParse(normal);
    if (berat == null) return 'Berat barang harus berupa angka';
    if (berat < 0.1) return 'Berat barang minimal 0,1 kg';
    if (berat > 5000) return 'Berat barang maksimal 5.000 kg';
    return null;
  }

  String? _validasiAngka(String? v, String label, {double min = 1}) {
    final dasar = _wajib(v, label);
    if (dasar != null) return dasar;
    final angka = double.tryParse(v!.trim());
    if (angka == null) return '$label harus berupa angka';
    if (angka < min) return '$label minimal $min';
    return null;
  }

  String? _validasiTelepon(String? v) {
    final dasar = _wajib(v, 'Nomor telepon');
    if (dasar != null) return dasar;
    final bersih = v!.trim();
    if (!RegExp(r'^\d+$').hasMatch(bersih)) {
      return 'Nomor telepon hanya boleh berisi angka';
    }
    if (bersih.length < 10) {
      return 'Nomor telepon minimal 10 digit angka';
    }
    return null;
  }

  String? _validasiTanggal() {
    final batas = DateTime.now().subtract(const Duration(days: 1));
    if (_tanggalKirim.isBefore(batas)) {
      return 'Tanggal kirim tidak boleh sebelum hari ini';
    }
    return null;
  }

  Future<void> _pilihTanggal() async {
    final hasil = await showDatePicker(
      context: context,
      initialDate: _tanggalKirim,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (hasil != null) setState(() => _tanggalKirim = hasil);
  }

  Future<void> _simpan() async {
    final pesanTanggal = _validasiTanggal();
    if (!_formKey.currentState!.validate() || pesanTanggal != null) {
      if (pesanTanggal != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(pesanTanggal)));
      }
      return;
    }

    setState(() => _sedangMenyimpan = true);
    try {
      final berat = double.parse(_beratC.text.trim().replaceAll(',', '.'));

      final pengiriman = Pengiriman(
        resi: _resiC.text.trim().toUpperCase(),
        asal: gudangBandung,
        kotaTujuan: _kotaTujuan,
        barang: Barang(
          kode: 'B-${DateTime.now().millisecondsSinceEpoch % 10000}',
          nama: _namaBarangC.text.trim(),
          hargaSatuan: double.parse(_hargaC.text.trim()),
          beratKg: berat,
        ),
        jumlah: int.parse(_jumlahC.text.trim()),
        tanggalKirim: _tanggalKirim,
        pelanggan: Pelanggan(
          kode: 'PLG-${DateTime.now().millisecondsSinceEpoch % 10000}',
          nama: _namaPenerimaC.text.trim(),
          telepon: _teleponC.text.trim(),
          alamat: _alamatC.text.trim(),
        ),
        status: 'Menunggu Pickup',
        kodeModa: _hasilSimulasi?.kodeLayanan,
        estimasiHari: _hasilSimulasi?.estimasiHari,
        ongkosKirim: _hasilSimulasi?.totalTarif,
      );

      await _repo.simpan(pengiriman);
      if (!mounted) return;
      Navigator.pop(context, pengiriman);
    } catch (e) {
      if (!mounted) return;
      setState(() => _sedangMenyimpan = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal menyimpan pengiriman: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    const kota = ['Surabaya', 'Makassar', 'Medan', 'Denpasar', 'Jayapura'];
    final tema = Theme.of(context);
    final skema = tema.colorScheme;

    return Scaffold(
      backgroundColor: tema.scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Pengiriman Baru')),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _resiC,
              decoration: InputDecoration(
                labelText: 'Nomor Resi',
                hintText: 'SLG-2026-0010',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: skema.surfaceContainerLow,
              ),
              textCapitalization: TextCapitalization.characters,
              validator: _validasiResi,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _namaBarangC,
              decoration: InputDecoration(
                labelText: 'Nama Barang',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: skema.surfaceContainerLow,
              ),
              validator: (v) => _wajib(v, 'Nama barang'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _beratC,
              decoration: InputDecoration(
                labelText: 'Berat Barang (kg)',
                hintText: 'Contoh: 1.5 atau 2',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: skema.surfaceContainerLow,
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              validator: _validasiBerat,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _hargaC,
              decoration: InputDecoration(
                labelText: 'Harga Satuan (Rp)',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: skema.surfaceContainerLow,
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (v) => _validasiAngka(v, 'Harga satuan', min: 1000),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _jumlahC,
              decoration: InputDecoration(
                labelText: 'Jumlah',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: skema.surfaceContainerLow,
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (v) => _validasiAngka(v, 'Jumlah'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _kotaTujuan,
              decoration: InputDecoration(
                labelText: 'Kota Tujuan',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: skema.surfaceContainerLow,
              ),
              items: kota
                  .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                  .toList(),
              onChanged: (v) => setState(() => _kotaTujuan = v!),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _namaPenerimaC,
              decoration: InputDecoration(
                labelText: 'Nama Penerima',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: skema.surfaceContainerLow,
              ),
              validator: (v) => _wajib(v, 'Nama penerima'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _teleponC,
              decoration: InputDecoration(
                labelText: 'Nomor Telepon',
                hintText: 'Contoh: 081234567890',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: skema.surfaceContainerLow,
              ),
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: _validasiTelepon,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _alamatC,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Alamat Lengkap',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: skema.surfaceContainerLow,
              ),
              validator: (v) => _wajib(v, 'Alamat lengkap'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: skema.onSurface,
                backgroundColor: skema.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                side: BorderSide(color: skema.outline),
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 16,
                ),
                alignment: Alignment.centerLeft,
              ),
              onPressed: _pilihTanggal,
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(
                'Tanggal Kirim: ${_tanggalKirim.day}/${_tanggalKirim.month}/${_tanggalKirim.year}',
                style: const TextStyle(fontSize: 14),
              ),
            ),
            const SizedBox(height: 12),
            if (_hasilSimulasi != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: skema.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: skema.outline),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.local_shipping_outlined,
                      size: 20,
                      color: skema.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_hasilSimulasi!.kodeLayanan} · '
                            '${_hasilSimulasi!.estimasiHari} hari',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: skema.onSurface,
                            ),
                          ),
                          Text(
                            formatRupiah(_hasilSimulasi!.totalTarif),
                            style: TextStyle(
                              fontSize: 12,
                              color: skema.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _bukaSimulasi,
                      child: const Text('Ubah Moda'),
                    ),
                  ],
                ),
              )
            else
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: skema.onSurface,
                  backgroundColor: skema.surfaceContainerLow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                  side: BorderSide(color: skema.outline),
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  alignment: Alignment.centerLeft,
                ),
                onPressed: _bukaSimulasi,
                icon: const Icon(Icons.calculate_outlined, size: 18),
                label: const Text('Hitung Tarif & Pilih Moda'),
              ),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: skema.primary,
                foregroundColor: skema.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _sedangMenyimpan ? null : _simpan,
              child: Text(
                _sedangMenyimpan ? 'Menyimpan...' : 'Simpan Pengiriman',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
