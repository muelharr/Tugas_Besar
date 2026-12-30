import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silog_app/data/order_api.dart';
import 'package:silog_app/data/order_cache.dart';
import 'package:silog_app/data/preferensi.dart';
import 'package:silog_app/data/stok_repository.dart';
import 'package:silog_app/layanan/layanan_sinkronisasi.dart';
import 'package:silog_app/model/mutasi_stok.dart';
import 'package:silog_app/model/order.dart';
import 'package:silog_app/model/stok.dart';
import 'package:silog_app/tampilan/order_page.dart';
import 'package:silog_app/tampilan/stok_page.dart';

Future<void> _tungguDanPompa(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await tester.pump(const Duration(milliseconds: 350));
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  group('Model Stok', () {
    test('toMap dan fromMap mempertahankan seluruh field termasuk tersinkron & stokMinimum', () {
      final waktu = DateTime(2026, 12, 25, 10, 15);
      final awal = Stok(
        id: 7,
        kodeBarang: 'BRG-001',
        namaBarang: 'Kardus Besar',
        kodeGudang: 'GD-BDG',
        jumlah: 15,
        stokMinimum: 8,
        diperbaruiPada: waktu,
        tersinkron: true,
      );

      final hasil = Stok.fromMap(7, awal.toMap());

      expect(hasil.id, 7);
      expect(hasil.kodeBarang, 'BRG-001');
      expect(hasil.namaBarang, 'Kardus Besar');
      expect(hasil.kodeGudang, 'GD-BDG');
      expect(hasil.jumlah, 15);
      expect(hasil.stokMinimum, 8);
      expect(hasil.diperbaruiPada, waktu);
      expect(hasil.tersinkron, isTrue);
    });

    test('fromMap memberi nilai default aman untuk data lama tanpa tersinkron & stokMinimum', () {
      final hasil = Stok.fromMap(1, {
        'kodeBarang': 'BRG-LAMA',
        'namaBarang': 'Lakban Bening',
        'kodeGudang': 'GD-JKT',
        'jumlah': 5,
        'diperbaruiPada': '2026-12-20T08:00:00.000',
      });

      expect(hasil.tersinkron, isFalse);
      expect(hasil.stokMinimum, 10);
      expect(hasil.statusStok, 'Menipis');
      expect(hasil.isKritis, isTrue);
    });

    test('salinDengan menandai tersinkron false saat jumlah diubah dan keOrder mengonversi ke Order', () {
      final awal = Stok(
        id: 2,
        kodeBarang: 'BRG-002',
        namaBarang: 'Bubble Wrap',
        kodeGudang: 'GD-SBY',
        jumlah: 20,
        stokMinimum: 10,
        diperbaruiPada: DateTime(2026, 12, 25, 9, 0),
        tersinkron: true,
      );

      final diubah = awal.salinDengan(jumlah: 0);
      expect(diubah.tersinkron, isFalse);
      expect(diubah.statusStok, 'Habis');
      expect(diubah.isKritis, isTrue);

      final order = awal.keOrder();
      expect(order.idPelanggan, 1);
      expect(order.judul, contains('BRG-002'));
      expect(order.judul, contains('GD-SBY'));
      expect(order.keterangan, contains('Bubble Wrap'));
      expect(order.keterangan, contains('20 unit'));
    });
  });

  group('Model Order', () {
    test('fromJson dan toJson konsisten melakukan serialisasi', () {
      final jsonAsli = {
        'id': 101,
        'userId': 9,
        'title': 'Order Bandung - Makassar',
        'body': '5 koli, berat 60 kg',
      };

      final order = Order.fromJson(jsonAsli);
      expect(order.id, 101);
      expect(order.idPelanggan, 9);
      expect(order.judul, 'Order Bandung - Makassar');
      expect(order.keterangan, '5 koli, berat 60 kg');

      expect(order.toJson(), {
        'userId': 9,
        'title': 'Order Bandung - Makassar',
        'body': '5 koli, berat 60 kg',
      });
    });

    test('fromJson menangani field null dengan nilai fallback', () {
      final order = Order.fromJson({});
      expect(order.id, isNull);
      expect(order.idPelanggan, 0);
      expect(order.judul, '(tanpa judul)');
      expect(order.keterangan, '');
    });
  });

  group('Model MutasiStok', () {
    test('toMap, fromMap, dan teksDelta bekerja dengan benar', () {
      final waktu = DateTime(2026, 12, 25, 11, 0);
      final masuk = MutasiStok(
        kodeBarang: 'B-101',
        namaBarang: 'Peti Kayu',
        kodeGudang: 'GD-BDG',
        delta: 3,
        sumber: 'Scan QR',
        waktu: waktu,
      );
      final hasil = MutasiStok.fromMap(1, masuk.toMap());
      expect(hasil.kodeBarang, 'B-101');
      expect(hasil.namaBarang, 'Peti Kayu');
      expect(hasil.kodeGudang, 'GD-BDG');
      expect(hasil.delta, 3);
      expect(hasil.sumber, 'Scan QR');
      expect(hasil.teksDelta, '+3');

      final keluar = MutasiStok(
        kodeBarang: 'B-101',
        namaBarang: 'Peti Kayu',
        kodeGudang: 'GD-BDG',
        delta: -2,
        sumber: 'Manual',
        waktu: waktu,
      );
      expect(keluar.teksDelta, '-2');
    });
  });

  group('OrderApi dengan MockClient', () {
    test('menangkap http.ClientException menjadi GagalApi yang rapi', () async {
      final mockClient = MockClient((_) async {
        throw http.ClientException('Failed to fetch');
      });
      final api = OrderApi(client: mockClient);

      await expectLater(
        () => api.ambilDaftar(),
        throwsA(isA<GagalApi>()),
      );
      await expectLater(
        () => api.kirimOrder(
          Order(idPelanggan: 1, judul: 'Tes', keterangan: 'Offline'),
        ),
        throwsA(isA<GagalApi>()),
      );
    });

    test('hanya menerima baseUrl HTTPS dan fallback ke default bila HTTP biasa', () {
      final apiAman = OrderApi(baseUrl: 'https://api.silog.example.com/');
      expect(apiAman.basisUrl, 'https://api.silog.example.com');

      final apiTidakAman = OrderApi(baseUrl: 'http://tidak-aman.example.com');
      expect(apiTidakAman.basisUrl, 'https://jsonplaceholder.typicode.com');
    });
  });

  group('StokRepository & LayananSinkronisasi', () {
    late Database db;
    late StokRepository repo;

    setUp(() async {
      db = await databaseFactoryMemory.openDatabase(
        'test_stok_sync_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      repo = StokRepository.denganDatabase(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('LayananSinkronisasi sukses mengirim semua item tertunda dan menandai tersinkron', () async {
      await repo.simpan(
        Stok(
          kodeBarang: 'B-01',
          namaBarang: 'Kardus Kecil',
          kodeGudang: 'GD-BDG',
          jumlah: 12,
          diperbaruiPada: DateTime(2026, 12, 25, 8, 0),
        ),
      );
      await repo.simpan(
        Stok(
          kodeBarang: 'B-02',
          namaBarang: 'Karung Goni',
          kodeGudang: 'GD-JKT',
          jumlah: 5,
          diperbaruiPada: DateTime(2026, 12, 25, 8, 5),
        ),
      );

      var jumlahPermintaan = 0;
      final mockClient = MockClient((req) async {
        jumlahPermintaan++;
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'id': 100 + jumlahPermintaan, ...body}),
          201,
        );
      });

      final layanan = LayananSinkronisasi(
        repo: repo,
        api: OrderApi(client: mockClient),
      );

      final berhasil = await layanan.kirimYangTertunda();

      expect(berhasil, 2);
      expect(jumlahPermintaan, 2);
      expect(layanan.pesanGagalTerakhir, isNull);
      expect(await repo.hitungBelumTersinkron(), 0);
    });

    test('LayananSinkronisasi berhenti (break) saat GagalApi agar sisa antrean aman di lokal', () async {
      await repo.simpan(
        Stok(
          kodeBarang: 'B-01',
          namaBarang: 'Item Pertama',
          kodeGudang: 'GD-BDG',
          jumlah: 20,
          diperbaruiPada: DateTime(2026, 12, 25, 8, 0),
        ),
      );
      await repo.simpan(
        Stok(
          kodeBarang: 'B-02',
          namaBarang: 'Item Kedua',
          kodeGudang: 'GD-BDG',
          jumlah: 8,
          diperbaruiPada: DateTime(2026, 12, 25, 8, 1),
        ),
      );
      await repo.simpan(
        Stok(
          kodeBarang: 'B-03',
          namaBarang: 'Item Ketiga',
          kodeGudang: 'GD-BDG',
          jumlah: 3,
          diperbaruiPada: DateTime(2026, 12, 25, 8, 2),
        ),
      );

      var panggilan = 0;
      final mockClient = MockClient((req) async {
        panggilan++;
        if (panggilan == 1) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'id': 201, ...body}), 201);
        }
        throw http.ClientException('Koneksi terputus');
      });

      final layanan = LayananSinkronisasi(
        repo: repo,
        api: OrderApi(client: mockClient),
      );

      final berhasil = await layanan.kirimYangTertunda();

      expect(berhasil, 1);
      expect(panggilan, 2); // berhenti di item ke-2, tidak mencoba item ke-3
      expect(layanan.pesanGagalTerakhir, isNotNull);

      final sisa = await repo.ambilBelumTersinkron();
      expect(sisa.length, 2);
      expect(sisa.map((e) => e.kodeBarang), ['B-02', 'B-03']);
    });

    test('tambahStokDariPindai menandai tersinkron false dan mencatat log mutasi Scan QR', () async {
      final pertama = await repo.tambahStokDariPindai(
        kodeBarang: 'QR-01',
        namaBarang: 'Paket Elektronik',
        kodeGudang: 'GD-BDG',
      );
      expect(pertama.jumlah, 1);
      expect(pertama.tersinkron, isFalse);

      await repo.tandaiTersinkron(pertama.id!);
      final kedua = await repo.tambahStokDariPindai(
        kodeBarang: 'QR-01',
        namaBarang: 'Paket Elektronik',
        kodeGudang: 'GD-BDG',
      );
      expect(kedua.jumlah, 2);
      expect(kedua.tersinkron, isFalse);

      final mutasi = await repo.ambilRiwayatMutasi(sumber: 'Scan QR');
      expect(mutasi.length, 2);
      expect(mutasi.every((m) => m.delta == 1 && m.sumber == 'Scan QR'), isTrue);
    });

    test('hitungStokKritis menghitung item dengan jumlah <= stokMinimum', () async {
      await repo.simpan(
        Stok(
          kodeBarang: 'A-1',
          namaBarang: 'Aman',
          kodeGudang: 'GD-BDG',
          jumlah: 25,
          stokMinimum: 10,
          diperbaruiPada: DateTime.now(),
        ),
      );
      await repo.simpan(
        Stok(
          kodeBarang: 'A-2',
          namaBarang: 'Menipis',
          kodeGudang: 'GD-BDG',
          jumlah: 10,
          stokMinimum: 10,
          diperbaruiPada: DateTime.now(),
        ),
      );
      await repo.simpan(
        Stok(
          kodeBarang: 'A-3',
          namaBarang: 'Habis',
          kodeGudang: 'GD-BDG',
          jumlah: 0,
          stokMinimum: 5,
          diperbaruiPada: DateTime.now(),
        ),
      );

      expect(await repo.hitungStokKritis('GD-BDG'), 2);
      expect(await repo.hitungStokKritis('GD-JKT'), 0);
    });

    test('OrderCache memisahkan antrean order offline sehingga simpanSemua tidak menghapus order tertunda', () async {
      final cache = OrderCache.denganDatabase(db);
      final tertunda = await cache.tambahOrderTertunda(
        Order(
          idPelanggan: 12,
          judul: 'Order Offline Tertunda',
          keterangan: 'Disimpan di antrean lokal saat jaringan mati',
        ),
      );

      expect(tertunda.idLokal, isPositive);
      expect(await cache.hitungOrderTertunda(), 1);
      expect(await cache.ambilSemua(), isEmpty);

      // Saat online, _muatUlang() memanggil simpanSemua() dengan daftar server
      await cache.simpanSemua([
        Order(
          id: 1,
          idPelanggan: 1,
          judul: 'Order Dari Server',
          keterangan: 'Data daring',
        ),
      ]);

      final server = await cache.ambilSemua();
      final sisaTertunda = await cache.ambilOrderTertunda();
      expect(server.length, 1);
      expect(server.first.judul, 'Order Dari Server');
      expect(sisaTertunda.length, 1);
      expect(sisaTertunda.first.order.judul, 'Order Offline Tertunda');
    });

    test('LayananSinkronisasi mengirim ulang stok tertunda dan antrean order offline saat koneksi pulih', () async {
      final cache = OrderCache.denganDatabase(db);
      await repo.simpan(
        Stok(
          kodeBarang: 'B-99',
          namaBarang: 'Palet Kayu',
          kodeGudang: 'GD-BDG',
          jumlah: 7,
          diperbaruiPada: DateTime(2026, 12, 29, 9, 0),
        ),
      );
      await cache.tambahOrderTertunda(
        Order(
          idPelanggan: 22,
          judul: 'Order Offline Siap Sync',
          keterangan: '4 koli tujuan Semarang',
        ),
      );

      var nomor = 0;
      final mockClient = MockClient((req) async {
        nomor++;
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'id': 300 + nomor, ...body}),
          201,
        );
      });

      final layanan = LayananSinkronisasi(
        repo: repo,
        api: OrderApi(client: mockClient),
        orderCache: cache,
      );

      expect(await layanan.hitungYangTertunda(), 2);
      final totalBerhasil = await layanan.kirimYangTertunda();
      expect(await layanan.hitungYangTertunda(), 0);

      expect(totalBerhasil, 2);
      expect(layanan.pesanGagalTerakhir, isNull);
      expect(await repo.hitungBelumTersinkron(), 0);
      expect(await cache.hitungOrderTertunda(), 0);

      final tersimpanServer = await cache.ambilSemua();
      expect(tersimpanServer.length, 1);
      expect(tersimpanServer.first.id, 302);
      expect(tersimpanServer.first.judul, 'Order Offline Siap Sync');
    });

    test('LayananSinkronisasi.kirimOrderTertunda berhenti (break) saat GagalApi agar sisa antrean aman', () async {
      final cache = OrderCache.denganDatabase(db);
      await cache.tambahOrderTertunda(
        Order(
          idPelanggan: 1,
          judul: 'Order Offline 1',
          keterangan: 'Pertama',
        ),
        dibuatPada: DateTime(2026, 12, 29, 8, 0),
      );
      await cache.tambahOrderTertunda(
        Order(
          idPelanggan: 2,
          judul: 'Order Offline 2',
          keterangan: 'Kedua',
        ),
        dibuatPada: DateTime(2026, 12, 29, 8, 1),
      );

      var panggilan = 0;
      final mockClient = MockClient((req) async {
        panggilan++;
        if (panggilan == 1) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'id': 401, ...body}), 201);
        }
        throw http.ClientException('Jaringan putus di tengah jalan');
      });

      final layanan = LayananSinkronisasi(
        api: OrderApi(client: mockClient),
        orderCache: cache,
      );

      final berhasil = await layanan.kirimOrderTertunda();

      expect(berhasil, 1);
      expect(layanan.pesanGagalTerakhir, isNotNull);

      final sisa = await cache.ambilOrderTertunda();
      expect(sisa.length, 1);
      expect(sisa.first.order.judul, 'Order Offline 2');
    });
  });

  group('Widget Test StokPage & OrderPage (responsif 390px)', () {
    late Database db;
    late StokRepository repo;
    late OrderCache cache;

    setUp(() async {
      SharedPreferences.setMockInitialValues({'gudang_terakhir': 'GD-BDG'});
      db = await databaseFactoryMemory.openDatabase(
        'test_ui_stok_${DateTime.now().microsecondsSinceEpoch}.db',
      );
      repo = StokRepository.denganDatabase(db);
      cache = OrderCache.denganDatabase(db);
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets('StokPage menampilkan switcher gudang, badge kritis, dan sinkronisasi bekerja', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(
        () => repo.simpan(
          Stok(
            kodeBarang: 'KR-01',
            namaBarang: 'Segel Kontainer',
            kodeGudang: 'GD-BDG',
            jumlah: 4,
            stokMinimum: 10,
            diperbaruiPada: DateTime.now(),
          ),
        ),
      );

      final mockClient = MockClient((req) async {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'id': 501, ...body}), 201);
      });
      final layanan = LayananSinkronisasi(
        repo: repo,
        api: OrderApi(client: mockClient),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: StokPage(
            repo: repo,
            layananSinkronisasi: layanan,
            preferensi: Preferensi(),
          ),
        ),
      );
      await _tungguDanPompa(tester);

      expect(find.text('1 data belum tersinkron'), findsOneWidget);
      expect(find.text('Menipis'), findsOneWidget);
      expect(find.text('Belum tersinkron'), findsOneWidget);

      await tester.tap(find.text('Sinkronkan Sekarang'));
      await _tungguDanPompa(tester);

      expect(find.text('1 data berhasil disinkronkan'), findsOneWidget);
      expect(find.text('Tersinkron'), findsOneWidget);

      // Uji pindah gudang ke GD-JKT tersimpan ke Preferensi
      await tester.tap(find.text('GD-JKT'));
      await _tungguDanPompa(tester);
      final gudangTersimpan = await tester.runAsync(
        () => Preferensi().ambilGudangTerakhir(),
      );
      expect(gudangTersimpan, 'GD-JKT');
      expect(find.text('Stok Gudang GD-JKT'), findsOneWidget);
    });

    testWidgets('OrderPage order offline masuk antrean, aman saat refresh, dan terkirim ulang saat online', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var online = false;
      final dinamisClient = MockClient((req) async {
        if (!online) {
          throw http.ClientException('Offline');
        }
        if (req.method == 'GET') {
          return http.Response(
            jsonEncode([
              {
                'id': 1,
                'userId': 5,
                'title': 'Order Server Awal',
                'body': 'Sudah di server',
              },
            ]),
            200,
          );
        }
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'id': 777, ...body}), 201);
      });

      final api = OrderApi(client: dinamisClient);

      await tester.pumpWidget(
        MaterialApp(
          home: OrderPage(api: api, cache: cache),
        ),
      );
      await _tungguDanPompa(tester);

      // 1. Buat order saat offline -> masuk antrean terpisah dengan status Belum terkirim
      await tester.tap(find.text('Catat Offline'));
      await _tungguDanPompa(tester);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'ID Pelanggan'),
        '15',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Judul Order'),
        'Kirim Suku Cadang',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Keterangan'),
        '2 dus ekspres',
      );

      await tester.tap(find.text('Kirim Order'));
      await _tungguDanPompa(tester);

      expect(find.text('Kirim Suku Cadang'), findsOneWidget);
      expect(find.text('Belum terkirim'), findsOneWidget);
      expect(find.text('1 order belum terkirim'), findsOneWidget);
      final antreanAwal = await tester.runAsync(
        () => cache.ambilOrderTertunda(),
      );
      expect(antreanAwal!.length, 1);

      // 2. Koneksi pulih lalu klik refresh sebelum sinkronisasi -> antrean tetap aman!
      online = true;
      await tester.tap(find.byTooltip('Muat Ulang'));
      await _tungguDanPompa(tester);

      expect(find.text('Order Server Awal'), findsOneWidget);
      expect(find.text('Kirim Suku Cadang'), findsOneWidget);
      expect(find.text('Belum terkirim'), findsOneWidget);

      // 3. Klik Kirim Ulang Sekarang -> terkirim ke server & antrean kosong
      await tester.tap(find.text('Kirim Ulang Sekarang'));
      await _tungguDanPompa(tester);

      expect(
        find.text('1 order offline berhasil dikirim ulang'),
        findsOneWidget,
      );
      expect(find.text('Belum terkirim'), findsNothing);
      expect(find.text('Kirim Suku Cadang'), findsOneWidget);
      final antreanAkhir = await tester.runAsync(
        () => cache.hitungOrderTertunda(),
      );
      expect(antreanAkhir, 0);
    });
  });
}
