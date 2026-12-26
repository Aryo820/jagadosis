import 'package:aplikasi/models/medicine_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MedicineModel backward compatibility', () {
    test(
      'fromMap membaca data lama tanpa field stok/durasi/jadwal fleksibel',
      () {
        final legacyMap = <String, dynamic>{
          'id': 'med_1',
          'medicineName': 'Paracetamol',
          'dose': '500 Tablet • Sesudah Makan • 2x Sehari',
          'scheduleTime': '08:00, 20:00',
          'status': 'pending',
          'statusDate': '2026-12-02',
          'enableNotification': 1,
          'createdAt': '2026-12-01T07:00:00.000',
        };

        final med = MedicineModel.fromMap(legacyMap);
        expect(med.scheduleType, MedicineModel.scheduleDaily);
        expect(med.scheduleDays, isEmpty);
        expect(med.intervalDays, 1);
        expect(med.startDate, isNull);
        expect(med.endDate, isNull);
        expect(med.stock, isNull);
        expect(med.stockPerDose, 1);
        expect(med.refillThreshold, isNull);
        expect(med.tracksStock, isFalse);
        expect(med.isLowStock, isFalse);
        expect(med.isOutOfStock, isFalse);
        expect(med.isExpired(DateTime(2026, 12, 2)), isFalse);
        expect(med.scheduleSummary, 'Setiap Hari');
        expect(med.slotStatuses, ['pending', 'pending']);
      },
    );

    test('toMap dan fromMap round-trip menjaga semua field baru', () {
      final original = MedicineModel(
        id: 'med_2',
        medicineName: 'Amoxicillin',
        dose: '500 Kapsul • Sesudah Makan • 3x Sehari',
        scheduleTime: '07:00, 15:00, 23:00',
        status: 'taken, pending, pending',
        statusDate: '2026-12-02',
        createdAt: DateTime(2026, 12, 1, 6, 0),
        scheduleType: MedicineModel.scheduleSpecificDays,
        scheduleDays: const [1, 4],
        intervalDays: 1,
        startDate: '2026-12-01',
        endDate: '2026-12-10',
        stock: 15,
        stockPerDose: 2,
        refillThreshold: 6,
      );

      final decoded = MedicineModel.fromMap(original.toMap());
      expect(decoded.scheduleType, MedicineModel.scheduleSpecificDays);
      expect(decoded.scheduleDays, [1, 4]);
      expect(decoded.startDate, '2026-12-01');
      expect(decoded.endDate, '2026-12-10');
      expect(decoded.stock, 15);
      expect(decoded.stockPerDose, 2);
      expect(decoded.refillThreshold, 6);
      expect(decoded.scheduleSummary, 'Sen, Kam');
    });
  });

  group('Durasi pengobatan & jadwal fleksibel', () {
    test('isActiveOn menghormati startDate dan endDate', () {
      final med = MedicineModel(
        id: 'dur_1',
        medicineName: 'Antibiotik',
        dose: '1 Tablet • Sesudah Makan • 1x Sehari',
        scheduleTime: '08:00',
        status: 'pending',
        statusDate: '2026-12-02',
        createdAt: DateTime(2026, 12, 1),
        startDate: '2026-12-02',
        endDate: '2026-12-06',
      );

      expect(med.isActiveOn(DateTime(2026, 12, 1)), isFalse);
      expect(med.isNotStartedYet(DateTime(2026, 12, 1)), isTrue);
      expect(med.isActiveOn(DateTime(2026, 12, 2)), isTrue);
      expect(med.isActiveOn(DateTime(2026, 12, 6)), isTrue);
      expect(med.isActiveOn(DateTime(2026, 12, 7)), isFalse);
      expect(med.isExpired(DateTime(2026, 12, 6)), isFalse);
      expect(med.isExpired(DateTime(2026, 12, 7)), isTrue);
      expect(med.remainingDays(DateTime(2026, 12, 2)), 5);
      expect(med.remainingDays(DateTime(2026, 12, 6)), 1);
      expect(med.remainingDays(DateTime(2026, 12, 7)), 0);
    });

    test('specific_days hanya aktif pada hari yang dipilih', () {
      // 2026-12-02 adalah hari Rabu (weekday == 3).
      final med = MedicineModel(
        id: 'flex_days',
        medicineName: 'Vitamin D',
        dose: '1 Kapsul • Sesudah Makan • 1x Sehari',
        scheduleTime: '09:00',
        status: 'pending',
        statusDate: '2026-12-02',
        createdAt: DateTime(2026, 12, 1),
        scheduleType: MedicineModel.scheduleSpecificDays,
        scheduleDays: const [1, 4], // Senin & Kamis
      );

      expect(med.isActiveOn(DateTime(2026, 11, 30)), isTrue); // Senin
      expect(med.isActiveOn(DateTime(2026, 12, 1)), isFalse); // Selasa
      expect(med.isActiveOn(DateTime(2026, 12, 2)), isFalse); // Rabu
      expect(med.isActiveOn(DateTime(2026, 12, 3)), isTrue); // Kamis

      final next = med.nextOccurrence(9, 0, now: DateTime(2026, 12, 2, 10, 0));
      expect(next, DateTime(2026, 12, 3, 9, 0)); // Kamis 09:00

      // Setelah Kamis 09:00 diminum, jadwal berikutnya loncat ke Senin 7 Des
      final afterThu = med.nextOccurrence(
        9,
        0,
        now: DateTime(2026, 12, 3, 8, 30),
        skipToday: true,
      );
      expect(afterThu, DateTime(2026, 12, 7, 9, 0));
    });

    test(
      'interval (tiap X hari) memakai startDate/createdAt sebagai patokan',
      () {
        final med = MedicineModel(
          id: 'flex_interval',
          medicineName: 'Suplemen',
          dose: '1 Tablet • Sesudah Makan • 1x Sehari',
          scheduleTime: '08:00',
          status: 'pending',
          statusDate: '2026-12-01',
          createdAt: DateTime(2026, 12, 1, 7, 0),
          scheduleType: MedicineModel.scheduleInterval,
          intervalDays: 3,
        );

        expect(med.isActiveOn(DateTime(2026, 12, 1)), isTrue);
        expect(med.isActiveOn(DateTime(2026, 12, 2)), isFalse);
        expect(med.isActiveOn(DateTime(2026, 12, 3)), isFalse);
        expect(med.isActiveOn(DateTime(2026, 12, 4)), isTrue);
        expect(med.scheduleSummary, 'Tiap 3 Hari');

        final next = med.nextOccurrence(
          8,
          0,
          now: DateTime(2026, 12, 1, 8, 30),
        );
        expect(next, DateTime(2026, 12, 4, 8, 0));
      },
    );

    test(
      'nextOccurrence mengembalikan null jika tidak ada jadwal sebelum endDate',
      () {
        final med = MedicineModel(
          id: 'exp_1',
          medicineName: 'Antibiotik',
          dose: '1 Tablet • Sesudah Makan • 1x Sehari',
          scheduleTime: '08:00',
          status: 'pending',
          statusDate: '2026-12-05',
          createdAt: DateTime(2026, 12, 1),
          startDate: '2026-12-01',
          endDate: '2026-12-05',
        );

        // Pada hari terakhir, jam 09:00 sudah melewati 08:00 → tidak ada lagi jadwal.
        expect(
          med.nextOccurrence(8, 0, now: DateTime(2026, 12, 5, 9, 0)),
          isNull,
        );
        // Pada hari terakhir jam 07:00 masih ada jadwal 08:00.
        expect(
          med.nextOccurrence(8, 0, now: DateTime(2026, 12, 5, 7, 0)),
          DateTime(2026, 12, 5, 8, 0),
        );
        // Tapi kalau sudah skipToday (sudah diminum jam 07:30), hasil null.
        expect(
          med.nextOccurrence(
            8,
            0,
            now: DateTime(2026, 12, 5, 7, 30),
            skipToday: true,
          ),
          isNull,
        );
      },
    );
  });

  group('Stok obat & isi ulang', () {
    test(
      'copyWithSlotTaken mengurangi stok sekali (idempoten) dan clamp di 0',
      () {
        final now = DateTime(2026, 12, 2, 8, 0);
        final med = MedicineModel(
          id: 'stk_1',
          medicineName: 'Amlodipine',
          dose: '1 Tablet • Sesudah Makan • 2x Sehari',
          scheduleTime: '08:00, 20:00',
          status: 'pending, pending',
          statusDate: '2026-12-02',
          createdAt: DateTime(2026, 12, 1),
          stock: 3,
          stockPerDose: 2,
          refillThreshold: 2,
        );

        expect(med.isLowStock, isFalse);

        // Minum slot 0 → stok 3 - 2 = 1 (menyentuh batas <= 2)
        final taken0 = med.copyWithSlotTaken(0, now: now);
        expect(taken0.slotStatuses, ['taken', 'pending']);
        expect(taken0.stock, 1);
        expect(taken0.isLowStock, isTrue);
        expect(taken0.isOutOfStock, isFalse);

        // Panggil lagi untuk slot 0 yang sudah taken → stok TIDAK berkurang lagi
        final taken0Again = taken0.copyWithSlotTaken(0, now: now);
        expect(taken0Again.stock, 1);

        // Minum slot 1 → stok 1 - 2 di-clamp ke 0
        final taken1 = taken0.copyWithSlotTaken(1, now: now);
        expect(taken1.slotStatuses, ['taken', 'taken']);
        expect(taken1.stock, 0);
        expect(taken1.isOutOfStock, isTrue);
        expect(taken1.isLowStock, isTrue);

        // Isi ulang +10 → stok jadi 10, bukan low stock lagi
        final refilled = taken1.refillStock(10);
        expect(refilled.stock, 10);
        expect(refilled.isLowStock, isFalse);
        expect(refilled.isOutOfStock, isFalse);
      },
    );

    test('estimatedDaysLeft menghitung perkiraan hari sesuai pola jadwal', () {
      final dailyMed = MedicineModel(
        id: 'est_1',
        medicineName: 'Metformin',
        dose: '1 Tablet • Sesudah Makan • 2x Sehari',
        scheduleTime: '08:00, 20:00',
        status: 'pending, pending',
        statusDate: '2026-12-02',
        createdAt: DateTime(2026, 12, 1),
        stock: 10,
        stockPerDose: 1,
      );
      expect(dailyMed.estimatedDaysLeft, 5); // 10 / 2 per hari = 5 hari

      final intervalMed = MedicineModel(
        id: 'est_2',
        medicineName: 'Vitamin',
        dose: '1 Kapsul • Sesudah Makan • 1x Sehari',
        scheduleTime: '08:00',
        status: 'pending',
        statusDate: '2026-12-02',
        createdAt: DateTime(2026, 12, 1),
        scheduleType: MedicineModel.scheduleInterval,
        intervalDays: 2,
        stock: 5,
        stockPerDose: 1,
      );
      expect(intervalMed.estimatedDaysLeft, 10); // 5 / 0.5 per hari = 10 hari
    });
  });
}
