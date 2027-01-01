import 'package:aplikasi/models/history_model.dart';
import 'package:aplikasi/models/medicine_model.dart';
import 'package:aplikasi/utils/streak_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

MedicineModel _dailyMed({
  required DateTime createdAt,
  String status = 'pending',
  String statusDate = '2026-12-02',
  String scheduleTime = '08:00',
}) {
  return MedicineModel(
    id: 'm1',
    medicineName: 'Obat Harian',
    dose: '1 Tablet • Sesudah Makan • 1x Sehari',
    scheduleTime: scheduleTime,
    status: status,
    statusDate: statusDate,
    createdAt: createdAt,
  );
}

HistoryModel _hist(DateTime when, String status) {
  return HistoryModel(
    id: '${when.millisecondsSinceEpoch}_$status',
    medicineName: 'Obat Harian',
    takenAt: when,
    status: status,
  );
}

void main() {
  group('StreakCalculator', () {
    test('riwayat kosong menghasilkan streak 0 dan semua lencana terkunci', () {
      final stats = StreakCalculator.calculate(
        histories: const [],
        medicines: const [],
        now: DateTime(2026, 12, 2, 10, 0),
      );

      expect(stats.currentStreak, 0);
      expect(stats.longestStreak, 0);
      expect(stats.totalTakenDoses, 0);
      expect(stats.unlockedCount, 0);
      expect(stats.nextBadge?.targetDays, 1);
    });

    test(
      'hari ini masih pending tidak memutus streak dari hari sebelumnya',
      () {
        final now = DateTime(2026, 12, 5, 7, 0);
        final med = _dailyMed(
          createdAt: DateTime(2026, 12, 1),
          status: 'pending',
          statusDate: '2026-12-05',
        );

        final histories = [
          _hist(DateTime(2026, 12, 2, 8, 0), 'taken'),
          _hist(DateTime(2026, 12, 3, 8, 0), 'taken'),
          _hist(DateTime(2026, 12, 4, 8, 0), 'taken'),
        ];

        final stats = StreakCalculator.calculate(
          histories: histories,
          medicines: [med],
          now: now,
        );

        expect(stats.currentStreak, 3);
        expect(stats.longestStreak, 3);
        expect(stats.isTodayComplete, isFalse);
        expect(stats.hasMissedToday, isFalse);
        expect(stats.unlockedCount, 1); // Langkah Awal (1 hari)
      },
    );

    test('hari ini selesai menambah streak +1 dan membuka lencana 7 hari', () {
      final now = DateTime(2026, 12, 7, 9, 0);
      final med = _dailyMed(
        createdAt: DateTime(2026, 12, 1),
        status: 'taken',
        statusDate: '2026-12-07',
      );

      final histories = List.generate(
        7,
        (i) => _hist(DateTime(2026, 12, 1 + i, 8, 0), 'taken'),
      );

      final stats = StreakCalculator.calculate(
        histories: histories,
        medicines: [med],
        now: now,
      );

      expect(stats.currentStreak, 7);
      expect(stats.longestStreak, 7);
      expect(stats.isTodayComplete, isTrue);
      expect(stats.unlockedCount, 2); // 1 hari + 7 hari
      expect(stats.nextBadge?.targetDays, 14);
    });

    test(
      '1 dosis missed hari ini memutus currentStreak tapi menjaga longestStreak',
      () {
        final now = DateTime(2026, 12, 5, 10, 0);
        final med = _dailyMed(
          createdAt: DateTime(2026, 12, 1),
          status: 'missed',
          statusDate: '2026-12-05',
        );

        final histories = [
          _hist(DateTime(2026, 12, 1, 8, 0), 'taken'),
          _hist(DateTime(2026, 12, 2, 8, 0), 'taken'),
          _hist(DateTime(2026, 12, 3, 8, 0), 'taken'),
          _hist(DateTime(2026, 12, 4, 8, 0), 'taken'),
          _hist(DateTime(2026, 12, 5, 8, 0), 'missed'),
        ];

        final stats = StreakCalculator.calculate(
          histories: histories,
          medicines: [med],
          now: now,
        );

        expect(stats.currentStreak, 0);
        expect(stats.longestStreak, 4);
        expect(stats.hasMissedToday, isTrue);
      },
    );

    test(
      'hari libur pada jadwal fleksibel (Senin & Kamis) tidak memutus streak',
      () {
        // 2026-12-03 = Kamis, 2026-11-30 = Senin, 2026-11-26 = Kamis
        final now = DateTime(2026, 12, 3, 10, 0);
        final med = MedicineModel(
          id: 'flex',
          medicineName: 'Vitamin D',
          dose: '1 Kapsul • Sesudah Makan • 1x Sehari',
          scheduleTime: '08:00',
          status: 'taken',
          statusDate: '2026-12-03',
          createdAt: DateTime(2026, 11, 20),
          scheduleType: MedicineModel.scheduleSpecificDays,
          scheduleDays: const [1, 4], // Senin & Kamis
        );

        final histories = [
          _hist(DateTime(2026, 11, 26, 8, 0), 'taken'), // Kamis
          _hist(DateTime(2026, 11, 30, 8, 0), 'taken'), // Senin
          _hist(DateTime(2026, 12, 3, 8, 0), 'taken'), // Kamis (hari ini)
        ];

        final stats = StreakCalculator.calculate(
          histories: histories,
          medicines: [med],
          now: now,
        );

        expect(stats.currentStreak, 3);
        expect(stats.longestStreak, 3);
        expect(stats.isTodayComplete, isTrue);
      },
    );
  });
}
