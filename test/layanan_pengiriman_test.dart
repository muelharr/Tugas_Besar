import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:silog_app/data/pengiriman_repository.dart';
import 'package:silog_app/layanan/layanan_pengiriman.dart';
import 'package:silog_app/layanan/moda.dart';
import 'package:silog_app/tampilan/form_pengiriman_page.dart';
import 'package:silog_app/tampilan/simulasi_layanan_page.dart';
import 'package:silog_app/widget/panel_checkpoint_rute.dart';

Future<void> _isiParameterSimulasi(
  WidgetTester tester, {
  String jarak = '780',
  String berat = '120',
  String volume = '0.5',
  String nilaiBarang = '10000000',
}) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Jarak (km)'),
    jarak,
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Berat Aktual (kg)'),
    berat,
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Volume (m³)'),
    volume,
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Nilai Barang (Rp)'),
    nilaiBarang,
  );
  await tester.ensureVisible(find.widgetWithText(FilledButton, 'Hitung Tarif'));
  await tester.tap(find.widgetWithText(FilledButton, 'Hitung Tarif'));
  await tester.pumpAndSettle();
}

void main() {
  group('Unit Test Layanan Multi-Moda', () {
    test('PengirimanTruk menghitung tarif dan estimasi reguler vs ekspres', () {
      final reguler = PengirimanTruk(
        kodeLayanan: 'TRK-REG',
        jarakKm: 780,
        beratKg: 100,
      );
      final ekspres = PengirimanTruk(
        kodeLayanan: 'TRK-EXP',
        jarakKm: 780,
        beratKg: 100,
        ekspres: true,
      );

      final tarifDasar = (780 * 4500) + (100 * 1200);
      expect(reguler.hitungTarif(), equals(tarifDasar));
      expect(ekspres.hitungTarif(), equals(tarifDasar * 1.5));
      expect(reguler.estimasiHari(), equals(2));
      expect(ekspres.estimasiHari(), equals(1));
      expect(reguler is Terasuransi, isFalse);
    });

    test('PengirimanKeretaApi menghitung tarif, estimasi, dan ringkasan stasiun', () {
      final kereta = PengirimanKeretaApi(
        kodeLayanan: 'KA-CARGO',
        jarakKm: 780,
        beratKg: 100,
        stasiunAsal: 'Kiaracondong',
        stasiunTujuan: 'Pasar Turi',
      );

      expect(kereta.hitungTarif(), closeTo((780 * 100 * 95 / 100) + 250000, 0.01));
      expect(kereta.estimasiHari(), equals(3));
      expect(kereta.ringkasan(), contains('Kiaracondong-Pasar Turi'));
      expect(kereta is Terasuransi, isFalse);
    });

    test('PengirimanKapal peti kemas vs non-peti kemas dan premi Terasuransi', () {
      final peti = PengirimanKapal(
        kodeLayanan: 'KPL-PETI',
        jarakKm: 1450,
        beratKg: 500,
        volumeM3: 2.0,
        petiKemas: true,
      );
      final nonPeti = PengirimanKapal(
        kodeLayanan: 'KPL-NON',
        jarakKm: 1450,
        beratKg: 500,
        volumeM3: 2.0,
        petiKemas: false,
      );

      final tarifPeti = (2.0 * 850000) + 1750000;
      expect(peti.hitungTarif(), equals(tarifPeti));
      expect(nonPeti.hitungTarif(), closeTo(tarifPeti * 1.2, 0.01));
      expect(peti.estimasiHari(), equals(8));
      expect(peti, isA<Terasuransi>());
      expect(peti.hitungPremi(20000000), equals(100000));
    });

    test('PengirimanUdara memakai nilai terbesar antara berat aktual dan volumetrik', () {
      final volumetrikMenang = PengirimanUdara(
        kodeLayanan: 'UDR-KRG',
        jarakKm: 780,
        beratKg: 50,
        bandara: 'Bandara Juanda (SUB)',
        volumeM3: 1.0,
      );
      final aktualMenang = PengirimanUdara(
        kodeLayanan: 'UDR-KRG',
        jarakKm: 780,
        beratKg: 300,
        bandara: 'Bandara Juanda (SUB)',
        volumeM3: 1.0,
      );

      expect(volumetrikMenang.beratVolumetrik, equals(167));
      expect(volumetrikMenang.beratTertagih, equals(167));
      expect(
        volumetrikMenang.hitungTarif(),
        equals((780 * 6500) + (167 * 4000) + 650000),
      );
      expect(aktualMenang.beratTertagih, equals(300));
      expect(
        aktualMenang.hitungTarif(),
        equals((780 * 6500) + (300 * 4000) + 650000),
      );
      expect(volumetrikMenang.estimasiHari(), equals(1));
      expect(volumetrikMenang, isA<Terasuransi>());
    });

    test('daftar polimorfik sort/reduce, pengecekan Terasuransi, dan helper', () {
      final rute = cariRuteDefault('Surabaya');
      final daftar = bangunDaftarModa(
        jarakKm: rute.jarakKm,
        beratKg: 100,
        volumeM3: hitungVolumeM3(panjangCm: 100, lebarCm: 100, tinggiCm: 50),
        rute: rute,
      );

      expect(daftar.length, equals(4));
      expect(daftar.whereType<Terasuransi>().length, equals(2));
      expect(
        hitungVolumeM3(panjangCm: 100, lebarCm: 100, tinggiCm: 50),
        equals(0.5),
      );

      daftar.sort((a, b) => a.hitungTarif().compareTo(b.hitungTarif()));
      final tercepat = daftar.reduce(
        (a, b) => a.estimasiHari() <= b.estimasiHari() ? a : b,
      );
      expect(daftar.first.hitungTarif(), lessThanOrEqualTo(daftar.last.hitungTarif()));
      expect(tercepat.kodeLayanan, equals('UDR-KRG'));

      const hasil = HasilSimulasiLayanan(
        kodeLayanan: 'UDR-KRG',
        tarif: 6000000,
        premi: 50000,
        estimasiHari: 1,
      );
      expect(hasil.totalTarif, equals(6050000));
      expect(formatRupiah(hasil.totalTarif), equals('Rp6.050.000'));
    });

    test('mixin Terlacak mencatat riwayat berurutan dan posisi terakhir', () {
      final truk = PengirimanTruk(
        kodeLayanan: 'TRK-REG',
        jarakKm: 780,
        beratKg: 50,
      );

      expect(truk.posisiTerakhir(), equals('Belum ada data posisi'));
      truk.catatPosisi('Gudang Utama Bandung');
      truk.catatPosisi('Rest Area KM 207');
      truk.catatPosisi('Hub Transit Semarang');

      expect(truk.riwayat.length, equals(3));
      expect(truk.riwayat[0], matches(r'^\[\d{2}:\d{2}\] Gudang Utama Bandung$'));
      expect(truk.riwayat[2], contains('Hub Transit Semarang'));
      expect(truk.posisiTerakhir(), equals(truk.riwayat.last));
    });
  });

  group('Widget Test SimulasiLayananPage', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        '4 kondisi, toggle real-time, asuransi, dan PanelCheckpointRute di mode $mode (390x844)',
        (tester) async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              themeMode: mode,
              theme: ThemeData.light(useMaterial3: true),
              darkTheme: ThemeData.dark(useMaterial3: true),
              home: const SimulasiLayananPage(),
            ),
          );

          // Kondisi awal sebelum hitung
          expect(
            find.textContaining('Masukkan parameter pengiriman lalu tekan Hitung Tarif'),
            findsOneWidget,
          );

          // Input tidak valid/negatif ditolak validator
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Jarak (km)'),
            '0',
          );
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Berat Aktual (kg)'),
            '',
          );
          await tester.ensureVisible(
            find.widgetWithText(FilledButton, 'Hitung Tarif'),
          );
          await tester.tap(find.widgetWithText(FilledButton, 'Hitung Tarif'));
          await tester.pumpAndSettle();
          expect(find.text('Jarak harus lebih dari 0'), findsOneWidget);
          expect(find.text('Berat wajib diisi'), findsOneWidget);

          // Kondisi normal: hitung untuk Surabaya (780 km)
          await _isiParameterSimulasi(tester);
          expect(find.text('TRK-REG'), findsOneWidget);
          expect(find.text('KA-CARGO'), findsOneWidget);
          expect(find.text('KPL-PETI'), findsOneWidget);
          expect(find.text('UDR-KRG'), findsOneWidget);
          expect(find.text('Termurah'), findsOneWidget);
          expect(find.text('Tercepat'), findsOneWidget);
          expect(find.text('Premi Asuransi (0,5%)'), findsNWidgets(2));
          expect(find.text('Tanpa proteksi asuransi bawaan'), findsNWidgets(2));
          expect(find.textContaining('Volumetrik: 83.5 kg'), findsOneWidget);

          // Toggle Mode Ekspres, Peti Kemas, dan Asuransi secara real-time
          await tester.ensureVisible(find.text('Mode Ekspres (Truk)'));
          await tester.tap(find.text('Mode Ekspres (Truk)'));
          await tester.pumpAndSettle();
          expect(find.text('TRK-EXP'), findsOneWidget);

          await tester.ensureVisible(find.text('Peti Kemas (Kapal)'));
          await tester.tap(find.text('Peti Kemas (Kapal)'));
          await tester.pumpAndSettle();
          expect(find.text('KPL-NON'), findsOneWidget);

          await tester.ensureVisible(
            find.text('Hitung dengan Asuransi (0,5%)'),
          );
          await tester.tap(find.text('Hitung dengan Asuransi (0,5%)'));
          await tester.pumpAndSettle();
          expect(find.text('Premi Asuransi (0,5%)'), findsNothing);
          expect(
            find.text('Asuransi 0,5% tersedia (nonaktif)'),
            findsNWidgets(2),
          );

          // Buka PanelCheckpointRute dan catat checkpoint
          final lacakBtn = find.widgetWithText(OutlinedButton, 'Lacak Rute').first;
          await tester.ensureVisible(lacakBtn);
          await tester.tap(lacakBtn);
          await tester.pumpAndSettle();
          expect(find.byType(PanelCheckpointRute), findsOneWidget);

          await tester.tap(find.text('Gudang Utama Bandung'));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Lokasi checkpoint baru'),
            'Hub Transit Cirebon',
          );
          await tester.tap(find.widgetWithText(FilledButton, 'Catat'));
          await tester.pumpAndSettle();
          expect(find.textContaining('Hub Transit Cirebon'), findsWidgets);
          expect(find.text('Daftar Kronologis (2)'), findsOneWidget);

          await tester.tap(find.byTooltip('Tutup'));
          await tester.pumpAndSettle();
          expect(find.byType(PanelCheckpointRute), findsNothing);

          // Kondisi hasil kosong saat filter tidak cocok (Medan 1850 km -> tidak ada <= 1 hari)
          await tester.ensureVisible(
            find.widgetWithText(TextFormField, 'Jarak (km)'),
          );
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Jarak (km)'),
            '1850',
          );
          await tester.ensureVisible(
            find.widgetWithText(FilledButton, 'Hitung Tarif'),
          );
          await tester.tap(find.widgetWithText(FilledButton, 'Hitung Tarif'));
          await tester.pumpAndSettle();

          await tester.ensureVisible(find.text('≤ 1 Hari'));
          await tester.tap(find.text('≤ 1 Hari'));
          await tester.pumpAndSettle();
          expect(
            find.text('Tidak ada moda yang cocok dengan filter ini'),
            findsOneWidget,
          );
          await tester.tap(find.widgetWithText(OutlinedButton, 'Reset Filter'));
          await tester.pumpAndSettle();
          expect(find.text('KA-CARGO'), findsOneWidget);

          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'modePilih mengembalikan HasilSimulasiLayanan dan FormPengirimanPage menyimpannya',
      (tester) async {
        HasilSimulasiLayanan? hasilDipilih;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    hasilDipilih = await Navigator.push<HasilSimulasiLayanan>(
                      ctx,
                      MaterialPageRoute(
                        builder: (_) => const SimulasiLayananPage(
                          modePilih: true,
                          kotaTujuanAwal: 'Surabaya',
                          beratAwalKg: 100,
                          nilaiBarangAwal: 10000000,
                        ),
                      ),
                    );
                  },
                  child: const Text('Buka Simulasi'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Buka Simulasi'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.widgetWithText(FilledButton, 'Hitung Tarif'),
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Hitung Tarif'));
        await tester.pumpAndSettle();

        final pilihPertama =
            find.widgetWithText(FilledButton, 'Pilih Layanan Ini').first;
        await tester.ensureVisible(pilihPertama);
        await tester.tap(pilihPertama);
        await tester.pumpAndSettle();

        expect(hasilDipilih, isNotNull);
        expect(hasilDipilih!.kodeLayanan, equals('KA-CARGO'));
        expect(hasilDipilih!.estimasiHari, equals(3));

        // Uji penyimpanan kodeModa & ongkosKirim di FormPengirimanPage
        final db = await tester.runAsync(
          () => databaseFactoryMemory.openDatabase(
            'test_simulasi_${DateTime.now().microsecondsSinceEpoch}.db',
          ),
        );
        final repo = PengirimanRepository.denganDatabase(db!);
        addTearDown(() async => db.close());

        await tester.pumpWidget(
          MaterialApp(
            home: FormPengirimanPage(
              daftarResiAda: const [],
              repository: repo,
              hasilSimulasi: hasilDipilih,
            ),
          ),
        );

        await tester.scrollUntilVisible(
          find.textContaining('KA-CARGO'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('KA-CARGO'), findsOneWidget);
        expect(
          find.text(formatRupiah(hasilDipilih!.totalTarif)),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.widgetWithText(TextFormField, 'Nomor Resi'),
          -150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nomor Resi'),
          'SLG-2026-0888',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nama Barang'),
          'Printer Thermal',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Harga Satuan (Rp)'),
          '500000',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Jumlah'),
          '2',
        );
        await tester.scrollUntilVisible(
          find.widgetWithText(TextFormField, 'Nama Penerima'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nama Penerima'),
          'Budi Santoso',
        );
        await tester.scrollUntilVisible(
          find.widgetWithText(TextFormField, 'Nomor Telepon'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nomor Telepon'),
          '081234567890',
        );
        await tester.scrollUntilVisible(
          find.widgetWithText(TextFormField, 'Alamat Lengkap'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Alamat Lengkap'),
          'Jl. Basuki Rahmat No. 12, Surabaya',
        );
        await tester.scrollUntilVisible(
          find.widgetWithText(FilledButton, 'Simpan Pengiriman'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(
          find.widgetWithText(FilledButton, 'Simpan Pengiriman'),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();

        final semua = await tester.runAsync(() => repo.ambilSemua());
        expect(semua!.length, equals(1));
        expect(semua.first.kodeModa, equals('KA-CARGO'));
        expect(semua.first.estimasiHari, 3);
        expect(semua.first.ongkosKirim, equals(hasilDipilih!.totalTarif));
      },
    );
  });
}
