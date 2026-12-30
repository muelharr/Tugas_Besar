import 'package:geolocator/geolocator.dart';

class LokasiDitolak implements Exception {
  final String pesan;
  LokasiDitolak(this.pesan);
  @override
  String toString() => pesan;
}

class LayananLokasi {
  Future<Position> posisiSekarang() async {
    final aktif = await Geolocator.isLocationServiceEnabled();
    if (!aktif) {
      throw LokasiDitolak('Layanan lokasi pada perangkat belum diaktifkan.');
    }

    var izin = await Geolocator.checkPermission();
    if (izin == LocationPermission.denied) {
      izin = await Geolocator.requestPermission();
    }

    if (izin == LocationPermission.denied) {
      throw LokasiDitolak(
        'Izin lokasi ditolak. Fitur pelacakan tidak dapat digunakan.',
      );
    }
    if (izin == LocationPermission.deniedForever) {
      throw LokasiDitolak(
        'Izin lokasi ditolak permanen. Aktifkan kembali melalui pengaturan perangkat.',
      );
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  Stream<Position> pantauPosisi() => Geolocator.getPositionStream(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 25, // perbarui setiap perpindahan 25 meter
    ),
  );

  double jarakMeter(double lat1, double lon1, double lat2, double lon2) =>
      Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
}
