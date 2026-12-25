import 'package:flutter/material.dart';
import '../layanan/layanan_pengiriman.dart';

const List<String> _presetCheckpoint = [
  'Gudang Utama Bandung',
  'Rest Area KM 207',
  'Hub Transit Semarang',
];

class PanelCheckpointRute extends StatefulWidget {
  final String kodeLayanan;
  final Terlacak terlacak;
  final VoidCallback? onBerubah;

  const PanelCheckpointRute({
    super.key,
    required this.kodeLayanan,
    required this.terlacak,
    this.onBerubah,
  });

  @override
  State<PanelCheckpointRute> createState() => _PanelCheckpointRuteState();
}

class _PanelCheckpointRuteState extends State<PanelCheckpointRute> {
  final _formKey = GlobalKey<FormState>();
  final _lokasiC = TextEditingController();

  @override
  void dispose() {
    _lokasiC.dispose();
    super.dispose();
  }

  void _catat(String lokasi) {
    widget.terlacak.catatPosisi(lokasi.trim());
    setState(() {});
    widget.onBerubah?.call();
  }

  void _kirimForm() {
    if (!_formKey.currentState!.validate()) return;
    final lokasi = _lokasiC.text.trim();
    _lokasiC.clear();
    _catat(lokasi);
  }

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;
    final riwayat = widget.terlacak.riwayat;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.route_outlined, color: skema.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Riwayat Checkpoint Rute',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: skema.onSurface,
                      ),
                    ),
                    Text(
                      widget.kodeLayanan,
                      style: TextStyle(
                        fontSize: 12,
                        color: skema.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Tutup',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: skema.primaryContainer,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: skema.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Posisi Terakhir',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: skema.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.terlacak.posisiTerakhir(),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: skema.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Tambah Cepat',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: skema.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _presetCheckpoint
                .map(
                  (lokasi) => ActionChip(
                    avatar: const Icon(Icons.add_location_alt_outlined, size: 16),
                    label: Text(lokasi),
                    onPressed: () => _catat(lokasi),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          Form(
            key: _formKey,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _lokasiC,
                    decoration: const InputDecoration(
                      labelText: 'Lokasi checkpoint baru',
                      hintText: 'Contoh: Hub Transit Cirebon',
                      isDense: true,
                    ),
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _kirimForm(),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Lokasi wajib diisi';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: _kirimForm,
                    child: const Text('Catat'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Daftar Kronologis (${riwayat.length})',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: skema.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          if (riwayat.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: skema.outlineVariant),
              ),
              child: Text(
                'Belum ada checkpoint rute dicatat',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: skema.onSurfaceVariant,
                ),
              ),
            )
          else
            Column(
              children: List.generate(riwayat.length, (index) {
                final terakhir = index == riwayat.length - 1;
                return Container(
                  margin: EdgeInsets.only(bottom: terakhir ? 0 : 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: skema.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: terakhir ? skema.primary : skema.outlineVariant,
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: terakhir
                            ? skema.primary
                            : skema.surfaceContainerHighest,
                        foregroundColor: terakhir
                            ? skema.onPrimary
                            : skema.onSurfaceVariant,
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          riwayat[index],
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                terakhir ? FontWeight.w600 : FontWeight.w400,
                            color: skema.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
        ],
      ),
    );
  }
}

Future<void> tampilkanPanelCheckpointRute(
  BuildContext context, {
  required String kodeLayanan,
  required Terlacak terlacak,
  VoidCallback? onBerubah,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => PanelCheckpointRute(
      kodeLayanan: kodeLayanan,
      terlacak: terlacak,
      onBerubah: onBerubah,
    ),
  );
}
