import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';
import 'package:sembast_web/sembast_web.dart';
import '../model/order.dart';

class OrderCache {
  static final OrderCache instance = OrderCache._();
  OrderCache._();

  /// Konstruktor khusus pengujian (misalnya dengan database in-memory).
  OrderCache.denganDatabase(Database db) : _db = db;

  Database? _db;
  Future<Database>? _membukaDb;
  final _store = intMapStoreFactory.store('order');

  Future<Database> get _database async {
    if (_db != null) return _db!;
    _membukaDb ??= _bukaDatabase();
    _db = await _membukaDb;
    return _db!;
  }

  Future<Database> _bukaDatabase() async {
    if (kIsWeb) {
      return databaseFactoryWeb.openDatabase('silog.db');
    }
    final dir = await getApplicationDocumentsDirectory();
    return databaseFactoryIo.openDatabase('${dir.path}/silog.db');
  }

  Future<void> simpanSemua(List<Order> daftar) async {
    final db = await _database;
    await _store.delete(db);
    for (final o in daftar) {
      await _store.add(db, {'id': o.id, ...o.toJson()});
    }
  }

  /// Menambahkan satu order ke cadangan lokal (digunakan saat pengiriman offline
  /// atau untuk menampilkan order baru secara langsung di daftar).
  Future<Order> tambahOrder(Order order) async {
    final db = await _database;
    final kunci = await _store.add(db, {'id': order.id, ...order.toJson()});
    final idEfektif = order.id ?? kunci;
    if (order.id == null) {
      await _store.record(kunci).update(db, {'id': idEfektif});
    }
    return Order(
      id: idEfektif,
      idPelanggan: order.idPelanggan,
      judul: order.judul,
      keterangan: order.keterangan,
    );
  }

  Future<List<Order>> ambilSemua() async {
    final db = await _database;
    final rekaman = await _store.find(db);
    return rekaman.map((r) => Order.fromJson(r.value)).toList();
  }

  Future<void> kosongkan() async {
    final db = await _database;
    await _store.delete(db);
  }
}
