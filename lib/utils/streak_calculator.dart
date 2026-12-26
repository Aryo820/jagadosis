import 'package:aplikasi/models/history_model.dart';
import 'package:aplikasi/models/medicine_model.dart';

/// Satu lencana pencapaian kepatuhan minum obat berdasarkan rekor streak.
class StreakBadge {
  final int targetDays;
  final String title;
  final String subtitle;
  final bool unlocked;

  const StreakBadge({
    required this.targetDays,
    required this.title,
    required this.subtitle,
    required this.unlocked,
  });
}

/// Ringkasan statistik streak dan pencapaian kepatuhan pengguna.
class StreakStats {
  final int currentStreak;
  final int longestStreak;
  final int totalTakenDoses;
  final bool isTodayComplete;
  final bool hasMissedToday;
  final List<StreakBadge> badges;

  const StreakStats({
    required this.currentStreak,
    required this.longestStreak,
    required this.totalTakenDoses,
    required this.isTodayComplete,
    required this.hasMissedToday,
    required this.badges,
  });

  static const StreakStats empty = StreakStats(
    currentStreak: 0,
    longestStreak: 0,
    totalTakenDoses: 0,
    isTodayComplete: false,
    hasMissedToday: false,
    badges: [],
  );

  /// Target pencapaian berikutnya yang belum terbuka, atau null jika semua
  /// lencana sudah tercapai.
  StreakBadge? get nextBadge {
    for (final badge in badges) {
      if (!badge.unlocked) return badge;
    }
    return null;
  }

  /// Jumlah lencana yang sudah berhasil dibuka.
  int get unlockedCount => badges.where((b) => b.unlocked).length;
}

/// Kalkulator pure-Dart untuk menghitung streak kepatuhan harian dan pencapaian.
///
/// Aturan perhitungan:
///   * Suatu hari dihitung **patuh** jika memiliki minimal 1 catatan `'taken'`
///     dan tidak ada satu pun catatan `'missed'`.
///   * Hari berjalan (hari ini) yang masih punya dosis `'pending'` dan belum
///     ada `'missed'` tidak memutus streak dari kemarin; begitu semua jadwal
///     hari ini selesai diminum, streak langsung bertambah +1.
///   * Pada obat dengan jadwal fleksibel (hari tertentu / tiap X hari), hari
///     libur obat (ada obat aktif dalam masa pengobatan, tapi tidak satu pun
///     dijadwalkan hari itu) dilewati tanpa menambah dan tanpa memutus streak.
class StreakCalculator {
  static const List<({int days, String title, String subtitle})> milestones = [
    (days: 1, title: 'Langkah Awal', subtitle: '1 hari patuh'),
    (days: 7, title: 'Minggu Semangat', subtitle: '7 hari berturut-turut'),
    (days: 14, title: 'Dua Minggu', subtitle: '14 hari berturut-turut'),
    (days: 30, title: 'Juara Sebulan', subtitle: '30 hari berturut-turut'),
    (days: 60, title: 'Disiplin Hebat', subtitle: '60 hari berturut-turut'),
  ];

  static StreakStats calculate({
    required List<HistoryModel> histories,
    required List<MedicineModel> medicines,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = MedicineModel.dateOnly(ref);

    final byDay = <DateTime, ({int taken, int missed})>{};
    int totalTakenDoses = 0;

    for (final h in histories) {
      // Abaikan entri dengan waktu rusak (Unix epoch 1970).
      if (h.takenAt.year <= 1970) continue;
      final day = MedicineModel.dateOnly(h.takenAt);
      if (day.isAfter(today)) continue;

      final prev = byDay[day] ?? (taken: 0, missed: 0);
      if (h.status == 'taken') {
        byDay[day] = (taken: prev.taken + 1, missed: prev.missed);
        totalTakenDoses++;
      } else if (h.status == 'missed') {
        byDay[day] = (taken: prev.taken, missed: prev.missed + 1);
      }
    }

    final todayEntry = byDay[today];
    final hasMissedToday = (todayEntry?.missed ?? 0) > 0;

    final activeMedsToday = medicines
        .where((m) => m.isActiveOn(today))
        .toList();
    final bool allSlotsTakenToday;
    if (activeMedsToday.isNotEmpty) {
      allSlotsTakenToday = activeMedsToday.every(
        (m) => m.isStatusForDate(today) && m.isFullyTaken,
      );
    } else {
      allSlotsTakenToday = (todayEntry?.taken ?? 0) > 0 && !hasMissedToday;
    }

    final isTodayComplete =
        !hasMissedToday && allSlotsTakenToday && (todayEntry?.taken ?? 0) > 0;

    DateTime? earliestDay;
    for (final day in byDay.keys) {
      if (earliestDay == null || day.isBefore(earliestDay)) {
        earliestDay = day;
      }
    }

    // Hitung currentStreak dengan berjalan mundur dari hari ini/kemarin.
    int currentStreak = 0;
    if (!hasMissedToday) {
      if (isTodayComplete) {
        currentStreak = 1;
      }
      if (earliestDay != null) {
        DateTime cursor = today.subtract(const Duration(days: 1));
        while (!cursor.isBefore(earliestDay)) {
          final entry = byDay[cursor];
          if (entry != null) {
            if (entry.missed > 0) break;
            if (entry.taken > 0) {
              currentStreak++;
            } else {
              break;
            }
          } else {
            // Hari kosong tanpa catatan: hanya lewati jika memang hari libur
            // dari jadwal obat fleksibel yang sedang aktif pada tanggal itu.
            if (!_isFlexibleRestDay(cursor, medicines)) {
              break;
            }
          }
          cursor = cursor.subtract(const Duration(days: 1));
        }
      }
    }

    // Hitung longestStreak sepanjang riwayat yang tersedia.
    int longestStreak = currentStreak;
    if (earliestDay != null) {
      int running = 0;
      DateTime cursor = earliestDay;
      while (!cursor.isAfter(today)) {
        final isToday = cursor == today;
        final entry = byDay[cursor];
        if (entry != null) {
          if (entry.missed > 0) {
            running = 0;
          } else if (entry.taken > 0) {
            if (!isToday || isTodayComplete) {
              running++;
              if (running > longestStreak) longestStreak = running;
            }
          } else {
            running = 0;
          }
        } else if (!isToday) {
          if (!_isFlexibleRestDay(cursor, medicines)) {
            running = 0;
          }
        }
        cursor = cursor.add(const Duration(days: 1));
      }
    }

    final badges = milestones
        .map(
          (m) => StreakBadge(
            targetDays: m.days,
            title: m.title,
            subtitle: m.subtitle,
            unlocked: longestStreak >= m.days,
          ),
        )
        .toList();

    return StreakStats(
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      totalTakenDoses: totalTakenDoses,
      isTodayComplete: isTodayComplete,
      hasMissedToday: hasMissedToday,
      badges: badges,
    );
  }

  /// Bernilai true jika pada [day] memang ada minimal satu obat yang sedang
  /// dalam masa pengobatan, namun tidak ada satu pun yang dijadwalkan minum
  /// pada hari tersebut (misal Selasa/Rabu untuk obat Senin & Kamis).
  static bool _isFlexibleRestDay(DateTime day, List<MedicineModel> medicines) {
    bool hasAnyOngoingMedicine = false;
    for (final med in medicines) {
      final createdDay = MedicineModel.dateOnly(med.createdAt);
      if (createdDay.isAfter(day)) continue;
      if (!med.isWithinDateRange(day)) continue;
      hasAnyOngoingMedicine = true;
      if (med.isScheduledOnDay(day)) {
        // Ada obat yang seharusnya diminum pada hari ini → bukan hari libur.
        return false;
      }
    }
    return hasAnyOngoingMedicine;
  }
}
