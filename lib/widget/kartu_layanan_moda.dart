import 'package:flutter/material.dart';
import '../layanan/layanan_pengiriman.dart';
import '../layanan/moda.dart';

class KartuLayananModa extends StatelessWidget {
  final LayananPengiriman layanan;
  final double nilaiBarang;
  final bool pakaiAsuransi;
  final bool isTermurah;
  final bool isTercepat;
  final VoidCallback onPilih;
  final VoidCallback? onLacak;

  const KartuLayananModa({
    super.key,
    required this.layanan,
    required this.nilaiBarang,
    required this.pakaiAsuransi,
    required this.isTermurah,
    required this.isTercepat,
    required this.onPilih,
    this.onLacak,
  });

  IconData _ikonModa(LayananPengiriman l) {
    if (l is PengirimanTruk) return Icons.local_shipping_outlined;
    if (l is PengirimanKeretaApi) return Icons.train_outlined;
    if (l is PengirimanKapal) return Icons.directions_boat_outlined;
    if (l is PengirimanUdara) return Icons.flight_outlined;
    return Icons.inventory_2_outlined;
  }

  String _namaModa(LayananPengiriman l) {
    if (l is PengirimanTruk) return 'Truk';
    if (l is PengirimanKeretaApi) return 'Kereta Api';
    if (l is PengirimanKapal) return 'Kapal';
    if (l is PengirimanUdara) return 'Udara';
    return 'Layanan';
  }

  String _keteranganModa(LayananPengiriman l) {
    if (l is PengirimanTruk) {
      return l.ekspres ? 'Mode Ekspres' : 'Mode Reguler';
    }
    if (l is PengirimanKeretaApi) {
      return '${l.stasiunAsal} -> ${l.stasiunTujuan}';
    }
    if (l is PengirimanKapal) {
      final jenis = l.petiKemas ? 'Peti Kemas' : 'Non-Peti Kemas';
      return 'Volume ${l.volumeM3.toStringAsFixed(2)} m3 · $jenis';
    }
    if (l is PengirimanUdara) {
      return l.bandara;
    }
    return l.kodeLayanan;
  }

  Widget _badge(String teks, Color latar, Color teksWarna, Color border) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: border),
      ),
      child: Text(
        teks,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: teksWarna,
        ),
      ),
    );
  }

  Widget _barisHarga(
    String label,
    String nilai, {
    required Color warnaLabel,
    required Color warnaNilai,
    bool tebal = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: tebal ? 13 : 12,
              fontWeight: tebal ? FontWeight.w700 : FontWeight.w400,
              color: warnaLabel,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          nilai,
          style: TextStyle(
            fontSize: tebal ? 15 : 13,
            fontWeight: tebal ? FontWeight.w700 : FontWeight.w600,
            color: warnaNilai,
          ),
        ),
      ],
    );
  }

  Widget _rincianUdara(PengirimanUdara udara, ColorScheme skema) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: skema.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        'Berat aktual: ${udara.beratKg.toStringAsFixed(1)} kg · '
        'Volumetrik: ${udara.beratVolumetrik.toStringAsFixed(1)} kg · '
        'Tertagih: ${udara.beratTertagih.toStringAsFixed(1)} kg',
        style: TextStyle(fontSize: 12, color: skema.onSurfaceVariant),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final skema = tema.colorScheme;
    final gelap = tema.brightness == Brightness.dark;
    final objek = layanan;
    final tarifDasar = objek.hitungTarif();
    final punyaAsuransi = objek is Terasuransi;
    final premi = objek is Terasuransi
        ? (objek as Terasuransi).hitungPremi(nilaiBarang)
        : 0.0;
    final total = tarifDasar + (pakaiAsuransi && punyaAsuransi ? premi : 0.0);
    final Terlacak? terlacak = objek is Terlacak ? objek as Terlacak : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: skema.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _ikonModa(objek),
                    color: skema.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _namaModa(objek),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: skema.onSurface,
                            ),
                          ),
                          Text(
                            objek.kodeLayanan,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: skema.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _keteranganModa(objek),
                        style: TextStyle(
                          fontSize: 12,
                          color: skema.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: skema.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '${objek.estimasiHari()} hari',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: skema.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            if (isTermurah || isTercepat) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (isTermurah)
                    _badge(
                      'Termurah',
                      gelap
                          ? const Color(0xFF052E16)
                          : const Color(0xFFF0FDF4),
                      gelap
                          ? const Color(0xFFBBF7D0)
                          : const Color(0xFF166534),
                      gelap
                          ? const Color(0xFF15803D)
                          : const Color(0xFF86EFAC),
                    ),
                  if (isTercepat)
                    _badge(
                      'Tercepat',
                      gelap
                          ? const Color(0xFF172554)
                          : const Color(0xFFEFF6FF),
                      gelap
                          ? const Color(0xFFBFDBFE)
                          : const Color(0xFF1E40AF),
                      gelap
                          ? const Color(0xFF1D4ED8)
                          : const Color(0xFFBFDBFE),
                    ),
                ],
              ),
            ],
            if (objek is PengirimanUdara) ...[
              const SizedBox(height: 8),
              _rincianUdara(objek, skema),
            ],
            const SizedBox(height: 10),
            Divider(height: 1, color: skema.outlineVariant),
            const SizedBox(height: 10),
            _barisHarga(
              'Tarif Dasar',
              formatRupiah(tarifDasar),
              warnaLabel: skema.onSurfaceVariant,
              warnaNilai: skema.onSurface,
            ),
            const SizedBox(height: 4),
            if (punyaAsuransi && pakaiAsuransi)
              _barisHarga(
                'Premi Asuransi (0,5%)',
                formatRupiah(premi),
                warnaLabel: skema.onSurfaceVariant,
                warnaNilai: skema.onSurface,
              )
            else if (punyaAsuransi)
              Text(
                'Asuransi 0,5% tersedia (nonaktif)',
                style: TextStyle(
                  fontSize: 12,
                  color: skema.onSurfaceVariant,
                ),
              )
            else
              Text(
                'Tanpa proteksi asuransi bawaan',
                style: TextStyle(
                  fontSize: 12,
                  color: skema.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 8),
            _barisHarga(
              'Total Biaya',
              formatRupiah(total),
              warnaLabel: skema.onSurface,
              warnaNilai: skema.primary,
              tebal: true,
            ),
            if (terlacak != null && terlacak.riwayat.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.pin_drop_outlined, size: 15, color: skema.primary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '${terlacak.riwayat.length} checkpoint · ${terlacak.posisiTerakhir()}',
                      style: TextStyle(
                        fontSize: 12,
                        color: skema.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                if (terlacak != null && onLacak != null)
                  OutlinedButton.icon(
                    onPressed: onLacak,
                    icon: const Icon(Icons.route_outlined, size: 18),
                    label: const Text('Lacak Rute'),
                  ),
                FilledButton(
                  onPressed: onPilih,
                  child: const Text('Pilih Layanan Ini'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
