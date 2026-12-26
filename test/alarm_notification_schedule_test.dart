import 'package:aplikasi/models/medicine_model.dart';
import 'package:aplikasi/services/alarm_service.dart';
import 'package:aplikasi/services/notification_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AlarmService.computeNextAlarmTime', () {
    test(
      'obat harian pending hari ini dijadwalkan hari ini, slot taken loncat besok',
      () {
        final now = DateTime(2026, 12, 2, 7, 30);
        final med = MedicineModel(
          id: 'daily_1',
          medicineName: 'Paracetamol',
          dose: '500 Tablet • Sesudah Makan • 2x Sehari',
          scheduleTime: '08:00, 20:00',
          status: 'taken, pending',
          statusDate: '2026-12-02',
          createdAt: DateTime(2026, 12, 1),
        );

        expect(
          AlarmService.computeNextAlarmTime(med, 0, now: now),
          DateTime(2026, 12, 3, 8, 0),
        );
        expect(
          AlarmService.computeNextAlarmTime(med, 1, now: now),
          DateTime(2026, 12, 2, 20, 0),
        );
      },
    );

    test('status taken dari hari kemarin tidak melewati slot hari ini', () {
      final now = DateTime(2026, 12, 2, 7, 30);
      final med = MedicineModel(
        id: 'daily_stale',
        medicineName: 'Paracetamol',
        dose: '500 Tablet • Sesudah Makan • 1x Sehari',
        scheduleTime: '08:00',
        status: 'taken',
        statusDate: '2026-12-01',
        createdAt: DateTime(2026, 11, 30),
      );

      expect(
        AlarmService.computeNextAlarmTime(med, 0, now: now),
        DateTime(2026, 12, 2, 8, 0),
      );
    });

    test(
      'menghormati startDate di masa depan dan endDate yang sudah selesai',
      () {
        final futureMed = MedicineModel(
          id: 'dur_future',
          medicineName: 'Antibiotik',
          dose: '1 Kapsul • Sesudah Makan • 1x Sehari',
          scheduleTime: '09:00',
          status: 'pending',
          statusDate: '2026-12-02',
          createdAt: DateTime(2026, 12, 2),
          startDate: '2026-12-05',
          endDate: '2026-12-10',
        );
        expect(
          AlarmService.computeNextAlarmTime(
            futureMed,
            0,
            now: DateTime(2026, 12, 2, 8, 0),
          ),
          DateTime(2026, 12, 5, 9, 0),
        );

        // Hari terakhir sudah diminum → tidak ada alarm lagi
        final lastDayTaken = futureMed.copyWith(
          status: 'taken',
          statusDate: '2026-12-10',
        );
        expect(
          AlarmService.computeNextAlarmTime(
            lastDayTaken,
            0,
            now: DateTime(2026, 12, 10, 8, 30),
          ),
          isNull,
        );

        // Sudah lewat endDate → null
        expect(
          AlarmService.computeNextAlarmTime(
            futureMed,
            0,
            now: DateTime(2026, 12, 11, 8, 0),
          ),
          isNull,
        );
      },
    );

    test(
      'specific_days dan interval loncat ke hari aktif berikutnya saat taken',
      () {
        // 2026-12-03 = Kamis (weekday 4). Jadwal Senin(1) & Kamis(4).
        final specificMed = MedicineModel(
          id: 'spec_1',
          medicineName: 'Vitamin D',
          dose: '1 Kapsul • Sesudah Makan • 1x Sehari',
          scheduleTime: '09:00',
          status: 'taken',
          statusDate: '2026-12-03',
          createdAt: DateTime(2026, 12, 1),
          scheduleType: MedicineModel.scheduleSpecificDays,
          scheduleDays: const [1, 4],
        );
        expect(
          AlarmService.computeNextAlarmTime(
            specificMed,
            0,
            now: DateTime(2026, 12, 3, 8, 30),
          ),
          DateTime(2026, 12, 7, 9, 0), // Senin berikutnya
        );

        final intervalMed = MedicineModel(
          id: 'int_1',
          medicineName: 'Suplemen',
          dose: '1 Tablet • Sesudah Makan • 1x Sehari',
          scheduleTime: '08:00',
          status: 'taken',
          statusDate: '2026-12-01',
          createdAt: DateTime(2026, 12, 1, 7, 0),
          scheduleType: MedicineModel.scheduleInterval,
          intervalDays: 3,
        );
        expect(
          AlarmService.computeNextAlarmTime(
            intervalMed,
            0,
            now: DateTime(2026, 12, 1, 7, 50),
          ),
          DateTime(2026, 12, 4, 8, 0),
        );
      },
    );

    test('mengembalikan null untuk timeIndex di luar batas', () {
      final med = MedicineModel(
        id: 'oob_1',
        medicineName: 'Obat',
        dose: '1 Tablet',
        scheduleTime: '08:00',
        status: 'pending',
        statusDate: '2026-12-02',
        createdAt: DateTime(2026, 12, 1),
      );
      expect(AlarmService.computeNextAlarmTime(med, -1), isNull);
      expect(AlarmService.computeNextAlarmTime(med, 2), isNull);
    });
  });

  group('NotificationService.computeNextReminder', () {
    test(
      'obat harian rutin memakai DateTimeComponents.time saat masih pending',
      () {
        final med = MedicineModel(
          id: 'rem_daily',
          medicineName: 'Amlodipine',
          dose: '1 Tablet',
          scheduleTime: '08:00',
          status: 'pending',
          statusDate: '2026-12-02',
          createdAt: DateTime(2026, 12, 1),
        );

        final plan30 = NotificationService.computeNextReminder(
          med,
          0,
          30,
          now: DateTime(2026, 12, 2, 7, 0),
        );
        expect(plan30, isNotNull);
        expect(plan30!.when, DateTime(2026, 12, 2, 7, 30));
        expect(plan30.matchComponents, DateTimeComponents.time);

        // Pukul 07:40 → pengingat 30 menit sudah lewat, maju ke besok 07:30;
        // pengingat 15 menit masih hari ini 07:45.
        final late30 = NotificationService.computeNextReminder(
          med,
          0,
          30,
          now: DateTime(2026, 12, 2, 7, 40),
        );
        expect(late30!.when, DateTime(2026, 12, 3, 7, 30));
        expect(late30.matchComponents, DateTimeComponents.time);

        final late15 = NotificationService.computeNextReminder(
          med,
          0,
          15,
          now: DateTime(2026, 12, 2, 7, 40),
        );
        expect(late15!.when, DateTime(2026, 12, 2, 7, 45));
        expect(late15.matchComponents, DateTimeComponents.time);
      },
    );

    test(
      'obat harian yang sudah diminum hari ini dijadwalkan one-shot untuk besok',
      () {
        final med = MedicineModel(
          id: 'rem_taken',
          medicineName: 'Amlodipine',
          dose: '1 Tablet',
          scheduleTime: '08:00',
          status: 'taken',
          statusDate: '2026-12-02',
          createdAt: DateTime(2026, 12, 1),
        );

        final plan = NotificationService.computeNextReminder(
          med,
          0,
          30,
          now: DateTime(2026, 12, 2, 7, 0),
        );
        expect(plan, isNotNull);
        expect(plan!.when, DateTime(2026, 12, 3, 7, 30));
        // One-shot agar tidak bunyi hari ini jam 07:30 lewat matchDateTimeComponents.time
        expect(plan.matchComponents, isNull);
      },
    );

    test('obat dengan endDate tidak mengulang melewati tanggal selesai', () {
      final med = MedicineModel(
        id: 'rem_end',
        medicineName: 'Antibiotik',
        dose: '1 Kapsul',
        scheduleTime: '08:00',
        status: 'pending',
        statusDate: '2026-12-05',
        createdAt: DateTime(2026, 12, 1),
        startDate: '2026-12-01',
        endDate: '2026-12-05',
      );

      // Hari terakhir jam 07:40: pengingat 30m (07:30) lewat & tidak ada besok → null
      expect(
        NotificationService.computeNextReminder(
          med,
          0,
          30,
          now: DateTime(2026, 12, 5, 7, 40),
        ),
        isNull,
      );

      // Hari terakhir jam 07:40: pengingat 15m (07:45) masih valid sebagai one-shot
      final plan15 = NotificationService.computeNextReminder(
        med,
        0,
        15,
        now: DateTime(2026, 12, 5, 7, 40),
      );
      expect(plan15, isNotNull);
      expect(plan15!.when, DateTime(2026, 12, 5, 7, 45));
      expect(plan15.matchComponents, isNull);
    });

    test(
      'jadwal fleksibel melewati tengah malam menghitung tanggal pengingat dengan benar',
      () {
        // Senin (weekday 1) pukul 00:10 → pengingat 30 menit jatuh Minggu 23:40.
        final med = MedicineModel(
          id: 'rem_midnight',
          medicineName: 'Obat Malam',
          dose: '1 Tablet',
          scheduleTime: '00:10',
          status: 'pending',
          statusDate: '2026-12-06',
          createdAt: DateTime(2026, 12, 1),
          scheduleType: MedicineModel.scheduleSpecificDays,
          scheduleDays: const [1], // Senin
        );

        final plan = NotificationService.computeNextReminder(
          med,
          0,
          30,
          now: DateTime(2026, 12, 6, 10, 0), // Minggu 6 Des
        );
        expect(plan, isNotNull);
        expect(plan!.when, DateTime(2026, 12, 6, 23, 40));
        expect(plan.matchComponents, isNull);
      },
    );

    test(
      'jadwal interval yang melewati pengingat hari ini maju ke siklus berikutnya',
      () {
        final med = MedicineModel(
          id: 'rem_interval',
          medicineName: 'Suplemen',
          dose: '1 Tablet',
          scheduleTime: '08:00',
          status: 'pending',
          statusDate: '2026-12-01',
          createdAt: DateTime(2026, 12, 1, 6, 0),
          scheduleType: MedicineModel.scheduleInterval,
          intervalDays: 2,
        );

        final plan = NotificationService.computeNextReminder(
          med,
          0,
          15,
          now: DateTime(
            2026,
            12,
            1,
            7,
            45,
          ), // tepat 07:45 → sudah tidak di masa depan
        );
        expect(plan, isNotNull);
        expect(plan!.when, DateTime(2026, 12, 3, 7, 45));
        expect(plan.matchComponents, isNull);
      },
    );
  });

  group('NotificationService low-stock alert & IDs', () {
    test(
      'buildLowStockMessage menghasilkan null saat tidak melacak atau stok aman',
      () {
        final noStock = MedicineModel(
          id: 's1',
          medicineName: 'Vitamin C',
          dose: '1 Tablet',
          scheduleTime: '08:00',
          status: 'pending',
          statusDate: '2026-12-02',
          createdAt: DateTime(2026, 12, 1),
        );
        expect(NotificationService.buildLowStockMessage(noStock), isNull);

        final safeStock = noStock.copyWith(stock: 10, refillThreshold: 3);
        expect(NotificationService.buildLowStockMessage(safeStock), isNull);
      },
    );

    test('buildLowStockMessage membedakan stok menipis dan stok habis', () {
      final lowMed = MedicineModel(
        id: 's2',
        medicineName: 'Metformin',
        dose: '1 Tablet',
        scheduleTime: '08:00, 20:00',
        status: 'pending, pending',
        statusDate: '2026-12-02',
        createdAt: DateTime(2026, 12, 1),
        stock: 4,
        stockPerDose: 1,
        refillThreshold: 5,
      );
      final lowMsg = NotificationService.buildLowStockMessage(lowMed);
      expect(lowMsg, isNotNull);
      expect(lowMsg!.title, 'Stok Obat Menipis');
      expect(lowMsg.body, contains('Metformin'));
      expect(lowMsg.body, contains('4'));
      expect(lowMsg.body, contains('2 hari'));

      final emptyMed = lowMed.copyWith(stock: 0);
      final emptyMsg = NotificationService.buildLowStockMessage(emptyMed);
      expect(emptyMsg, isNotNull);
      expect(emptyMsg!.title, 'Stok Obat Habis');
      expect(emptyMsg.body, contains('Metformin'));
    });

    test(
      'ID notifikasi stok menipis tidak bertabrakan dengan ID pra-pengingat',
      () {
        const medId = 'med_collision_check_123';
        final stockId = NotificationService.lowStockNotificationId(medId);
        for (int timeIndex = 0; timeIndex < 8; timeIndex++) {
          for (int offsetIndex = 0; offsetIndex < 2; offsetIndex++) {
            expect(
              stockId,
              isNot(
                NotificationService.reminderNotificationId(
                  medId,
                  timeIndex,
                  offsetIndex,
                ),
              ),
            );
          }
        }
      },
    );
  });
}
