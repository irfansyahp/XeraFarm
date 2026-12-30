import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xerafarm/main.dart';

void main() {
  testWidgets('Login tampil lalu registrasi masuk beranda', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const XeraFarmApp());
    await tester.pumpAndSettle();
    expect(find.text('Selamat datang kembali'), findsOneWidget);
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Irfan');
    await tester.enterText(fields.at(1), 'irfan@example.com');
    await tester.enterText(fields.at(2), 'Peternakan Berkah');
    await tester.enterText(fields.at(3), 'rahasia1');
    await tester.enterText(fields.at(4), 'rahasia1');
    await tester.ensureVisible(find.text('Daftar dan mulai'));
    await tester.tap(find.text('Daftar dan mulai'));
    await tester.pumpAndSettle();
    expect(find.text('Beranda'), findsWidgets);
    expect(find.text('Menu utama'), findsOneWidget);
  });
}

void deleteUiTest() {}
