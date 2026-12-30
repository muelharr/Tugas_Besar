import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/order_api.dart';
import '../data/order_cache.dart';
import '../layanan/layanan_sinkronisasi.dart';
import '../model/order.dart';

class OrderPage extends StatefulWidget {
  final OrderApi? api;
  final OrderCache? cache;
  final LayananSinkronisasi? layananSinkronisasi;

  const OrderPage({
    super.key,
    this.api,
    this.cache,
    this.layananSinkronisasi,
  });

  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  late final OrderApi _api;
  late final bool _kelolaApiSendiri;
  late final OrderCache _cache;
  late final LayananSinkronisasi _layananSinkron;
  final _cariC = TextEditingController();

  List<Order> _daftarServer = [];
  List<OrderTertunda> _antreanTertunda = [];
  bool _memuat = true;
  bool _sedangKirim = false;
  bool _sedangSinkron = false;
  String? _pesanError;
  String? _pesanPeringatan;
  String _kataKunci = '';

  @override
  void initState() {
    super.initState();
    _kelolaApiSendiri = widget.api == null;
    _api = widget.api ?? OrderApi();
    _cache = widget.cache ?? OrderCache.instance;
    _layananSinkron =
        widget.layananSinkronisasi ??
        LayananSinkronisasi(api: _api, orderCache: _cache);
    _muatUlang();
  }

  @override
  void dispose() {
    _cariC.dispose();
    if (_kelolaApiSendiri) {
      _api.tutup();
    }
    super.dispose();
  }

  Future<void> _muatUlang() async {
    setState(() {
      _memuat = true;
      _pesanError = null;
    });

    try {
      final daring = await _api.ambilDaftar();
      await _cache.simpanSemua(daring);
      final tertunda = await _cache.ambilOrderTertunda();
      if (!mounted) return;
      setState(() {
        _daftarServer = daring;
        _antreanTertunda = tertunda.reversed.toList();
        _pesanPeringatan = null;
        _memuat = false;
      });
    } on GagalApi catch (e) {
      final lokal = await _cache.ambilSemua();
      final tertunda = await _cache.ambilOrderTertunda();
      if (!mounted) return;
      if (lokal.isNotEmpty || tertunda.isNotEmpty) {
        setState(() {
          _daftarServer = lokal;
          _antreanTertunda = tertunda.reversed.toList();
          _pesanPeringatan = 'Menampilkan data cadangan lokal. ${e.pesan}';
          _memuat = false;
        });
      } else {
        setState(() {
          _daftarServer = [];
          _antreanTertunda = [];
          _pesanError = e.pesan;
          _memuat = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _daftarServer = [];
        _antreanTertunda = [];
        _pesanError = 'Terjadi kesalahan saat memuat order: $e';
        _memuat = false;
      });
    }
  }

  Future<void> _sinkronkanOrderTertunda() async {
    if (_sedangSinkron || _antreanTertunda.isEmpty) return;

    setState(() => _sedangSinkron = true);
    try {
      final idLama = _daftarServer.map((e) => e.id).toSet();
      final berhasil = await _layananSinkron.kirimOrderTertunda();
      final sisaAntrean = await _cache.ambilOrderTertunda();
      final cacheServer = await _cache.ambilSemua();
      if (!mounted) return;

      final baruTerkirim = cacheServer
          .where((o) => !idLama.contains(o.id))
          .toList()
          .reversed
          .toList();
      final daftarLama = cacheServer
          .where((o) => idLama.contains(o.id))
          .toList();

      setState(() {
        _antreanTertunda = sisaAntrean.reversed.toList();
        if (cacheServer.isNotEmpty) {
          _daftarServer = [...baruTerkirim, ...daftarLama];
        }
        if (berhasil > 0 && sisaAntrean.isEmpty) {
          _pesanPeringatan = null;
        }
      });

      final pesanGagal = _layananSinkron.pesanGagalTerakhir;
      final String pesan;
      if (berhasil > 0 && sisaAntrean.isEmpty) {
        pesan = '$berhasil order offline berhasil dikirim ulang';
      } else if (berhasil > 0 && sisaAntrean.isNotEmpty) {
        pesan =
            '$berhasil order terkirim, ${sisaAntrean.length} masih tertunda (${pesanGagal ?? 'koneksi terputus'})';
      } else {
        pesan =
            'Gagal mengirim ulang order: ${pesanGagal ?? 'periksa koneksi internet Anda'}. Antrean tetap aman di lokal.';
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(pesan)));
    } finally {
      if (mounted) {
        setState(() => _sedangSinkron = false);
      }
    }
  }

  Future<void> _bukaFormOrder() async {
    final orderBaru = await showDialog<Order>(
      context: context,
      builder: (_) => const _DialogFormOrder(),
    );

    if (orderBaru == null || !mounted) return;

    await _kirimOrderNyata(orderBaru);
  }

  Future<void> _kirimOrderNyata(Order orderBaru) async {
    setState(() => _sedangKirim = true);
    try {
      final hasil = await _api.kirimOrder(orderBaru);
      await _cache.tambahOrder(hasil);
      if (!mounted) return;
      setState(() {
        _daftarServer = [hasil, ..._daftarServer];
        _pesanError = null;
        _sedangKirim = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Order "${hasil.judul}" berhasil dikirim (ID #${hasil.id})',
          ),
        ),
      );
    } on GagalApi catch (e) {
      await _cache.tambahOrderTertunda(orderBaru);
      final semuaTertunda = await _cache.ambilOrderTertunda();
      final cacheLokal = await _cache.ambilSemua();
      if (!mounted) return;
      setState(() {
        _antreanTertunda = semuaTertunda.reversed.toList();
        if (_daftarServer.isEmpty && cacheLokal.isNotEmpty) {
          _daftarServer = cacheLokal;
        }
        _pesanError = null;
        _pesanPeringatan =
            'Perangkat offline. Order baru masuk antrean lokal untuk dikirim ulang saat koneksi pulih.';
        _sedangKirim = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal kirim (${e.pesan}). Order masuk antrean lokal (belum terkirim).',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _sedangKirim = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Terjadi kesalahan: $e')),
      );
    }
  }

  Future<void> _perbaruiOrderTertunda(OrderTertunda item) async {
    final diperbarui = await showDialog<Order>(
      context: context,
      builder: (_) => _DialogPerbaruiOrder(order: item.order),
    );

    if (diperbarui == null || !mounted) return;

    await _cache.perbaruiOrderTertunda(item.idLokal, diperbarui);
    final antreanBaru = await _cache.ambilOrderTertunda();
    if (!mounted) return;
    setState(() {
      _antreanTertunda = antreanBaru.reversed.toList();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Order dalam antrean lokal diperbarui')),
    );
  }

  Future<void> _hapusOrderTertunda(OrderTertunda item) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus Order Tertunda'),
        content: Text(
          'Hapus "${item.order.judul}" dari antrean lokal yang belum terkirim?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (ya != true) return;

    await _cache.hapusOrderTertunda(item.idLokal);
    final antreanBaru = await _cache.ambilOrderTertunda();
    if (!mounted) return;
    setState(() {
      _antreanTertunda = antreanBaru.reversed.toList();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Order tertunda dihapus dari antrean')),
    );
  }

  Future<void> _perbaruiOrder(Order order) async {
    final diperbarui = await showDialog<Order>(
      context: context,
      builder: (_) => _DialogPerbaruiOrder(order: order),
    );

    if (diperbarui == null || !mounted) return;

    try {
      final hasil = await _api.perbaruiOrder(diperbarui);
      if (!mounted) return;
      setState(() {
        _daftarServer = _daftarServer
            .map((item) => item.id == order.id ? hasil : item)
            .toList();
      });
      await _cache.simpanSemua(_daftarServer);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order #${hasil.id} berhasil diperbarui')),
      );
    } on GagalApi catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memperbarui: ${e.pesan}')),
      );
    }
  }

  Future<void> _hapusOrder(Order order) async {
    if (order.id == null) return;

    final ya = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus Order'),
        content: Text('Hapus order #${order.id} (${order.judul})?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (ya != true) return;

    try {
      await _api.hapusOrder(order.id!);
      if (!mounted) return;
      setState(() {
        _daftarServer = _daftarServer
            .where((item) => item.id != order.id)
            .toList();
      });
      await _cache.simpanSemua(_daftarServer);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order #${order.id} berhasil dihapus')),
      );
    } on GagalApi catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghapus: ${e.pesan}')),
      );
    }
  }

  bool _cocokPencarian(Order o) {
    if (_kataKunci.isEmpty) return true;
    return o.judul.toLowerCase().contains(_kataKunci) ||
        o.keterangan.toLowerCase().contains(_kataKunci) ||
        '${o.idPelanggan}'.contains(_kataKunci);
  }

  Widget _bangunBannerAntrean(BuildContext context) {
    if (_antreanTertunda.isEmpty) return const SizedBox.shrink();

    final gelap = Theme.of(context).brightness == Brightness.dark;
    final warnaLatar = gelap
        ? const Color(0xFF451A03)
        : const Color(0xFFFEF3C7);
    final warnaBorder = gelap
        ? const Color(0xFFB45309)
        : const Color(0xFFF59E0B);
    final warnaTeks = gelap
        ? const Color(0xFFFDE68A)
        : const Color(0xFF92400E);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: warnaLatar,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: warnaBorder),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.schedule_send_outlined, color: warnaTeks, size: 20),
                const SizedBox(width: 8),
                Text(
                  '${_antreanTertunda.length} order belum terkirim',
                  style: TextStyle(
                    color: warnaTeks,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            FilledButton.icon(
              onPressed: _sedangSinkron ? null : _sinkronkanOrderTertunda,
              icon: _sedangSinkron
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync, size: 16),
              label: Text(
                _sedangSinkron ? 'Mengirim Ulang...' : 'Kirim Ulang Sekarang',
              ),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badgeBelumTerkirim(BuildContext context) {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    final warnaLatar = gelap
        ? const Color(0xFF451A03)
        : const Color(0xFFFEF3C7);
    final warnaTeks = gelap
        ? const Color(0xFFFBBF24)
        : const Color(0xFFB45309);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: warnaLatar,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_outlined, size: 12, color: warnaTeks),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              'Belum terkirim',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: warnaTeks,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bangunKonten(BuildContext context) {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    final warnaPeringatanLatar = gelap
        ? const Color(0xFF451A03)
        : const Color(0xFFFEF3C7);
    final warnaPeringatanTeks = gelap
        ? const Color(0xFFFDE68A)
        : const Color(0xFF92400E);
    final warnaAvatarTertundaLatar = gelap
        ? const Color(0xFF451A03)
        : const Color(0xFFFEF3C7);
    final warnaAvatarTertundaIkon = gelap
        ? const Color(0xFFFBBF24)
        : const Color(0xFFB45309);

    if (_memuat) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_pesanError != null && _antreanTertunda.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off, size: 56, color: Colors.grey),
              const SizedBox(height: 12),
              Text(_pesanError!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: _muatUlang,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba Lagi'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _sedangKirim ? null : _bukaFormOrder,
                    icon: const Icon(Icons.add),
                    label: const Text('Catat Offline'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (_daftarServer.isEmpty && _antreanTertunda.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.receipt_long_outlined,
                size: 56,
                color: Colors.grey,
              ),
              const SizedBox(height: 12),
              const Text(
                'Belum ada order yang tercatat',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _sedangKirim ? null : _bukaFormOrder,
                icon: const Icon(Icons.add),
                label: const Text('Buat Order Pertama'),
              ),
            ],
          ),
        ),
      );
    }

    final tertundaSaring = _antreanTertunda
        .where((item) => _cocokPencarian(item.order))
        .toList();
    final serverSaring = _daftarServer.where(_cocokPencarian).toList();
    final totalTampil = tertundaSaring.length + serverSaring.length;

    return Column(
      children: [
        _bangunBannerAntrean(context),
        if (_pesanPeringatan != null)
          Container(
            width: double.infinity,
            color: warnaPeringatanLatar,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: warnaPeringatanTeks,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _pesanPeringatan!,
                    style: TextStyle(color: warnaPeringatanTeks, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: totalTampil == 0
              ? const Center(
                  child: Text('Tidak ada order yang cocok dengan pencarian'),
                )
              : RefreshIndicator(
                  onRefresh: _muatUlang,
                  child: ListView.separated(
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: totalTampil,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      if (i < tertundaSaring.length) {
                        final item = tertundaSaring[i];
                        final o = item.order;
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: warnaAvatarTertundaLatar,
                            foregroundColor: warnaAvatarTertundaIkon,
                            child: const Icon(
                              Icons.schedule_send_outlined,
                              size: 18,
                            ),
                          ),
                          title: Text(
                            o.judul,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                o.keterangan,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _badgeBelumTerkirim(context),
                                  Text(
                                    'Pelanggan #${o.idPelanggan}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Perbarui Order Tertunda',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                onPressed: () => _perbaruiOrderTertunda(item),
                              ),
                              IconButton(
                                tooltip: 'Hapus Order Tertunda',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 20,
                                ),
                                onPressed: () => _hapusOrderTertunda(item),
                              ),
                            ],
                          ),
                        );
                      }

                      final o = serverSaring[i - tertundaSaring.length];
                      return ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            '${o.id ?? '?'}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        title: Text(
                          o.judul,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              o.keterangan,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Pelanggan #${o.idPelanggan}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Perbarui Order',
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              onPressed: () => _perbaruiOrder(o),
                            ),
                            IconButton(
                              tooltip: 'Hapus Order',
                              icon: const Icon(Icons.delete_outline, size: 20),
                              onPressed: () => _hapusOrder(o),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Layanan Web'),
        actions: [
          IconButton(
            tooltip: 'Muat Ulang',
            icon: const Icon(Icons.refresh),
            onPressed: _muatUlang,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _cariC,
              decoration: InputDecoration(
                hintText: 'Cari judul, keterangan, atau ID pelanggan...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _kataKunci.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _cariC.clear();
                          setState(() => _kataKunci = '');
                        },
                      ),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) =>
                  setState(() => _kataKunci = v.trim().toLowerCase()),
            ),
          ),
          Expanded(child: _bangunKonten(context)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_order',
        onPressed: _sedangKirim ? null : _bukaFormOrder,
        icon: _sedangKirim
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.cloud_upload_outlined),
        label: Text(_sedangKirim ? 'Mengirim...' : 'Buat Order'),
      ),
    );
  }
}

class _DialogFormOrder extends StatefulWidget {
  const _DialogFormOrder();

  @override
  State<_DialogFormOrder> createState() => _DialogFormOrderState();
}

class _DialogFormOrderState extends State<_DialogFormOrder> {
  final _formKey = GlobalKey<FormState>();
  final _idPelangganC = TextEditingController();
  final _judulC = TextEditingController();
  final _ketC = TextEditingController();

  @override
  void dispose() {
    _idPelangganC.dispose();
    _judulC.dispose();
    _ketC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Buat Order Baru'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _idPelangganC,
                  decoration: const InputDecoration(
                    labelText: 'ID Pelanggan',
                    hintText: 'Contoh: 7',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'ID pelanggan wajib diisi';
                    }
                    final angka = int.tryParse(v.trim());
                    if (angka == null || angka <= 0) {
                      return 'ID pelanggan harus angka lebih dari 0';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _judulC,
                  decoration: const InputDecoration(
                    labelText: 'Judul Order',
                    hintText: 'Contoh: Pengiriman Bandung - Surabaya',
                    border: OutlineInputBorder(),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Judul order wajib diisi';
                    }
                    if (v.trim().length < 3) {
                      return 'Judul minimal 3 karakter';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _ketC,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Keterangan',
                    hintText: 'Contoh: 3 koli, berat 42 kg, layanan reguler',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Keterangan wajib diisi';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton.icon(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              Order(
                idPelanggan: int.parse(_idPelangganC.text.trim()),
                judul: _judulC.text.trim(),
                keterangan: _ketC.text.trim(),
              ),
            );
          },
          icon: const Icon(Icons.send_outlined, size: 18),
          label: const Text('Kirim Order'),
        ),
      ],
    );
  }
}

class _DialogPerbaruiOrder extends StatefulWidget {
  final Order order;

  const _DialogPerbaruiOrder({required this.order});

  @override
  State<_DialogPerbaruiOrder> createState() => _DialogPerbaruiOrderState();
}

class _DialogPerbaruiOrderState extends State<_DialogPerbaruiOrder> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _judulC;
  late final TextEditingController _ketC;

  @override
  void initState() {
    super.initState();
    _judulC = TextEditingController(text: widget.order.judul);
    _ketC = TextEditingController(text: widget.order.keterangan);
  }

  @override
  void dispose() {
    _judulC.dispose();
    _ketC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Perbarui Order #${widget.order.id ?? '-'}'),
      content: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _judulC,
                decoration: const InputDecoration(
                  labelText: 'Judul Order',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Judul order wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _ketC,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Keterangan',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Keterangan wajib diisi';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              Order(
                id: widget.order.id,
                idPelanggan: widget.order.idPelanggan,
                judul: _judulC.text.trim(),
                keterangan: _ketC.text.trim(),
              ),
            );
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
