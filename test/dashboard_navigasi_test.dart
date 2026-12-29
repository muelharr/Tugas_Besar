import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silog_app/data/order_cache.dart';
import 'package:silog_app/data/pengiriman_repository.dart';
import 'package:silog_app/data/penyimpanan_aman.dart';
import 'package:silog_app/data/preferensi.dart';
import 'package:silog_app/data/stok_repository.dart';
import 'package:silog_app/model/barang.dart';
import 'package:silog_app/model/gudang.dart';
import 'package:silog_app/model/order.dart';
import 'package:silog_app/model/pelanggan.dart';
import 'package:silog_app/model/pengiriman.dart';
import 'package:silog_app/model/stok.dart';
import 'package:silog_app/tampilan/dashboard_page.dart';
import 'package:silog_app/tampilan/main_shell_page.dart';
import 'package:silog_app/tampilan/peta_armada_page.dart';
import 'package:silog_app/tampilan/profil_pengaturan_page.dart';
import 'package:silog_app/widget/grafik_distribusi_card.dart';
import 'package:silog_app/widget/kartu_pengiriman.dart';

// 1x1 PNG transparan valid untuk pengujian pratinjau foto bukti.
final _png1x1Bytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

Pengiriman _buatPengiriman({
  required String resi,
  required String status,
  String tujuan = 'Surabaya',
  double harga = 100000,
  int jumlah = 1,
}) {
  return Pengiriman(
    resi: resi,
    asal: Gudang(kode: 'GD-BDG', nama: 'Gudang Utama Bandung', kota: 'Bandung'),
    kotaTujuan: tujuan,
    barang: Barang(kode: 'B-01', nama: 'Barang Uji', hargaSatuan: harga),
    jumlah: jumlah,
    tanggalKirim: DateTime(2026, 9, 10),
    status: status,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PenyimpananAman', () {
    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
    });

    test('mengembalikan null dan false saat token belum disimpan', () async {
      const penyimpanan = PenyimpananAman();

      expect(await penyimpanan.ambilToken(), isNull);
      expect(await penyimpanan.adaToken(), isFalse);
    });

    test('menyimpan token yang di-trim dan membacanya kembali', () async {
      const penyimpanan = PenyimpananAman();

      await penyimpanan.simpanToken('  slg_token_rahasia_123  ');

      expect(await penyimpanan.ambilToken(), equals('slg_token_rahasia_123'));
      expect(await penyimpanan.adaToken(), isTrue);
    });

    test('menolak token kosong atau hanya spasi', () async {
      const penyimpanan = PenyimpananAman();

      await expectLater(
        () => penyimpanan.simpanToken('   '),
        throwsArgumentError,
      );
      expect(await penyimpanan.adaToken(), isFalse);
    });

    test('menghapus token tersimpan dengan benar', () async {
      const penyimpanan = PenyimpananAman();

      await penyimpanan.simpanToken('slg_token_rahasia_123');
      await penyimpanan.hapusToken();

      expect(await penyimpanan.ambilToken(), isNull);
      expect(await penyimpanan.adaToken(), isFalse);
    });

    test('apiBase default memakai HTTPS', () {
      expect(
        PenyimpananAman.apiBase,
        equals('https://jsonplaceholder.typicode.com'),
      );
      expect(PenyimpananAman.isApiBaseHttps, isTrue);
    });
  });

  group('RingkasanDistribusi', () {
    test('menghitung jumlah dan persentase status pengiriman', () {
      final daftar = [
        _buatPengiriman(resi: 'SLG-2026-0001', status: 'Menunggu Pickup'),
        _buatPengiriman(resi: 'SLG-2026-0002', status: 'Dalam Perjalanan'),
        _buatPengiriman(resi: 'SLG-2026-0003', status: 'Diterima'),
        _buatPengiriman(resi: 'SLG-2026-0004', status: 'Diterima'),
        _buatPengiriman(resi: 'SLG-2026-0005', status: 'Draft'),
      ];

      final r = RingkasanDistribusi.dariData(
        daftarPengiriman: daftar,
        totalStok: 250,
        kapasitasGudang: 1000,
      );

      expect(r.totalPengiriman, equals(5));
      expect(r.menungguPickup, equals(1));
      expect(r.dalamPerjalanan, equals(1));
      expect(r.diterima, equals(2));
      expect(r.lainnya, equals(1));
      expect(r.persentaseStatus(r.diterima), closeTo(0.4, 0.0001));
      expect(r.persenStatus(r.diterima), equals(40));
      expect(r.rasioOkupansiGudang, closeTo(0.25, 0.0001));
      expect(r.persenOkupansiGudang, equals(25));
    });

    test('mengembalikan 0 tanpa NaN saat data pengiriman dan kapasitas kosong', () {
      final r = RingkasanDistribusi.dariData(
        daftarPengiriman: const [],
        totalStok: 0,
        kapasitasGudang: 0,
      );

      expect(r.totalPengiriman, equals(0));
      expect(r.persentaseStatus(0), equals(0.0));
      expect(r.persenStatus(0), equals(0));
      expect(r.rasioOkupansiGudang, equals(0.0));
      expect(r.persenOkupansiGudang, equals(0));
    });

    test('membatasi okupansi gudang maksimal 100 persen saat melebihi kapasitas', () {
      final r = RingkasanDistribusi.dariData(
        daftarPengiriman: const [],
        totalStok: 1500,
        kapasitasGudang: 1000,
      );

      expect(r.rasioOkupansiGudang, equals(1.0));
      expect(r.persenOkupansiGudang, equals(100));
    });
  });

  group('GrafikDistribusiCard', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('tampil rapi tanpa overflow di mode $mode (390x844)', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final ringkasan = RingkasanDistribusi.dariData(
          daftarPengiriman: [
            _buatPengiriman(resi: 'SLG-2026-0001', status: 'Menunggu Pickup'),
            _buatPengiriman(resi: 'SLG-2026-0002', status: 'Dalam Perjalanan'),
            _buatPengiriman(resi: 'SLG-2026-0003', status: 'Diterima'),
          ],
          totalStok: 420,
          kapasitasGudang: 1000,
        );

        await tester.pumpWidget(
          MaterialApp(
            themeMode: mode,
            theme: ThemeData.light(useMaterial3: true),
            darkTheme: ThemeData.dark(useMaterial3: true),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: GrafikDistribusiCard(ringkasan: ringkasan),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AnimatedFractionallySizedBox), findsNWidgets(4));
        expect(find.textContaining('33%'), findsNWidgets(3));
        expect(find.textContaining('42%'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('KartuPengiriman', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('adaptif mode $mode tanpa overflow dan memanggil onTap', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var ditekan = false;
        final item = _buatPengiriman(
          resi: 'SLG-2026-9999',
          status: 'Tiba di Kota Tujuan',
          tujuan: 'Bandar Lampung Selatan',
        );

        await tester.pumpWidget(
          MaterialApp(
            themeMode: mode,
            theme: ThemeData.light(useMaterial3: true),
            darkTheme: ThemeData.dark(useMaterial3: true),
            home: Scaffold(
              body: KartuPengiriman(
                pengiriman: item,
                onTap: () => ditekan = true,
              ),
            ),
          ),
        );

        expect(find.text('SLG-2026-9999'), findsOneWidget);
        expect(find.text('Tiba di Kota Tujuan'), findsOneWidget);
        expect(find.text('Bandung - Bandar Lampung Selatan'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byType(KartuPengiriman));
        expect(ditekan, isTrue);
      });
    }
  });

  group('ProfilPengaturanPage', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({'gudang_terakhir': 'GD-BDG'});
      FlutterSecureStorage.setMockInitialValues({});
    });

    testWidgets('simpan profil, toggle mode gelap, serta simpan dan hapus token', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      bool? modeGelapBaru;
      var profilDiubah = false;
      final pref = Preferensi();
      const penyimpanan = PenyimpananAman();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(useMaterial3: true),
          home: ProfilPengaturanPage(
            modeGelap: false,
            onUbahModeGelap: (v) => modeGelapBaru = v,
            preferensi: pref,
            penyimpananAman: penyimpanan,
            onProfilDiubah: () => profilDiubah = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Awal belum ada token & endpoint HTTPS tampil
      expect(find.text('Belum Ada Token Sesi'), findsOneWidget);
      expect(find.text(PenyimpananAman.apiBase), findsOneWidget);

      // Ubah dan simpan nama petugas
      await tester.enterText(
        find.byKey(const Key('field_nama_petugas')),
        'Dika Pratama',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Simpan Profil'));
      await tester.pumpAndSettle();

      expect(await pref.ambilPetugas(), equals('Dika Pratama'));
      expect(profilDiubah, isTrue);

      // Toggle mode gelap
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(modeGelapBaru, isTrue);

      // Simpan token sesi terenkripsi
      await tester.ensureVisible(find.byKey(const Key('field_token_sesi')));
      await tester.enterText(
        find.byKey(const Key('field_token_sesi')),
        'slg_token_aman_2026',
      );
      await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Simpan Token'),
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Simpan Token'));
      await tester.pumpAndSettle();

      expect(await penyimpanan.ambilToken(), equals('slg_token_aman_2026'));
      expect(find.text('Tersimpan & Terenkripsi'), findsOneWidget);

      // Hapus token sesi dengan dialog konfirmasi
      await tester.ensureVisible(
        find.widgetWithText(OutlinedButton, 'Hapus Token'),
      );
      await tester.tap(find.widgetWithText(OutlinedButton, 'Hapus Token'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();

      expect(await penyimpanan.ambilToken(), isNull);
      expect(find.text('Belum Ada Token Sesi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('DashboardPage', () {
    testWidgets('menampilkan indikator loading saat data sedang dimuat', (
      tester,
    ) async {
      final completer = Completer<DataDashboard>();

      await tester.pumpWidget(
        MaterialApp(
          home: DashboardPage(
            modeGelap: false,
            sumberData: () => completer.future,
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      completer.complete(
        const DataDashboard(
          namaPetugas: 'Dika',
          kodeGudang: 'GD-BDG',
          daftarPengiriman: [],
          daftarStok: [],
        ),
      );
      await tester.pumpAndSettle();
    });

    testWidgets(
      'menampilkan 4 KPI, grafik distribusi, dan 3 aksi cepat tanpa overflow (390x844)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var pindaiDitekan = false;
        var tarifDitekan = false;
        var petaDitekan = false;

        final data = DataDashboard(
          namaPetugas: 'Dika',
          kodeGudang: 'GD-BDG',
          daftarPengiriman: [
            _buatPengiriman(
              resi: 'SLG-2026-0001',
              status: 'Menunggu Pickup',
              harga: 500000,
              jumlah: 2,
            ),
            _buatPengiriman(
              resi: 'SLG-2026-0002',
              status: 'Dalam Perjalanan',
              harga: 1000000,
              jumlah: 1,
            ),
            _buatPengiriman(
              resi: 'SLG-2026-0003',
              status: 'Diterima',
              harga: 250000,
              jumlah: 4,
            ),
          ],
          daftarStok: [
            Stok(
              id: 1,
              kodeBarang: 'B-01',
              namaBarang: 'Kardus Besar',
              kodeGudang: 'GD-BDG',
              jumlah: 5,
              diperbaruiPada: DateTime(2026, 9, 10),
            ),
            Stok(
              id: 2,
              kodeBarang: 'B-02',
              namaBarang: 'Lakban Bening',
              kodeGudang: 'GD-BDG',
              jumlah: 100,
              diperbaruiPada: DateTime(2026, 9, 10),
            ),
          ],
          jumlahAntreanSinkron: 2,
          sinkronisasiTerhubung: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(useMaterial3: true),
            home: DashboardPage(
              modeGelap: false,
              sumberData: () async => data,
              onBukaPindai: () => pindaiDitekan = true,
              onBukaHitungTarif: () => tarifDitekan = true,
              onBukaPeta: () => petaDitekan = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Halo, Dika'), findsOneWidget);
        expect(find.text('GD-BDG'), findsOneWidget);
        expect(find.text('Total Pengiriman'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        expect(find.text('Total Nilai Barang'), findsOneWidget);
        expect(find.text('Rp3.000.000'), findsOneWidget);
        expect(find.text('Stok Kritis'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);
        expect(find.text('Antrean Sinkronisasi'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.byType(GrafikDistribusiCard), findsOneWidget);

        await tester.ensureVisible(find.text('Pindai QR'));
        await tester.tap(find.text('Pindai QR'));
        await tester.ensureVisible(find.text('Hitung Tarif'));
        await tester.tap(find.text('Hitung Tarif'));
        await tester.ensureVisible(find.text('Peta Armada'));
        await tester.tap(find.text('Peta Armada'));

        expect(pindaiDitekan, isTrue);
        expect(tarifDitekan, isTrue);
        expect(petaDitekan, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('menampilkan kondisi kosong saat belum ada pengiriman dan stok', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DashboardPage(
            modeGelap: false,
            sumberData: () async => const DataDashboard(
              namaPetugas: 'Dika',
              kodeGudang: 'GD-BDG',
              daftarPengiriman: [],
              daftarStok: [],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Belum ada data operasional'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('menampilkan kondisi gagal dan pulih saat tekan Muat Ulang', (
      tester,
    ) async {
      var percobaan = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: DashboardPage(
            modeGelap: false,
            sumberData: () async {
              percobaan++;
              if (percobaan == 1) {
                throw StateError('Koneksi lokal gagal');
              }
              return DataDashboard(
                namaPetugas: 'Dika',
                kodeGudang: 'GD-BDG',
                daftarPengiriman: [
                  _buatPengiriman(resi: 'SLG-2026-0001', status: 'Diterima'),
                ],
                daftarStok: const [],
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Koneksi lokal gagal'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Muat Ulang'));
      await tester.pumpAndSettle();

      expect(find.text('Total Pengiriman'), findsOneWidget);
      expect(percobaan, equals(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'menampilkan tanda - saat sinkronisasi belum terhubung (desktop 1280x800)',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final data = DataDashboard(
          namaPetugas: 'Dika',
          kodeGudang: 'GD-BDG',
          daftarPengiriman: [
            _buatPengiriman(resi: 'SLG-2026-0001', status: 'Diterima'),
          ],
          daftarStok: const [],
          sinkronisasiTerhubung: false,
        );

        await tester.pumpWidget(
          MaterialApp(
            themeMode: ThemeMode.dark,
            darkTheme: ThemeData.dark(useMaterial3: true),
            home: DashboardPage(
              modeGelap: true,
              sumberData: () async => data,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('-'), findsOneWidget);
        expect(find.text('Menunggu integrasi sync'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('PetaArmadaPage & DetailTitikDiterimaSheet', () {
    testWidgets(
      'DetailTitikDiterimaSheet menampilkan detail lengkap dan fallback tanpa foto/penerima',
      (tester) async {
        final pengiriman = _buatPengiriman(
          resi: 'SLG-2026-0101',
          status: 'Diterima',
        )
          ..latitudeDiterima = -6.917464
          ..longitudeDiterima = 107.619123;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DetailTitikDiterimaSheet(
                pengiriman: pengiriman,
                jarakKm: 6.25,
              ),
            ),
          ),
        );

        expect(find.text('SLG-2026-0101'), findsOneWidget);
        expect(find.text('Barang Uji'), findsOneWidget);
        expect(find.text('Belum dicatat'), findsOneWidget);
        expect(find.text('-6.917464, 107.619123'), findsOneWidget);
        expect(
          find.text('Foto bukti serah terima belum diunggah'),
          findsOneWidget,
        );
        expect(find.textContaining('6.25 km'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'DetailTitikDiterimaSheet menampilkan nama penerima dan pratinjau Image foto bukti',
      (tester) async {
        final pengiriman = Pengiriman(
          resi: 'SLG-2026-0102',
          asal: Gudang(
            kode: 'GD-BDG',
            nama: 'Gudang Utama Bandung',
            kota: 'Bandung',
          ),
          kotaTujuan: 'Bandung',
          barang: Barang(
            kode: 'B-99',
            nama: 'Paket Elektronik',
            hargaSatuan: 900000,
          ),
          jumlah: 2,
          tanggalKirim: DateTime(2026, 9, 10),
          status: 'Diterima',
          pelanggan: Pelanggan(
            kode: 'P-01',
            nama: 'Siti Rahma',
            telepon: '081234567890',
            alamat: 'Jl. Dago No. 10, Bandung',
          ),
        )
          ..latitudeDiterima = -6.885123
          ..longitudeDiterima = 107.613456
          ..fotoBuktiBytes = _png1x1Bytes
          ..namaFotoBukti = 'bukti_serah_terima.png';

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DetailTitikDiterimaSheet(
                pengiriman: pengiriman,
                jarakKm: 4.5,
              ),
            ),
          ),
        );

        expect(find.text('SLG-2026-0102'), findsOneWidget);
        expect(find.text('Siti Rahma'), findsOneWidget);
        expect(find.text('bukti_serah_terima.png'), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'FilterChip layer di PetaArmadaPage tampil dan dapat di-toggle (390x844)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final diterima = _buatPengiriman(
          resi: 'SLG-2026-0201',
          status: 'Diterima',
        )
          ..latitudeDiterima = -6.917464
          ..longitudeDiterima = 107.619123;

        await tester.pumpWidget(
          MaterialApp(
            home: PetaArmadaPage(daftarPengiriman: [diterima]),
          ),
        );

        final chipGudang = find.widgetWithText(FilterChip, 'Gudang');
        final chipArmada = find.widgetWithText(FilterChip, 'Armada Saya');
        final chipTitik = find.widgetWithText(FilterChip, 'Titik Diterima (1)');

        expect(chipGudang, findsOneWidget);
        expect(chipArmada, findsOneWidget);
        expect(chipTitik, findsOneWidget);

        expect(tester.widget<FilterChip>(chipGudang).selected, isTrue);
        await tester.tap(chipGudang);
        await tester.pump();
        expect(tester.widget<FilterChip>(chipGudang).selected, isFalse);

        await tester.tap(chipArmada);
        await tester.pump();
        expect(tester.widget<FilterChip>(chipArmada).selected, isFalse);

        await tester.tap(chipTitik);
        await tester.pump();
        expect(tester.widget<FilterChip>(chipTitik).selected, isFalse);
      },
    );

    testWidgets(
      'marker titik diterima memakai InkWell yang bisa difokuskan dan membuka bottom sheet',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final diterima = _buatPengiriman(
          resi: 'SLG-2026-0301',
          status: 'Diterima',
        )
          ..latitudeDiterima = -6.8842
          ..longitudeDiterima = 107.5731;

        await tester.pumpWidget(
          MaterialApp(
            home: PetaArmadaPage(daftarPengiriman: [diterima]),
          ),
        );
        await tester.pump();

        final markerInkWell = find.ancestor(
          of: find.text('SLG-2026-0301'),
          matching: find.byType(InkWell),
        );
        expect(markerInkWell, findsOneWidget);
        expect(tester.widget<InkWell>(markerInkWell).onTap, isNotNull);
        expect(
          tester.getSemantics(markerInkWell).label,
          contains('Detail titik serah terima SLG-2026-0301'),
        );

        await tester.tap(markerInkWell);
        await tester.pumpAndSettle();

        expect(find.byType(DetailTitikDiterimaSheet), findsOneWidget);
        expect(find.text('-6.884200, 107.573100'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Tutup'));
        await tester.pumpAndSettle();
        expect(find.byType(DetailTitikDiterimaSheet), findsNothing);
      },
    );
  });

  group('MainShellPage', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        'perpindahan 4 tab NavigationBar mulus di mode $mode (390x844)',
        (tester) async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final data = DataDashboard(
            namaPetugas: 'Dika',
            kodeGudang: 'GD-BDG',
            daftarPengiriman: [
              _buatPengiriman(resi: 'SLG-2026-0001', status: 'Diterima'),
            ],
            daftarStok: const [],
          );

          await tester.pumpWidget(
            MaterialApp(
              themeMode: mode,
              theme: ThemeData.light(useMaterial3: true),
              darkTheme: ThemeData.dark(useMaterial3: true),
              home: MainShellPage(
                modeGelap: mode == ThemeMode.dark,
                onUbahModeGelap: (_) {},
                sumberDataDashboard: () async => data,
                halamanPengiriman: const Scaffold(
                  body: Center(child: Text('Stub Pengiriman')),
                ),
                halamanStok: const Scaffold(
                  body: Center(child: Text('Stub Stok')),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(NavigationBar), findsOneWidget);
          expect(find.byType(NavigationDestination), findsNWidgets(4));
          expect(find.text('Beranda'), findsOneWidget);
          expect(find.text('Pengiriman'), findsOneWidget);
          expect(find.text('Stok'), findsOneWidget);
          expect(find.text('Layanan'), findsOneWidget);
          expect(find.text('Total Pengiriman'), findsOneWidget);

          await tester.tap(find.text('Pengiriman'));
          await tester.pumpAndSettle();
          expect(find.text('Stub Pengiriman'), findsOneWidget);

          await tester.tap(find.text('Stok'));
          await tester.pumpAndSettle();
          expect(find.text('Stub Stok'), findsOneWidget);

          await tester.tap(find.text('Layanan'));
          await tester.pumpAndSettle();
          expect(find.text('Peta Armada'), findsOneWidget);
          expect(find.text('Order Layanan Web'), findsOneWidget);
          expect(find.text('Simulasi Tarif Multi-Moda'), findsOneWidget);
          expect(find.text('Pindai Kode Barang'), findsOneWidget);
          expect(find.text('Profil & Keamanan Token'), findsOneWidget);

          await tester.ensureVisible(find.text('Simulasi Tarif Multi-Moda'));
          await tester.tap(find.text('Simulasi Tarif Multi-Moda'));
          await tester.pumpAndSettle();
          expect(
            find.text('Simulasi Layanan Multi-Moda'),
            findsOneWidget,
          );
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.text('Simulasi Tarif Multi-Moda'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('Integrasi Repositori Dashboard & Peta', () {
    Future<void> tungguDanPompa(WidgetTester tester) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();
    }

    test('kapasitasUntukGudang mengembalikan kapasitas sesuai kode gudang', () {
      expect(kapasitasUntukGudang('GD-BDG'), equals(1000));
      expect(kapasitasUntukGudang('GD-JKT'), equals(1500));
      expect(kapasitasUntukGudang('GD-SBY'), equals(1200));
      expect(kapasitasUntukGudang('GD-MKS'), equals(800));
      expect(kapasitasUntukGudang('GD-XXX'), equals(1000));
    });

    testWidgets(
      'DashboardPage membaca data aktual dari PengirimanRepository, StokRepository, dan OrderCache',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'nama_petugas': 'Dika',
          'gudang_terakhir': 'GD-JKT',
        });

        final db = (await tester.runAsync(
          () => databaseFactoryMemory.openDatabase(
            'uji_dashboard_${DateTime.now().microsecondsSinceEpoch}.db',
          ),
        ))!;
        addTearDown(() => db.close());

        final pengirimanRepo = PengirimanRepository.denganDatabase(db);
        final stokRepo = StokRepository.denganDatabase(db);
        final orderCache = OrderCache.denganDatabase(db);

        await tester.runAsync(() async {
          await pengirimanRepo.simpan(
            _buatPengiriman(
              resi: 'SLG-2026-8801',
              status: 'Diterima',
              harga: 500000,
              jumlah: 3,
            ),
          );
          await stokRepo.simpan(
            Stok(
              kodeBarang: 'B-01',
              namaBarang: 'Kardus Besar',
              kodeGudang: 'GD-JKT',
              jumlah: 8,
              stokMinimum: 12,
              diperbaruiPada: DateTime(2026, 12, 30),
              tersinkron: false,
            ),
          );
          await stokRepo.simpan(
            Stok(
              kodeBarang: 'B-02',
              namaBarang: 'Lakban Bening',
              kodeGudang: 'GD-JKT',
              jumlah: 50,
              stokMinimum: 10,
              diperbaruiPada: DateTime(2026, 12, 30),
              tersinkron: true,
            ),
          );
          await orderCache.tambahOrderTertunda(
            Order(
              idPelanggan: 7,
              judul: 'Order Offline Uji',
              keterangan: 'Menunggu jaringan',
            ),
          );
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(useMaterial3: true),
            home: DashboardPage(
              modeGelap: false,
              preferensi: Preferensi(),
              pengirimanRepo: pengirimanRepo,
              stokRepo: stokRepo,
              orderCache: orderCache,
            ),
          ),
        );
        await tungguDanPompa(tester);

        expect(find.text('Halo, Dika'), findsOneWidget);
        expect(find.text('GD-JKT'), findsOneWidget);
        expect(find.text('Rp1.500.000'), findsOneWidget);
        expect(find.text('Total Pengiriman'), findsOneWidget);
        expect(find.text('1'), findsNWidgets(2)); // Total Pengiriman + Stok Kritis
        expect(find.text('2'), findsOneWidget); // 1 stok belum sync + 1 order tertunda
        expect(find.text('Menunggu kirim ke API'), findsOneWidget);
        expect(find.text('58 / 1500 unit'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'MainShellPage membuka PetaArmadaPage dengan pin Diterima dari PengirimanRepository',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({
          'nama_petugas': 'Dika',
          'gudang_terakhir': 'GD-BDG',
        });

        final db = (await tester.runAsync(
          () => databaseFactoryMemory.openDatabase(
            'uji_peta_${DateTime.now().microsecondsSinceEpoch}.db',
          ),
        ))!;
        addTearDown(() => db.close());

        final pengirimanRepo = PengirimanRepository.denganDatabase(db);
        final stokRepo = StokRepository.denganDatabase(db);
        final orderCache = OrderCache.denganDatabase(db);

        await tester.runAsync(
          () => pengirimanRepo.simpan(
            _buatPengiriman(
              resi: 'SLG-2026-9001',
              status: 'Diterima',
            )
              ..latitudeDiterima = -6.8842
              ..longitudeDiterima = 107.5731,
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(useMaterial3: true),
            home: MainShellPage(
              modeGelap: false,
              preferensi: Preferensi(),
              pengirimanRepo: pengirimanRepo,
              stokRepo: stokRepo,
              orderCache: orderCache,
              halamanPengiriman: const Scaffold(
                body: Center(child: Text('Stub Pengiriman')),
              ),
              halamanStok: const Scaffold(
                body: Center(child: Text('Stub Stok')),
              ),
            ),
          ),
        );
        await tungguDanPompa(tester);

        await tester.ensureVisible(find.text('Peta Armada'));
        await tester.tap(find.text('Peta Armada'));
        await tungguDanPompa(tester);

        expect(find.text('Titik Diterima (1)'), findsOneWidget);
        expect(find.text('SLG-2026-9001'), findsOneWidget);
      },
    );
  });
}
