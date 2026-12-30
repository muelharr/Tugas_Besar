import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:silog_app/data/layanan_lokasi.dart';
import 'package:silog_app/data/pengiriman_repository.dart';
import 'package:silog_app/model/barang.dart';
import 'package:silog_app/model/gudang.dart';
import 'package:silog_app/model/pelanggan.dart';
import 'package:silog_app/model/pengiriman.dart';
import 'package:silog_app/tampilan/daftar_pengiriman_page.dart';
import 'package:silog_app/tampilan/detail_pengiriman_page.dart';
import 'package:silog_app/tampilan/form_pengiriman_page.dart';

class _RepoGagal extends PengirimanRepository {
  _RepoGagal(super.db) : super.denganDatabase();

  @override
  Future<void> isiDataAwalJikaKosong() async {
    throw Exception('Koneksi database gagal');
  }
}

class _LokasiGagal extends LayananLokasi {
  @override
  Future<Position> posisiSekarang() async {
    throw LokasiDitolak('Izin lokasi ditolak di browser.');
  }
}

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
  late Database db;
  late PengirimanRepository repo;

  setUp(() async {
    db = await databaseFactoryMemory.openDatabase(
      'test_l3_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    repo = PengirimanRepository.denganDatabase(db);
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'DaftarPengirimanPage memuat data awal dan tidak menampilkan ikon AppBar lama',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: DaftarPengirimanPage(repository: repo)),
      );

      // Kondisi memuat
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await _tungguDanPompa(tester);

      // Kondisi normal: 3 data contoh terisi oleh isiDataAwalJikaKosong
      expect(find.text('SLG-2026-0001'), findsOneWidget);
      expect(find.text('SLG-2026-0002'), findsOneWidget);
      expect(find.text('SLG-2026-0003'), findsOneWidget);

      // Ikon AppBar lama sudah dihapus
      expect(find.byIcon(Icons.qr_code_scanner), findsNothing);
      expect(find.byIcon(Icons.map_outlined), findsNothing);
      expect(find.byIcon(Icons.cloud_outlined), findsNothing);
      expect(find.byIcon(Icons.inventory_2_outlined), findsNothing);
    },
  );

  testWidgets(
    'DaftarPengirimanPage menampilkan kondisi kosong dengan tombol Buat Pengiriman Pertama',
    (tester) async {
      final satuItem = Pengiriman(
        resi: 'SLG-2026-0077',
        asal: Gudang(
          kode: 'GD-BDG',
          nama: 'Gudang Utama Bandung',
          kota: 'Bandung',
        ),
        kotaTujuan: 'Surabaya',
        barang: Barang(kode: 'B-01', nama: 'Kardus', hargaSatuan: 100000),
        jumlah: 1,
        tanggalKirim: DateTime(2026, 9, 10),
        status: 'Menunggu Pickup',
      );
      await tester.runAsync(() => repo.simpan(satuItem));

      await tester.pumpWidget(
        MaterialApp(home: DaftarPengirimanPage(repository: repo)),
      );
      await _tungguDanPompa(tester);

      expect(find.text('SLG-2026-0077'), findsOneWidget);
      await tester.tap(find.text('SLG-2026-0077'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byTooltip('Hapus Pengiriman'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await _tungguDanPompa(tester);

      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Icon &&
              w.icon == Icons.local_shipping_outlined &&
              w.size == 56,
        ),
        findsOneWidget,
      );
      expect(find.text('Belum ada data pengiriman'), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, 'Buat Pengiriman Pertama'),
        findsOneWidget,
      );
    },
  );

  testWidgets('DaftarPengirimanPage menampilkan kondisi gagal saat repo error', (
    tester,
  ) async {
    final repoGagal = _RepoGagal(db);

    await tester.pumpWidget(
      MaterialApp(home: DaftarPengirimanPage(repository: repoGagal)),
    );
    await _tungguDanPompa(tester);

    expect(find.textContaining('Gagal memuat data pengiriman'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Coba Lagi'), findsOneWidget);
  });

  testWidgets('FormPengirimanPage menyimpan pengiriman baru ke repository', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FormPengirimanPage(daftarResiAda: const [], repository: repo),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nomor Resi'),
      'SLG-2026-0099',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama Barang'),
      'Monitor 24 Inch',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Berat Barang (kg)'),
      '3.5',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Harga Satuan (Rp)'),
      '1500000',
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
      'Siti Aminah',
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
      'Jl. Diponegoro No. 45, Surabaya',
    );

    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, 'Simpan Pengiriman'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Pengiriman'));
    await _tungguDanPompa(tester);

    final tersimpan = await tester.runAsync(() => repo.ambilSemua());
    expect(tersimpan, isNotNull);
    expect(tersimpan!.length, 1);
    expect(tersimpan.first.resi, 'SLG-2026-0099');
    expect(tersimpan.first.barang.nama, 'Monitor 24 Inch');
    expect(tersimpan.first.pelanggan?.nama, 'Siti Aminah');
    expect(tersimpan.first.pelanggan?.telepon, '081234567890');
    expect(
      tersimpan.first.pelanggan?.alamat,
      'Jl. Diponegoro No. 45, Surabaya',
    );
  });

  testWidgets(
    'FormPengirimanPage memvalidasi field penerima wajib dan nomor telepon minimal 10 digit',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: FormPengirimanPage(daftarResiAda: const [], repository: repo),
        ),
      );

      await tester.scrollUntilVisible(
        find.widgetWithText(FilledButton, 'Simpan Pengiriman'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Simpan Pengiriman'));
      await tester.pump(const Duration(milliseconds: 200));

      await tester.scrollUntilVisible(
        find.text('Nama penerima wajib diisi'),
        -150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Nama penerima wajib diisi'), findsOneWidget);
      expect(find.text('Nomor telepon wajib diisi'), findsOneWidget);
      expect(find.text('Alamat lengkap wajib diisi'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nomor Telepon'),
        '08123',
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Nomor telepon minimal 10 digit angka'), findsOneWidget);

      final tersimpan = await tester.runAsync(() => repo.ambilSemua());
      expect(tersimpan, isEmpty);
    },
  );

  testWidgets(
    'DetailPengirimanPage menampilkan kartu penerima dan aman untuk data lama tanpa pelanggan',
    (tester) async {
      const alamatPanjang =
          'Jl. Soekarno Hatta No. 999 Blok C2, Kecamatan Buah Batu, Bandung';
      final denganPelanggan = Pengiriman(
        resi: 'SLG-2026-0055',
        asal: Gudang(kode: 'GD-BDG', nama: 'Gudang Utama Bandung', kota: 'Bandung'),
        kotaTujuan: 'Surabaya',
        barang: Barang(kode: 'B-01', nama: 'Kardus', hargaSatuan: 100000),
        jumlah: 1,
        tanggalKirim: DateTime(2026, 9, 10),
        pelanggan: Pelanggan(
          kode: 'PLG-1',
          nama: 'Budi Santoso',
          telepon: '081234567890',
          alamat: alamatPanjang,
        ),
        status: 'Menunggu Pickup',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: DetailPengirimanPage(
            pengiriman: denganPelanggan,
            repository: repo,
          ),
        ),
      );

      expect(find.text('DATA PENERIMA'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('081234567890'), findsOneWidget);
      expect(
        find.text('${alamatPanjang.substring(0, 37)}...'),
        findsOneWidget,
      );

      final tanpaPelanggan = Pengiriman(
        resi: 'SLG-2026-0056',
        asal: Gudang(kode: 'GD-BDG', nama: 'Gudang Utama Bandung', kota: 'Bandung'),
        kotaTujuan: 'Surabaya',
        barang: Barang(kode: 'B-01', nama: 'Kardus', hargaSatuan: 100000),
        jumlah: 1,
        tanggalKirim: DateTime(2026, 9, 10),
        status: 'Menunggu Pickup',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: DetailPengirimanPage(
            pengiriman: tanpaPelanggan,
            repository: repo,
          ),
        ),
      );

      expect(find.text('DATA PENERIMA'), findsOneWidget);
      expect(find.text('Data penerima belum tersedia'), findsOneWidget);
    },
  );

  testWidgets('DetailPengirimanPage menyimpan perubahan status ke repository', (
    tester,
  ) async {
    final pengiriman = Pengiriman(
      resi: 'SLG-2026-0088',
      asal: Gudang(kode: 'GD-BDG', nama: 'Gudang Utama Bandung', kota: 'Bandung'),
      kotaTujuan: 'Surabaya',
      barang: Barang(kode: 'B-01', nama: 'Kardus', hargaSatuan: 100000),
      jumlah: 1,
      tanggalKirim: DateTime(2026, 9, 10),
      status: 'Menunggu Pickup',
    );
    await tester.runAsync(() => repo.simpan(pengiriman));

    await tester.pumpWidget(
      MaterialApp(
        home: DetailPengirimanPage(pengiriman: pengiriman, repository: repo),
      ),
    );

    await tester.ensureVisible(find.text('UBAH KE DALAM PERJALANAN'));
    expect(find.text('TANDAI DITERIMA & CATAT LOKASI'), findsNothing);
    await tester.tap(find.text('UBAH KE DALAM PERJALANAN'));
    await _tungguDanPompa(tester);

    var hasil = await tester.runAsync(() => repo.ambilSemua());
    expect(hasil, isNotNull);
    expect(hasil!.first.status, 'Dalam Perjalanan');

    await tester.ensureVisible(find.text('UBAH KE TIBA DI KOTA TUJUAN'));
    expect(find.text('TANDAI DITERIMA & CATAT LOKASI'), findsNothing);
    await tester.tap(find.text('UBAH KE TIBA DI KOTA TUJUAN'));
    await _tungguDanPompa(tester);

    hasil = await tester.runAsync(() => repo.ambilSemua());
    expect(hasil!.first.status, 'Tiba di Kota Tujuan');
    expect(find.text('TANDAI DITERIMA & CATAT LOKASI'), findsOneWidget);
  });

  testWidgets(
    'DaftarPengirimanPage menyaring berdasarkan pencarian dan ChoiceChip status',
    (tester) async {
      final p1 = Pengiriman(
        resi: 'SLG-2026-1001',
        asal: Gudang(kode: 'GD-BDG', nama: 'Gudang Bandung', kota: 'Bandung'),
        kotaTujuan: 'Surabaya',
        barang: Barang(kode: 'B-1', nama: 'Laptop Pro', hargaSatuan: 5000000),
        jumlah: 1,
        tanggalKirim: DateTime(2026, 10, 1),
        pelanggan: Pelanggan(
          kode: 'PLG-1',
          nama: 'Andi Wijaya',
          telepon: '081234567890',
          alamat: 'Jl. Merdeka No. 1',
        ),
        status: 'Tiba di Kota Tujuan',
      );
      final p2 = Pengiriman(
        resi: 'SLG-2026-1002',
        asal: Gudang(kode: 'GD-BDG', nama: 'Gudang Bandung', kota: 'Bandung'),
        kotaTujuan: 'Medan',
        barang: Barang(kode: 'B-2', nama: 'Printer Laser', hargaSatuan: 2000000),
        jumlah: 1,
        tanggalKirim: DateTime(2026, 10, 2),
        pelanggan: Pelanggan(
          kode: 'PLG-2',
          nama: 'Rina Kusuma',
          telepon: '089876543210',
          alamat: 'Jl. Asia Afrika No. 2',
        ),
        status: 'Dalam Perjalanan',
      );

      await tester.runAsync(() async {
        await repo.simpan(p1);
        await repo.simpan(p2);
      });

      await tester.pumpWidget(
        MaterialApp(home: DaftarPengirimanPage(repository: repo)),
      );
      await _tungguDanPompa(tester);

      expect(find.text('SLG-2026-1001'), findsOneWidget);
      expect(find.text('SLG-2026-1002'), findsOneWidget);

      // Cari berdasarkan nama barang
      await tester.enterText(find.byType(TextField), 'Laptop');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('SLG-2026-1001'), findsOneWidget);
      expect(find.text('SLG-2026-1002'), findsNothing);

      // Cari berdasarkan nama penerima
      await tester.enterText(find.byType(TextField), 'Rina');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('SLG-2026-1001'), findsNothing);
      expect(find.text('SLG-2026-1002'), findsOneWidget);

      // Hapus pencarian, lalu filter ChoiceChip 'Tiba di Kota Tujuan'
      await tester.enterText(find.byType(TextField), '');
      await tester.pump(const Duration(milliseconds: 100));
      final chipTiba = find.widgetWithText(ChoiceChip, 'Tiba di Kota Tujuan');
      await tester.ensureVisible(chipTiba);
      await tester.tap(chipTiba);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('SLG-2026-1001'), findsOneWidget);
      expect(find.text('SLG-2026-1002'), findsNothing);
    },
  );

  testWidgets(
    'DetailPengirimanPage tetap bisa menandai Diterima saat lokasi GPS gagal',
    (tester) async {
      final item = Pengiriman(
        resi: 'SLG-2026-2001',
        asal: Gudang(kode: 'GD-BDG', nama: 'Gudang Bandung', kota: 'Bandung'),
        kotaTujuan: 'Surabaya',
        barang: Barang(kode: 'B-1', nama: 'Paket Uji', hargaSatuan: 150000),
        jumlah: 2,
        tanggalKirim: DateTime(2026, 10, 5),
        status: 'Tiba di Kota Tujuan',
      );
      await tester.runAsync(() => repo.simpan(item));

      await tester.pumpWidget(
        MaterialApp(
          home: DetailPengirimanPage(
            pengiriman: item,
            repository: repo,
            layananLokasi: _LokasiGagal(),
          ),
        ),
      );
      await _tungguDanPompa(tester);

      final tombolDiterima = find.text('TANDAI DITERIMA & CATAT LOKASI');
      await tester.ensureVisible(tombolDiterima);
      await tester.tap(tombolDiterima);
      await _tungguDanPompa(tester);

      expect(find.text('Lokasi GPS Tidak Tersedia'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Tandai Diterima'));
      await _tungguDanPompa(tester);

      expect(item.status, 'Diterima');
      final tersimpan = await tester.runAsync(() => repo.ambilSemua());
      expect(tersimpan!.first.status, 'Diterima');
    },
  );

  testWidgets(
    'DetailPengirimanPage menampilkan TimelineStatusPengiriman dan KartuResiDialog',
    (tester) async {
      final item = Pengiriman(
        resi: 'SLG-2026-3001',
        asal: Gudang(
          kode: 'GD-BDG',
          nama: 'Gudang Utama Bandung',
          kota: 'Bandung',
        ),
        kotaTujuan: 'Makassar',
        barang: Barang(kode: 'B-9', nama: 'Sepatu Lari', hargaSatuan: 450000),
        jumlah: 2,
        tanggalKirim: DateTime(2026, 10, 6, 9, 30),
        pelanggan: Pelanggan(
          kode: 'PLG-9',
          nama: 'Siti Aminah',
          telepon: '081234567899',
          alamat: 'Jl. Pettarani No. 12, Makassar',
        ),
        status: 'Dalam Perjalanan',
        kodeModa: 'TRUK-EXP',
        estimasiHari: 3,
        ongkosKirim: 325000,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: DetailPengirimanPage(pengiriman: item, repository: repo),
        ),
      );
      await _tungguDanPompa(tester);

      // Moda dan ongkos kirim tampil di detail pengiriman
      expect(find.text('TRUK-EXP'), findsOneWidget);
      expect(find.text('9 Oktober 2026'), findsOneWidget);
      expect(find.text('Rp325.000'), findsOneWidget);

      // Timeline 4 tahap tampil dengan indikator Aktif pada status saat ini
      expect(find.text('PROGRES STATUS PENGIRIMAN'), findsOneWidget);
      expect(find.text('Menunggu Pickup'), findsOneWidget);
      expect(find.text('Tiba di Kota Tujuan'), findsOneWidget);
      expect(find.text('Diterima'), findsOneWidget);
      expect(find.text('Aktif'), findsOneWidget);

      // Buka Kartu Resi Dialog
      final tombolKartuResi = find.text('KARTU RESI');
      await tester.ensureVisible(tombolKartuResi);
      await tester.tap(tombolKartuResi);
      await _tungguDanPompa(tester);

      expect(find.text('KARTU RESI DIGITAL'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('SLG-2026-3001;Sepatu Lari'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Gudang Utama Bandung'),
        ),
        findsOneWidget,
      );
      expect(find.text('Bandung → Makassar'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Rp900.000'),
        ),
        findsOneWidget,
      );

      final tombolTutup = find.widgetWithText(FilledButton, 'Tutup');
      await tester.ensureVisible(tombolTutup);
      await tester.tap(tombolTutup);
      await _tungguDanPompa(tester);
      expect(find.text('KARTU RESI DIGITAL'), findsNothing);
    },
  );
}
