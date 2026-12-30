# SiLog

SiLog membantu petugas gudang memantau stok, mencatat dan melacak pengiriman, membandingkan tarif antar moda, serta menyinkronkan order yang dibuat saat luring. Beranda merangkum kondisi gudang aktif, status pengiriman, dan antrean sinkronisasi.

## Struktur aplikasi

| Direktori | Tanggung jawab |
| --- | --- |
| `lib/model` | Entitas dan aturan bisnis barang, stok, gudang, pelanggan, serta pengiriman |
| `lib/layanan` | Perhitungan tarif dan estimasi, pilihan moda, serta sinkronisasi stok dan order |
| `lib/data` | Repositori lokal, cache, preferensi, akses API dan lokasi perangkat |
| `lib/tampilan` | Halaman, navigasi, formulir dan interaksi pengguna |
| `lib/widget` | Komponen tampilan yang dipakai ulang, seperti kartu resi dan linimasa status |

Halaman menggunakan layanan dan repositori untuk membaca atau mengubah data. Model, layanan, dan lapisan data tidak mengimpor halaman maupun widget aplikasi.

## Pembagian fitur

| Anggota | Kode fitur |
| --- | --- |
| Farhan | KF-01, KF-05 |
| Samuel | KF-02, KF-06 |
| Haikal | KF-03, KF-07 |
| Dika | KF-04, KF-08 |

## Menjalankan aplikasi

Gunakan Flutter dengan Dart 3.12.2 atau versi 3.x yang lebih baru. Versi yang diuji adalah Flutter 3.44.9 dan Dart 3.12.2. Jalankan perintah berikut dari direktori utama proyek dengan Chrome terpasang.

```sh
flutter pub get
flutter run -d chrome --dart-define=API_BASE=https://jsonplaceholder.typicode.com
```

Jika menggunakan Chromium di Linux, jalankan `export CHROME_EXECUTABLE="$(command -v chromium)"` sebelum memulai Flutter.

## Build rilis

Untuk web, jalankan perintah berikut lalu sajikan direktori `build/web` melalui server HTTP.

```sh
flutter build web --release --dart-define=API_BASE=https://jsonplaceholder.typicode.com
python3 -m http.server 7357 --bind 127.0.0.1 --directory build/web
```

Buka [SiLog lokal](http://127.0.0.1:7357/) di browser pada mesin yang menjalankan server.

Untuk APK arm64, siapkan Android SDK dan JDK yang kompatibel dengan Gradle. Pertahankan `kotlin.incremental=false` di `android/gradle.properties` untuk menonaktifkan kompilasi Kotlin inkremental.

```sh
flutter build apk --release --target-platform android-arm64 --dart-define=API_BASE=https://jsonplaceholder.typicode.com
```

APK tersedia di `build/app/outputs/flutter-apk/app-release.apk` setelah build berhasil.

## Batasan yang diketahui

- Riwayat checkpoint `Terlacak` hanya tersimpan di memori selama sesi berjalan.
- `OrderApi` menggunakan JSONPlaceholder. Respons sukses dari API simulasi ini tidak menjamin perubahan tersimpan di server.
- Pada mode debug web, `sembast_web` dapat menampilkan peringatan `JdbNotificationRevision`. Persistensi lokal tetap berjalan normal pada pengujian sebelumnya.

## Hasil verifikasi

| Pemeriksaan | Hasil |
| --- | --- |
| `flutter analyze` | `No issues found!` |
| `flutter test` | 75 dari 75 tes lulus, termasuk 74 tes fitur dan satu smoke test Beranda |
| QA Chrome, 30 Desember 2026 | QA awal menemukan konflik tag Hero. Setelah perbaikan, uji ulang di Chromium pada ukuran 390 × 844 berhasil membuka Beranda → Pengiriman → Stok → Tambah Stok Barang tanpa galat navigasi. |
| Web rilis | Berhasil dibuat di `build/web` dengan API JSONPlaceholder |
| Android | Build APK belum diuji karena Android SDK tidak tersedia di mesin uji. Kamera QR dan GPS fisik juga belum diuji. |
