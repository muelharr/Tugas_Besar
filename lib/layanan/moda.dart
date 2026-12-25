import 'layanan_pengiriman.dart';

class PengirimanTruk extends LayananPengiriman with Terlacak {
  final bool ekspres;

  PengirimanTruk({
    required super.kodeLayanan,
    required super.jarakKm,
    required super.beratKg,
    this.ekspres = false,
  });

  @override
  double hitungTarif() {
    const tarifDasarPerKm = 4500;
    const tarifPerKg = 1200;
    final tarif = (jarakKm * tarifDasarPerKm) + (beratKg * tarifPerKg);
    return ekspres ? tarif * 1.5 : tarif;
  }

  @override
  int estimasiHari() {
    final hari = (jarakKm / 450).ceil();
    return ekspres ? (hari / 2).ceil() : hari;
  }
}

class PengirimanKeretaApi extends LayananPengiriman with Terlacak {
  final String stasiunAsal;
  final String stasiunTujuan;

  PengirimanKeretaApi({
    required super.kodeLayanan,
    required super.jarakKm,
    required super.beratKg,
    required this.stasiunAsal,
    required this.stasiunTujuan,
  });

  @override
  double hitungTarif() {
    const tarifPerKmKg = 95;
    const biayaBongkarMuat = 250000;
    return (jarakKm * beratKg * tarifPerKmKg / 100) + biayaBongkarMuat;
  }

  @override
  int estimasiHari() => (jarakKm / 700).ceil() + 1;

  @override
  String ringkasan() => '${super.ringkasan()} | $stasiunAsal-$stasiunTujuan';
}

class PengirimanKapal extends LayananPengiriman with Terlacak, Terasuransi {
  final double volumeM3;
  final bool petiKemas;

  PengirimanKapal({
    required super.kodeLayanan,
    required super.jarakKm,
    required super.beratKg,
    required this.volumeM3,
    this.petiKemas = true,
  });

  @override
  double hitungTarif() {
    const tarifPerM3 = 850000;
    const biayaPelabuhan = 1750000;
    final tarif = (volumeM3 * tarifPerM3) + biayaPelabuhan;
    return petiKemas ? tarif : tarif * 1.2;
  }

  @override
  int estimasiHari() => (jarakKm / 320).ceil() + 3;
}

class PengirimanUdara extends LayananPengiriman with Terlacak, Terasuransi {
  final String bandara;
  final double volumeM3;

  PengirimanUdara({
    required super.kodeLayanan,
    required super.jarakKm,
    required super.beratKg,
    required this.bandara,
    this.volumeM3 = 0.5,
  });

  double get beratVolumetrik => volumeM3 * 167;

  double get beratTertagih =>
      beratKg > beratVolumetrik ? beratKg : beratVolumetrik;

  @override
  double hitungTarif() {
    const tarifDasarPerKm = 6500;
    const tarifPerKg = 4000;
    const biayaBandara = 650000;

    return (jarakKm * tarifDasarPerKm) + (beratTertagih * tarifPerKg) + biayaBandara;
  }

  @override
  int estimasiHari() => (jarakKm / 1500).ceil();
}

class RuteDefault {
  final String kota;
  final double jarakKm;
  final String stasiunTujuan;
  final String bandara;

  const RuteDefault({
    required this.kota,
    required this.jarakKm,
    required this.stasiunTujuan,
    required this.bandara,
  });
}

const List<RuteDefault> daftarRuteDefault = [
  RuteDefault(
    kota: 'Surabaya',
    jarakKm: 780,
    stasiunTujuan: 'Pasar Turi',
    bandara: 'Bandara Juanda (SUB)',
  ),
  RuteDefault(
    kota: 'Makassar',
    jarakKm: 1450,
    stasiunTujuan: 'Kargo Pelabuhan',
    bandara: 'Bandara Hasanuddin (UPG)',
  ),
  RuteDefault(
    kota: 'Medan',
    jarakKm: 1850,
    stasiunTujuan: 'Belawan Cargo',
    bandara: 'Bandara Kualanamu (KNO)',
  ),
  RuteDefault(
    kota: 'Denpasar',
    jarakKm: 1050,
    stasiunTujuan: 'Gilimanuk Cargo',
    bandara: 'Bandara Ngurah Rai (DPS)',
  ),
  RuteDefault(
    kota: 'Jayapura',
    jarakKm: 3600,
    stasiunTujuan: 'Pelabuhan Jayapura',
    bandara: 'Bandara Sentani (DJJ)',
  ),
];

RuteDefault cariRuteDefault(String kota) {
  for (final rute in daftarRuteDefault) {
    if (rute.kota == kota) return rute;
  }
  return daftarRuteDefault.first;
}

List<LayananPengiriman> bangunDaftarModa({
  required double jarakKm,
  required double beratKg,
  required double volumeM3,
  required RuteDefault rute,
  bool trukEkspres = false,
  bool kapalPetiKemas = true,
}) => [
  PengirimanTruk(
    kodeLayanan: trukEkspres ? 'TRK-EXP' : 'TRK-REG',
    jarakKm: jarakKm,
    beratKg: beratKg,
    ekspres: trukEkspres,
  ),
  PengirimanKeretaApi(
    kodeLayanan: 'KA-CARGO',
    jarakKm: jarakKm,
    beratKg: beratKg,
    stasiunAsal: 'Kiaracondong',
    stasiunTujuan: rute.stasiunTujuan,
  ),
  PengirimanKapal(
    kodeLayanan: kapalPetiKemas ? 'KPL-PETI' : 'KPL-NON',
    jarakKm: jarakKm,
    beratKg: beratKg,
    volumeM3: volumeM3,
    petiKemas: kapalPetiKemas,
  ),
  PengirimanUdara(
    kodeLayanan: 'UDR-KRG',
    jarakKm: jarakKm,
    beratKg: beratKg,
    bandara: rute.bandara,
    volumeM3: volumeM3,
  ),
];