import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../layanan/layanan_pengiriman.dart';
import '../layanan/moda.dart';
import '../model/pengiriman.dart';
import '../widget/kartu_layanan_moda.dart';
import '../widget/panel_checkpoint_rute.dart';
import 'form_pengiriman_page.dart';

class SimulasiLayananPage extends StatefulWidget {
  final bool modePilih;
  final String? kotaTujuanAwal;
  final double? beratAwalKg;
  final double? nilaiBarangAwal;

  const SimulasiLayananPage({
    super.key,
    this.modePilih = false,
    this.kotaTujuanAwal,
    this.beratAwalKg,
    this.nilaiBarangAwal,
  });

  @override
  State<SimulasiLayananPage> createState() => _SimulasiLayananPageState();
}

class _SimulasiLayananPageState extends State<SimulasiLayananPage> {
  final _formKey = GlobalKey<FormState>();
  late String _kotaTujuan;
  late final TextEditingController _jarakC;
  late final TextEditingController _beratC;
  late final TextEditingController _volumeC;
  late final TextEditingController _panjangC;
  late final TextEditingController _lebarC;
  late final TextEditingController _tinggiC;
  late final TextEditingController _nilaiBarangC;

  bool _pakaiDimensi = false;
  bool _sudahHitung = false;
  bool _trukEkspres = false;
  bool _kapalPetiKemas = true;
  bool _pakaiAsuransi = true;
  String _filterModa = 'Semua';

  double _jarakAktif = 780;
  double _beratAktif = 10;
  double _volumeAktif = 0.5;
  double _nilaiBarangAktif = 5000000;
  List<LayananPengiriman> _daftarModa = [];

  @override
  void initState() {
    super.initState();
    final ruteAwal = cariRuteDefault(widget.kotaTujuanAwal ?? 'Surabaya');
    _kotaTujuan = ruteAwal.kota;
    _jarakC = TextEditingController(text: ruteAwal.jarakKm.toStringAsFixed(0));
    _beratC = TextEditingController(
      text: widget.beratAwalKg != null
          ? widget.beratAwalKg!.toStringAsFixed(1)
          : '',
    );
    _volumeC = TextEditingController(text: '0.5');
    _panjangC = TextEditingController();
    _lebarC = TextEditingController();
    _tinggiC = TextEditingController();
    _nilaiBarangC = TextEditingController(
      text: widget.nilaiBarangAwal != null
          ? widget.nilaiBarangAwal!.toStringAsFixed(0)
          : '',
    );
  }

  @override
  void dispose() {
    _jarakC.dispose();
    _beratC.dispose();
    _volumeC.dispose();
    _panjangC.dispose();
    _lebarC.dispose();
    _tinggiC.dispose();
    _nilaiBarangC.dispose();
    super.dispose();
  }

  double? _parseAngka(String? teks) {
    if (teks == null) return null;
    final bersih = teks.trim().replaceAll(',', '.');
    if (bersih.isEmpty) return null;
    return double.tryParse(bersih);
  }

  String? _validasiPositif(String? v, String label, {double? maks}) {
    if (v == null || v.trim().isEmpty) return '$label wajib diisi';
    final angka = _parseAngka(v);
    if (angka == null) return '$label harus berupa angka';
    if (angka <= 0) return '$label harus lebih dari 0';
    if (maks != null && angka > maks) {
      return '$label maksimal ${maks.toStringAsFixed(0)}';
    }
    return null;
  }

  double get _pratinjauVolumeCm {
    final p = _parseAngka(_panjangC.text);
    final l = _parseAngka(_lebarC.text);
    final t = _parseAngka(_tinggiC.text);
    if (p == null || l == null || t == null || p <= 0 || l <= 0 || t <= 0) {
      return 0;
    }
    return hitungVolumeM3(panjangCm: p, lebarCm: l, tinggiCm: t);
  }

  double _totalBiaya(LayananPengiriman layanan) {
    final premi = _pakaiAsuransi && layanan is Terasuransi
        ? (layanan as Terasuransi).hitungPremi(_nilaiBarangAktif)
        : 0.0;
    return layanan.hitungTarif() + premi;
  }

  void _ubahKota(String? kota) {
    if (kota == null) return;
    final rute = cariRuteDefault(kota);
    setState(() {
      _kotaTujuan = rute.kota;
      _jarakC.text = rute.jarakKm.toStringAsFixed(0);
    });
  }

  void _hitungTarif() {
    if (!_formKey.currentState!.validate()) return;
    final jarak = _parseAngka(_jarakC.text)!;
    final berat = _parseAngka(_beratC.text)!;
    final volume = _pakaiDimensi
        ? hitungVolumeM3(
            panjangCm: _parseAngka(_panjangC.text)!,
            lebarCm: _parseAngka(_lebarC.text)!,
            tinggiCm: _parseAngka(_tinggiC.text)!,
          )
        : _parseAngka(_volumeC.text)!;
    final nilaiBarang = _parseAngka(_nilaiBarangC.text)!;
    final rute = cariRuteDefault(_kotaTujuan);

    setState(() {
      _jarakAktif = jarak;
      _beratAktif = berat;
      _volumeAktif = volume;
      _nilaiBarangAktif = nilaiBarang;
      _daftarModa = bangunDaftarModa(
        jarakKm: jarak,
        beratKg: berat,
        volumeM3: volume,
        rute: rute,
        trukEkspres: _trukEkspres,
        kapalPetiKemas: _kapalPetiKemas,
      );
      _sudahHitung = true;
    });
  }

  void _toggleTrukEkspres(bool aktif) {
    setState(() {
      _trukEkspres = aktif;
      if (!_sudahHitung) return;
      final idx = _daftarModa.indexWhere((l) => l is PengirimanTruk);
      if (idx >= 0) {
        _daftarModa[idx] = PengirimanTruk(
          kodeLayanan: aktif ? 'TRK-EXP' : 'TRK-REG',
          jarakKm: _jarakAktif,
          beratKg: _beratAktif,
          ekspres: aktif,
        );
      }
    });
  }

  void _toggleKapalPetiKemas(bool aktif) {
    setState(() {
      _kapalPetiKemas = aktif;
      if (!_sudahHitung) return;
      final idx = _daftarModa.indexWhere((l) => l is PengirimanKapal);
      if (idx >= 0) {
        _daftarModa[idx] = PengirimanKapal(
          kodeLayanan: aktif ? 'KPL-PETI' : 'KPL-NON',
          jarakKm: _jarakAktif,
          beratKg: _beratAktif,
          volumeM3: _volumeAktif,
          petiKemas: aktif,
        );
      }
    });
  }

  List<LayananPengiriman> get _hasilSaringDanUrut {
    final tersaring = _daftarModa.where((l) {
      if (_filterModa == 'Berasuransi') return l is Terasuransi;
      if (_filterModa == '≤ 1 Hari') return l.estimasiHari() <= 1;
      return true;
    }).toList();
    tersaring.sort((a, b) => _totalBiaya(a).compareTo(_totalBiaya(b)));
    return tersaring;
  }

  Future<void> _pilihLayanan(LayananPengiriman layanan) async {
    final premi = _pakaiAsuransi && layanan is Terasuransi
        ? (layanan as Terasuransi).hitungPremi(_nilaiBarangAktif)
        : 0.0;
    final hasil = HasilSimulasiLayanan(
      kodeLayanan: layanan.kodeLayanan,
      tarif: layanan.hitungTarif(),
      premi: premi,
      estimasiHari: layanan.estimasiHari(),
      kotaTujuan: _kotaTujuan,
      beratKg: _beratAktif,
    );

    if (widget.modePilih) {
      Navigator.pop(context, hasil);
      return;
    }

    final pengiriman = await Navigator.push<Pengiriman>(
      context,
      MaterialPageRoute(
        builder: (_) => FormPengirimanPage(hasilSimulasi: hasil),
      ),
    );
    if (!mounted || pengiriman == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Pengiriman ${pengiriman.resi} berhasil ditambahkan'),
      ),
    );
  }

  void _bukaLacakRute(LayananPengiriman layanan) {
    if (layanan is! Terlacak) return;
    tampilkanPanelCheckpointRute(
      context,
      kodeLayanan: layanan.kodeLayanan,
      terlacak: layanan as Terlacak,
      onBerubah: () {
        if (mounted) setState(() {});
      },
    );
  }

  Widget _bagianInput(BuildContext context) {
    final skema = Theme.of(context).colorScheme;
    final inputAngka = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Parameter Pengiriman',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: skema.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _kotaTujuan,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Kota Tujuan'),
                items: daftarRuteDefault
                    .map(
                      (r) => DropdownMenuItem(
                        value: r.kota,
                        child: Text(
                          '${r.kota} (${r.jarakKm.toStringAsFixed(0)} km)',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _ubahKota,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _jarakC,
                decoration: const InputDecoration(
                  labelText: 'Jarak (km)',
                  hintText: 'Contoh: 780',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: inputAngka,
                validator: (v) => _validasiPositif(v, 'Jarak', maks: 20000),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _beratC,
                decoration: const InputDecoration(
                  labelText: 'Berat Aktual (kg)',
                  hintText: 'Contoh: 120',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: inputAngka,
                validator: (v) => _validasiPositif(v, 'Berat', maks: 50000),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Volume (m³)'),
                    selected: !_pakaiDimensi,
                    onSelected: (_) => setState(() => _pakaiDimensi = false),
                  ),
                  ChoiceChip(
                    label: const Text('Dimensi P×L×T (cm)'),
                    selected: _pakaiDimensi,
                    onSelected: (_) => setState(() => _pakaiDimensi = true),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (!_pakaiDimensi)
                TextFormField(
                  controller: _volumeC,
                  decoration: const InputDecoration(
                    labelText: 'Volume (m³)',
                    hintText: 'Contoh: 0.5',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: inputAngka,
                  validator: (v) => _validasiPositif(v, 'Volume', maks: 1000),
                )
              else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _panjangC,
                        decoration: const InputDecoration(labelText: 'P (cm)'),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: inputAngka,
                        onChanged: (_) => setState(() {}),
                        validator: (v) => _validasiPositif(v, 'P'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _lebarC,
                        decoration: const InputDecoration(labelText: 'L (cm)'),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: inputAngka,
                        onChanged: (_) => setState(() {}),
                        validator: (v) => _validasiPositif(v, 'L'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _tinggiC,
                        decoration: const InputDecoration(labelText: 'T (cm)'),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: inputAngka,
                        onChanged: (_) => setState(() {}),
                        validator: (v) => _validasiPositif(v, 'T'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Hasil konversi volume: ${_pratinjauVolumeCm.toStringAsFixed(4)} m³',
                  style: TextStyle(
                    fontSize: 12,
                    color: skema.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _nilaiBarangC,
                decoration: const InputDecoration(
                  labelText: 'Nilai Barang (Rp)',
                  hintText: 'Contoh: 5000000',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: inputAngka,
                validator: (v) => _validasiPositif(v, 'Nilai barang'),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: _hitungTarif,
                  icon: const Icon(Icons.calculate_outlined, size: 18),
                  label: const Text('Hitung Tarif'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bagianHasil(BuildContext context) {
    final skema = Theme.of(context).colorScheme;
    if (!_sudahHitung) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(
                Icons.calculate_outlined,
                size: 44,
                color: skema.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                'Masukkan parameter pengiriman lalu tekan Hitung Tarif untuk membandingkan 4 moda.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: skema.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }

    const opsiFilter = ['Semua', 'Berasuransi', '≤ 1 Hari'];
    final daftarTampil = _hasilSaringDanUrut;
    final biayaTermurah =
        daftarTampil.isNotEmpty ? _totalBiaya(daftarTampil.first) : 0.0;
    final tercepat = daftarTampil.isNotEmpty
        ? daftarTampil.reduce(
            (a, b) => a.estimasiHari() <= b.estimasiHari() ? a : b,
          )
        : null;
    final hariTercepat = tercepat?.estimasiHari();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Column(
            children: [
              SwitchListTile(
                dense: true,
                title: const Text('Mode Ekspres (Truk)'),
                value: _trukEkspres,
                onChanged: _toggleTrukEkspres,
              ),
              Divider(height: 1, color: skema.outlineVariant),
              SwitchListTile(
                dense: true,
                title: const Text('Peti Kemas (Kapal)'),
                value: _kapalPetiKemas,
                onChanged: _toggleKapalPetiKemas,
              ),
              Divider(height: 1, color: skema.outlineVariant),
              SwitchListTile(
                dense: true,
                title: const Text('Hitung dengan Asuransi (0,5%)'),
                value: _pakaiAsuransi,
                onChanged: (v) => setState(() => _pakaiAsuransi = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: opsiFilter
              .map(
                (opsi) => ChoiceChip(
                  label: Text(opsi),
                  selected: _filterModa == opsi,
                  onSelected: (_) => setState(() => _filterModa = opsi),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 12),
        if (daftarTampil.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    Icons.filter_alt_off_outlined,
                    size: 40,
                    color: skema.onSurfaceVariant,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Tidak ada moda yang cocok dengan filter ini',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: skema.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => setState(() => _filterModa = 'Semua'),
                    child: const Text('Reset Filter'),
                  ),
                ],
              ),
            ),
          )
        else
          ...daftarTampil.map(
            (layanan) => KartuLayananModa(
              layanan: layanan,
              nilaiBarang: _nilaiBarangAktif,
              pakaiAsuransi: _pakaiAsuransi,
              isTermurah: _totalBiaya(layanan) == biayaTermurah,
              isTercepat: layanan.estimasiHari() == hariTercepat,
              onPilih: () => _pilihLayanan(layanan),
              onLacak: layanan is Terlacak
                  ? () => _bukaLacakRute(layanan)
                  : null,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Simulasi Layanan Multi-Moda')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _bagianInput(context),
                const SizedBox(height: 16),
                _bagianHasil(context),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
