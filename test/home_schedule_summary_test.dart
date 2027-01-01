import 'package:aplikasi/models/medicine_model.dart';
import 'package:aplikasi/screens/home/home_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Home schedule summary & rollover filtering', () {
    // 2026-12-02 adalah Rabu (weekday == 3).
    final wednesday = DateTime(2026, 12, 2, 9, 0);

    test(
      'menyaring obat tidak aktif hari ini (rest day, expired, belum mulai)',
      () {
        final activeDaily = MedicineModel(
          id: 'daily',
          medicineName: 'Metformin',
          dose: '500 Tablet • Sesudah Makan • 2x Sehari',
          scheduleTime: '08:00, 20:00',
          status: 'taken, pending',
          statusDate: '2026-12-02',
          createdAt: DateTime(2026, 12, 1),
          stock: 4,
          refillThreshold: 5,
        );

        final restDayMed = MedicineModel(
          id: 'mon_thu',
          medicineName: 'Vitamin D',
          dose: '1000 Tablet • Sesudah Makan • 1x Sehari',
          scheduleTime: '07:00',
          status: 'pending',
          statusDate: '2026-12-02',
          createdAt: DateTime(2026, 12, 1),
          scheduleType: MedicineModel.scheduleSpecificDays,
          scheduleDays: const [1, 4], // Senin & Kamis (bukan Rabu)
        );

        final expiredMed = MedicineModel(
          id: 'expired',
          medicineName: 'Antibiotik Lama',
          dose: '500 Kapsul • Sesudah Makan • 1x Sehari',
          scheduleTime: '06:00',
          status: 'pending',
          statusDate: '2026-12-02',
          createdAt: DateTime(2026, 11, 20),
          startDate: '2026-11-20',
          endDate: '2026-11-27',
          stock: 0,
          refillThreshold: 5,
        );

        final futureMed = MedicineModel(
          id: 'future',
          medicineName: 'Obat Besok',
          dose: '10 Tablet • Sesudah Makan • 1x Sehari',
          scheduleTime: '07:30',
          status: 'pending',
          statusDate: '2026-12-02',
          createdAt: DateTime(2026, 12, 1),
          startDate: '2026-12-05',
        );

        final summary = computeHomeScheduleSummary([
          activeDaily,
          restDayMed,
          expiredMed,
          futureMed,
        ], now: wednesday);

        expect(summary.activeTodayCount, 1);
        expect(summary.totalSlotsToday, 2);
        expect(summary.takenSlotsToday, 1);
        expect(summary.adherencePercent, 50);
        expect(summary.nextPendingSlot?.medicine.id, 'daily');
        expect(summary.nextPendingSlot?.time, '20:00');
        // Hanya obat aktif (belum expired) yang masuk peringatan stok menipis.
        expect(summary.lowStockMedicines.map((m) => m.id).toList(), ['daily']);
      },
    );

    test(
      'hari libur jadwal fleksibel menghasilkan activeTodayCount == 0 dan adherence 0',
      () {
        final restDayMed = MedicineModel(
          id: 'mon_thu',
          medicineName: 'Vitamin D',
          dose: '1000 Tablet • Sesudah Makan • 1x Sehari',
          scheduleTime: '08:00',
          status: 'pending',
          statusDate: '2026-12-02',
          createdAt: DateTime(2026, 12, 1),
          scheduleType: MedicineModel.scheduleSpecificDays,
          scheduleDays: const [1, 4],
        );

        final summary = computeHomeScheduleSummary([
          restDayMed,
        ], now: wednesday);

        expect(summary.activeTodayCount, 0);
        expect(summary.totalSlotsToday, 0);
        expect(summary.takenSlotsToday, 0);
        expect(summary.nextPendingSlot, isNull);
        expect(summary.adherencePercent, 0);
      },
    );

    test(
      'shouldBackfillMissedOnDate mengabaikan hari libur fleksibel dan obat expired',
      () {
        final monThu = MedicineModel(
          id: 'mon_thu',
          medicineName: 'Vitamin D',
          dose: '1000 Tablet • Sesudah Makan • 1x Sehari',
          scheduleTime: '08:00',
          status: 'pending',
          statusDate: '2026-12-01', // Selasa (weekday == 2, rest day)
          createdAt: DateTime(2026, 11, 25),
          scheduleType: MedicineModel.scheduleSpecificDays,
          scheduleDays: const [1, 4],
        );

        // Selasa (tidak aktif) -> tidak boleh backfill missed
        expect(
          shouldBackfillMissedOnDate(monThu, DateTime(2026, 12, 1)),
          isFalse,
        );
        // Senin (aktif) -> boleh backfill missed
        expect(
          shouldBackfillMissedOnDate(monThu, DateTime(2026, 11, 30)),
          isTrue,
        );
      },
    );
  });
}
