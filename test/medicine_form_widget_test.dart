import 'package:aplikasi/models/medicine_model.dart';
import 'package:aplikasi/screens/meds/medicine_form_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('id_ID', null);
  });

  Widget wrap(Widget child) => MaterialApp(home: child);

  testWidgets(
    'Dosis tetap saat satuan berubah dan jam terpisah dari tindakan',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 844);
      addTearDown(t.view.reset);
      await t.pumpWidget(wrap(const MedicineFormPage()));
      await t.pumpAndSettle();
      expect(find.text('Contoh: 1'), findsOneWidget);
      await t.enterText(
        find.byType(TextFormField).first,
        'Nama obat sangat panjang untuk layar sempit',
      );
      await t.enterText(find.byType(TextFormField).at(1), '3');
      await t.tap(find.text('Tablet').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Kapsul').last);
      await t.pumpAndSettle();
      expect(find.text('3'), findsOneWidget);
      final action = find.text('Ubah Waktu');
      await t.ensureVisible(action);
      final timeRect = t.getRect(find.textContaining('8:00'));
      expect(timeRect.overlaps(t.getRect(action)), isFalse);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'MedicineFormPage menampilkan jadwal fleksibel, durasi, dan stok saat diaktifkan',
    (tester) async {
      await tester.pumpWidget(wrap(const MedicineFormPage()));
      await tester.pumpAndSettle();

      // Pola jadwal
      expect(find.text('Pola Jadwal'), findsOneWidget);
      expect(find.text('Setiap Hari'), findsOneWidget);
      expect(find.text('Hari Tertentu'), findsOneWidget);
      expect(find.text('Tiap X Hari'), findsOneWidget);

      // Pilih Hari Tertentu → chip hari muncul
      await tester.ensureVisible(find.text('Hari Tertentu'));
      await tester.tap(find.text('Hari Tertentu'));
      await tester.pumpAndSettle();
      expect(find.text('Sen'), findsOneWidget);
      expect(find.text('Kam'), findsOneWidget);

      // Pilih Tiap X Hari → input interval muncul
      await tester.ensureVisible(find.text('Tiap X Hari'));
      await tester.tap(find.text('Tiap X Hari'));
      await tester.pumpAndSettle();
      expect(find.text('Ulangi setiap (hari)'), findsOneWidget);

      // Durasi Pengobatan → pilih Durasi Terbatas
      await tester.ensureVisible(find.text('Durasi Terbatas'));
      await tester.tap(find.text('Durasi Terbatas'));
      await tester.pumpAndSettle();
      expect(find.text('Tanggal Mulai'), findsOneWidget);
      expect(find.text('Tanggal Selesai'), findsOneWidget);
      expect(find.text('7 Hari'), findsOneWidget);

      // Stok Obat → aktifkan pelacakan stok
      await tester.ensureVisible(find.text('Lacak Sisa Stok'));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('Stok Saat Ini'), findsOneWidget);
      expect(find.text('Per Minum'), findsOneWidget);
      expect(find.text('Ingatkan Saat Stok ≤'), findsOneWidget);
    },
  );

  testWidgets(
    'MedicineFormPage mode ubah mengisi ulang jadwal fleksibel, durasi, dan stok',
    (tester) async {
      final existing = MedicineModel(
        id: 'edit_1',
        medicineName: 'Amoxicillin',
        dose: '500 Kapsul • Sesudah Makan • 2x Sehari',
        scheduleTime: '08:00, 20:00',
        status: 'pending, pending',
        statusDate: '2026-12-02',
        createdAt: DateTime(2026, 12, 1),
        scheduleType: MedicineModel.scheduleSpecificDays,
        scheduleDays: const [1, 4],
        startDate: '2026-12-01',
        endDate: '2026-12-07',
        stock: 14,
        stockPerDose: 2,
        refillThreshold: 4,
      );

      await tester.pumpWidget(wrap(MedicineFormPage(medicine: existing)));
      await tester.pumpAndSettle();

      // Hari tertentu aktif → chip Sen & Kam tampil
      expect(find.text('Sen'), findsOneWidget);
      expect(find.text('Kam'), findsOneWidget);

      // Durasi terbatas aktif → total 7 hari tampil
      await tester.ensureVisible(find.text('Tanggal Selesai'));
      expect(find.text('Tanggal Mulai'), findsOneWidget);
      expect(find.text('Total 7 hari pengobatan'), findsOneWidget);

      // Pelacakan stok aktif → angka stok terisi
      await tester.ensureVisible(find.text('Stok Saat Ini'));
      expect(find.text('14'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
    },
  );
}
