import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../model/stok.dart';

class FormStokPage extends StatefulWidget {
  final String kodeGudang;

  const FormStokPage({super.key, this.kodeGudang = 'GD-BDG'});

  @override
  State<FormStokPage> createState() => _FormStokPageState();
}

class _FormStokPageState extends State<FormStokPage> {
  final _formKey = GlobalKey<FormState>();
  final _kodeBarangC = TextEditingController();
  final _namaBarangC = TextEditingController();
  final _jumlahC = TextEditingController();
  final _stokMinC = TextEditingController(text: '10');
  late String _kodeGudang;

  @override
  void initState() {
    super.initState();
    _kodeGudang = widget.kodeGudang;
  }

  @override
  void dispose() {
    _kodeBarangC.dispose();
    _namaBarangC.dispose();
    _jumlahC.dispose();
    _stokMinC.dispose();
    super.dispose();
  }

  String? _wajib(String? v, String label) {
    if (v == null || v.trim().isEmpty) return '$label wajib diisi';
    return null;
  }

  String? _validasiAngkaNonNegatif(String? v, String label) {
    final dasar = _wajib(v, label);
    if (dasar != null) return dasar;
    final angka = int.tryParse(v!.trim());
    if (angka == null) return '$label harus berupa angka bulat';
    if (angka < 0) return '$label tidak boleh bernilai negatif';
    return null;
  }

  void _simpan() {
    if (!_formKey.currentState!.validate()) return;

    final stok = Stok(
      kodeBarang: _kodeBarangC.text.trim().toUpperCase(),
      namaBarang: _namaBarangC.text.trim(),
      kodeGudang: _kodeGudang,
      jumlah: int.parse(_jumlahC.text.trim()),
      stokMinimum: int.parse(_stokMinC.text.trim()),
      diperbaruiPada: DateTime.now(),
      tersinkron: false,
    );

    Navigator.pop(context, stok);
  }

  @override
  Widget build(BuildContext context) {
    const daftarGudang = ['GD-BDG', 'GD-JKT', 'GD-SBY', 'GD-MKS'];

    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Stok Barang')),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _kodeBarangC,
              decoration: const InputDecoration(
                labelText: 'Kode Barang',
                hintText: 'Contoh: B-1001',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.characters,
              validator: (v) => _wajib(v, 'Kode barang'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _namaBarangC,
              decoration: const InputDecoration(
                labelText: 'Nama Barang',
                hintText: 'Contoh: Kardus Sedang',
                border: OutlineInputBorder(),
              ),
              validator: (v) => _wajib(v, 'Nama barang'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: daftarGudang.contains(_kodeGudang)
                  ? _kodeGudang
                  : daftarGudang.first,
              decoration: const InputDecoration(
                labelText: 'Kode Gudang',
                border: OutlineInputBorder(),
              ),
              items: daftarGudang
                  .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _kodeGudang = v);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _jumlahC,
              decoration: const InputDecoration(
                labelText: 'Jumlah',
                hintText: 'Contoh: 25',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (v) => _validasiAngkaNonNegatif(v, 'Jumlah'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _stokMinC,
              decoration: const InputDecoration(
                labelText: 'Ambang Stok Minimum',
                hintText: 'Default: 10',
                helperText: 'Status menjadi Menipis bila jumlah <= ambang ini',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (v) =>
                  _validasiAngkaNonNegatif(v, 'Ambang stok minimum'),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _simpan,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              child: const Text(
                'Simpan Stok',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
