import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:silog_app/tampilan/dashboard_page.dart';
import 'package:silog_app/tampilan/main_shell_page.dart';

void main() {
  testWidgets('SiLog membuka Beranda dengan empat tab', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MainShellPage(
          modeGelap: false,
          sumberDataDashboard: () async => const DataDashboard(
            namaPetugas: 'Petugas Uji',
            kodeGudang: 'GD-BDG',
            daftarPengiriman: [],
            daftarStok: [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationDestination), findsNWidgets(4));
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Belum ada data operasional'), findsOneWidget);
  });
}
