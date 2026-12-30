import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';

void main() {
  test('CRUD semua modul dan simpan offline', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.load();
    expect(s.register(name: 'Irfan', email: 'i@example.com', password: 'rahasia1', farmName: 'Farm Uji'), isNull);
    for (final col in Db.keys) {
      final before = s.of(col).length;
      s.upsert(col, {'id': 'uji-$col', 'nama': 'Awal $col', 'tanggal': todayIso()});
      expect(s.of(col).length, before + 1, reason: 'tambah $col');
      s.upsert(col, {'id': 'uji-$col', 'nama': 'Diubah $col', 'tanggal': todayIso()});
      expect(s.of(col).firstWhere((e) => e['id'] == 'uji-$col')['nama'], 'Diubah $col', reason: 'edit $col');
    }
    // peternakan tambah/edit
    s.db.farms.add({'id': 'farm-uji', 'nama': 'Farm Kedua', 'pemilik': 'Irfan', 'lokasi': 'Batam'});
    s.db.farms.last['nama'] = 'Farm Kedua Diubah';
    s.save();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final s2 = Store();
    await s2.load();
    expect(s2.loggedIn, isTrue, reason: 'sesi persist');
    expect(s2.user?['email'], 'i@example.com');
    for (final col in Db.keys) {
      expect(s2.of(col).any((e) => e['nama'] == 'Diubah $col'), isTrue, reason: 'offline reload $col');
      await s2.remove(col, 'uji-$col');
      expect(s2.of(col).any((e) => e['id'] == 'uji-$col'), isFalse, reason: 'hapus $col');
    }
    s2.db.farms.removeWhere((e) => e['id'] == 'farm-uji');
    s2.save();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final s3 = Store();
    await s3.load();
    expect(s3.db.farms.any((e) => e['id'] == 'farm-uji'), isFalse);
    s3.logout();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final s4 = Store();
    await s4.load();
    expect(s4.loggedIn, isFalse);
    expect(s4.login('i@example.com', 'salah123'), isNotNull);
    expect(s4.login('i@example.com', 'rahasia1'), isNull);
  });
}
