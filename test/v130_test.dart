import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';

Future<Store> freshOwner() async {
  SharedPreferences.setMockInitialValues({});
  final s = Store();
  await s.load();
  final err = s.register(
    name: 'Irfan',
    email: 'irfan@xerafarm.id',
    password: 'rahasia123',
    farmName: 'Peternakan Berkah',
  );
  expect(err, isNull);
  return s;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('izin menu per peran', () {
    expect(roleCan('pemilik', 'jurnal'), isTrue);
    expect(roleCan('pemilik', 'hapusAkun'), isTrue);
    expect(roleCan('admin', 'jurnal'), isTrue);
    expect(roleCan('admin', 'laporan'), isTrue);
    expect(roleCan('admin', 'invite'), isTrue);
    expect(roleCan('admin', 'hapusAkun'), isFalse);
    expect(roleCan('admin', 'kelolaPemilik'), isFalse);
    expect(roleCan('kasir', 'pos'), isTrue);
    expect(roleCan('kasir', 'gudang'), isTrue);
    expect(roleCanEdit('kasir', 'gudang'), isFalse);
    expect(roleCan('kasir', 'jurnal'), isFalse);
    expect(roleCan('kasir', 'laporan'), isFalse);
    expect(roleCan('kasir', 'kandang'), isFalse);
    expect(roleCan('kandang', 'kandang'), isTrue);
    expect(roleCan('kandang', 'produksi'), isTrue);
    expect(roleCan('kandang', 'kesehatan'), isTrue);
    expect(roleCan('kandang', 'karyawan'), isTrue);
    expect(roleCan('kandang', 'gudang'), isTrue);
    expect(roleCanEdit('kandang', 'gudang'), isFalse);
    expect(roleCan('kandang', 'pos'), isFalse);
    expect(roleCan('kandang', 'jurnal'), isFalse);
    expect(roleCan('kandang', 'laporan'), isFalse);
  });

  test(
    'undangan lokal: buat, terima dengan email benar, peran berlaku',
    () async {
      final s = await freshOwner();
      expect(s.role, 'pemilik');
      final (inv, err) = s.createInvite('kasir@xerafarm.id', 'kasir');
      expect(err, isNull);
      expect(inv!['code'], startsWith('XF-'));
      expect(s.inviteShareText(inv), contains('${inv['code']}'));
      expect(s.inviteShareText(inv), contains('Kasir'));
      s.logout();
      // email salah ditolak
      final salah = s.register(
        name: 'Orang Lain',
        email: 'lain@xerafarm.id',
        password: 'rahasia123',
        farmName: '',
        inviteCode: '${inv['code']}',
      );
      expect(salah, contains('untuk email'));
      // email benar diterima
      final ok = s.register(
        name: 'Kasir Satu',
        email: 'kasir@xerafarm.id',
        password: 'rahasia123',
        farmName: '',
        inviteCode: '${inv['code']}',
      );
      expect(ok, isNull);
      expect(s.role, 'kasir');
      expect(s.can('pos'), isTrue);
      expect(s.can('jurnal'), isFalse);
      // kode tidak bisa dipakai dua kali
      expect(s.inviteStatus(inv), 'accepted');
      // kasir tidak bisa mengundang
      final (_, err2) = s.createInvite('x@xerafarm.id', 'kasir');
      expect(err2, isNotNull);
    },
  );

  test(
    'undangan kedaluwarsa dan dicabut ditolak, pemilik terlindungi',
    () async {
      final s = await freshOwner();
      final (inv, _) = s.createInvite('kandang@xerafarm.id', 'kandang');
      inv!['expiresAt'] = DateTime.now()
          .subtract(const Duration(days: 1))
          .toIso8601String();
      expect(s.inviteStatus(inv), 'expired');
      expect(
        s.inviteError(inv, 'kandang@xerafarm.id'),
        contains('kedaluwarsa'),
      );
      final (inv2, _) = s.createInvite('admin@xerafarm.id', 'admin');
      expect(s.revokeInvite('${inv2!['id']}'), isNull);
      expect(s.inviteError(inv2, 'admin@xerafarm.id'), contains('dicabut'));
      // undang pemilik tidak boleh
      final (_, errPemilik) = s.createInvite('bos@xerafarm.id', 'pemilik');
      expect(errPemilik, contains('Pemilik'));
      // ubah/keluarkan pemilik tidak boleh
      final owner = s.farmMembers.firstWhere((m) => m['role'] == 'pemilik');
      expect(
        s.changeMemberRole('${owner['id']}', 'kasir'),
        contains('Pemilik'),
      );
      expect(s.removeMember('${owner['id']}'), contains('Pemilik'));
    },
  );

  test('ubah peran dan keluarkan anggota mencabut akses login', () async {
    final s = await freshOwner();
    final (inv, _) = s.createInvite('tim@xerafarm.id', 'kandang');
    s.logout();
    s.register(
      name: 'Tim',
      email: 'tim@xerafarm.id',
      password: 'rahasia123',
      farmName: '',
      inviteCode: '${inv!['code']}',
    );
    expect(s.role, 'kandang');
    s.logout();
    expect(s.login('irfan@xerafarm.id', 'rahasia123'), isNull);
    final member = s.farmMembers.firstWhere(
      (m) => m['email'] == 'tim@xerafarm.id',
    );
    expect(s.changeMemberRole('${member['id']}', 'kasir'), isNull);
    s.logout();
    expect(s.login('tim@xerafarm.id', 'rahasia123'), isNull);
    expect(s.role, 'kasir');
    s.logout();
    s.login('irfan@xerafarm.id', 'rahasia123');
    expect(s.removeMember('${member['id']}'), isNull);
    s.logout();
    expect(s.login('tim@xerafarm.id', 'rahasia123'), contains('dicabut'));
  });

  test('pratinjau peran hanya menurunkan akses', () async {
    final s = await freshOwner();
    s.setPreviewRole('kasir');
    expect(s.effectiveRole, 'kasir');
    expect(s.can('jurnal'), isFalse);
    s.setPreviewRole(null);
    expect(s.effectiveRole, 'pemilik');
    // kasir asli tidak bisa pratinjau naik
    final (inv, _) = s.createInvite('k@xerafarm.id', 'kasir');
    s.logout();
    s.register(
      name: 'K',
      email: 'k@xerafarm.id',
      password: 'rahasia123',
      farmName: '',
      inviteCode: '${inv!['code']}',
    );
    s.setPreviewRole('pemilik');
    expect(s.effectiveRole, 'kasir');
  });

  test('barcode produk POS ditemukan, yang tidak ada null', () async {
    final s = await freshOwner();
    s.upsert('produkPos', {
      'id': 'pb1',
      'nama': 'Telur premium',
      'label': 'Premium',
      'satuan': 'kg',
      'harga': 32000,
      'barcode': '8991234567890',
      'urutan': 9,
    });
    expect(s.productByBarcode('8991234567890')?['nama'], 'Telur premium');
    expect(s.productByBarcode('0000'), isNull);
    expect(s.productByBarcode(''), isNull);
  });

  test('bahasa dan mode gelap tersimpan', () async {
    final s = await freshOwner();
    s.setLang('en');
    s.setDark(true);
    expect(tr('Beranda', 'Home'), 'Home');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final s2 = Store();
    await s2.load();
    expect(s2.lang, 'en');
    expect(s2.darkMode, isTrue);
    s2.setLang('id');
    expect(tr('Beranda', 'Home'), 'Beranda');
  });

  test('langganan checkout tidak mengarang sukses', () async {
    final s = await freshOwner();
    expect(s.subscriptionActive, isFalse);
    final order = s.startCheckout(
      'Bisnis',
      'Midtrans',
      'https://example.com/pay',
    );
    expect(order['active'], isFalse);
    expect('${order['status']}', contains('belum terkonfirmasi'));
    expect(s.subscriptionActive, isFalse);
  });

  test('jadwal notifikasi dari jadwal vaksin dan stok', () async {
    final s = await freshOwner();
    final besok = DateTime.now().add(const Duration(days: 2));
    s.upsert('jadwal', {
      'id': 'jd-test',
      'tanggal': isoOf(besok),
      'jenis': 'Vaksin',
      'nama': 'ND-IB',
      'kandang': 'Kandang A',
      'dosis': '1 tetes',
      'status': 'Belum',
      'catatan': '',
    });
    final schedule = s.notificationSchedule();
    expect(schedule.any((n) => '${n['title']}'.contains('ND-IB')), isTrue);
    expect(
      schedule.every(
        (n) => iv(n['atMillis']) > DateTime.now().millisecondsSinceEpoch,
      ),
      isTrue,
    );
    s.notifVaksin = false;
    s.notifStok = false;
    expect(s.notificationSchedule(), isEmpty);
  });

  test(
    'sinkron: payload tanpa kode undangan mentah, gabung terbaru menang',
    () async {
      final s = await freshOwner();
      s.createInvite('kasir@xerafarm.id', 'kasir');
      final payload = s.syncPayload('ws-1');
      final invRow = payload.firstWhere((r) => r['collection'] == '__invite');
      expect((invRow['data'] as Map)['code'], '');
      expect(payload.any((r) => r['collection'] == 'kandang'), isTrue);
      // baris server lebih baru menang, yang lama kalah
      final kandang = s.of('kandang').first;
      final changed = s.applySyncRows([
        {
          'collection': 'kandang',
          'record_id': kandang['id'],
          'data': {...kandang, 'populasi': 1111},
          'deleted': false,
          'updated_at': DateTime.now()
              .add(const Duration(days: 1))
              .toIso8601String(),
        },
        {
          'collection': 'kandang',
          'record_id': kandang['id'],
          'data': {...kandang, 'populasi': 1},
          'deleted': false,
          'updated_at': '2000-01-01T00:00:00.000',
        },
      ]);
      expect(changed, 1);
      expect(
        s.of('kandang').firstWhere((e) => e['id'] == kandang['id'])['populasi'],
        1111,
      );
      // tombstone penghapusan ikut payload
      await s.remove('kandang', '${kandang['id']}');
      final payload2 = s.syncPayload('ws-1');
      expect(
        payload2.any(
          (r) => r['collection'] == 'kandang' && r['deleted'] == true,
        ),
        isTrue,
      );
    },
  );

  testWidgets('menu Kasir tanpa Jurnal/Laporan, Kandang tanpa POS', (
    tester,
  ) async {
    final s = await freshOwner();
    final (invK, _) = s.createInvite('kasir@xerafarm.id', 'kasir');
    final (invD, _) = s.createInvite('kandang@xerafarm.id', 'kandang');
    s.logout();
    s.register(
      name: 'Kasir',
      email: 'kasir@xerafarm.id',
      password: 'rahasia123',
      farmName: '',
      inviteCode: '${invK!['code']}',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: s,
          builder: (_, _) => Shell(store: s),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Jurnal'), findsNothing);
    expect(find.text('Kasir'), findsWidgets);
    await tester.tap(find.text('Operasional').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Penjualan (POS)'), findsOneWidget);
    expect(find.text('Laporan lengkap'), findsNothing);
    expect(find.text('Kandang'), findsNothing);

    s.logout();
    final errKandang = s.register(
      name: 'Kandang',
      email: 'kandang@xerafarm.id',
      password: 'rahasia123',
      farmName: '',
      inviteCode: '${invD!['code']}',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: s,
          builder: (_, _) => Shell(store: s),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(errKandang, isNull);
    expect(s.role, 'kandang');
    await tester.tap(find.text('Beranda').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Jurnal'), findsNothing);
    expect(find.text('Karyawan Kandang'), findsWidgets);
    await tester.tap(find.text('Operasional').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Penjualan (POS)'), findsNothing);
    expect(find.text('Produksi harian'), findsOneWidget);
  });

  testWidgets('denah kandang tampil dan posisi tersimpan', (tester) async {
    final s = await freshOwner();
    final k = s.of('kandang').first;
    s.upsert('kandang', {...k, 'lat': 1.13, 'lng': 104.05});
    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: s,
          builder: (_, _) => DenahPage(store: s),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Denah kandang'), findsOneWidget);
    expect(find.text('Kandang A'), findsWidgets);
    expect(s.of('kandang').first['lat'], 1.13);
    expect(s.of('kandang').first['lng'], 104.05);
  });
}
