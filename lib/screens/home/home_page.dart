import 'package:aplikasi/database/preference_handler.dart';
import 'package:aplikasi/models/history_model.dart';
import 'package:aplikasi/models/medicine_model.dart';
import 'package:aplikasi/repositories/history_repository.dart';
import 'package:aplikasi/repositories/medicine_repository.dart';
import 'package:aplikasi/services/medicine_events.dart';
import 'package:aplikasi/services/notification_service.dart';
import 'package:aplikasi/utils/app_colors.dart';
import 'package:aplikasi/utils/streak_calculator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class HomeDoseSlot {
  final MedicineModel medicine;
  final int timeIndex;
  final String time; // format jam "HH:mm"
  final String status;

  const HomeDoseSlot({
    required this.medicine,
    required this.timeIndex,
    required this.time,
    required this.status,
  });

  int? get minutesOfDay {
    final parts = time.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return hour * 60 + minute;
  }
}

class HomeScheduleSummary {
  final int activeTodayCount;
  final int totalSlotsToday;
  final int adherencePercent;
  final HomeDoseSlot? nextPendingSlot;
  final List<MedicineModel> lowStockMedicines;

  const HomeScheduleSummary({
    required this.activeTodayCount,
    required this.totalSlotsToday,
    required this.adherencePercent,
    required this.nextPendingSlot,
    required this.lowStockMedicines,
  });
}

bool shouldBackfillMissedOnDate(MedicineModel med, DateTime backfillDate) {
  return med.isActiveOn(backfillDate);
}

HomeScheduleSummary computeHomeScheduleSummary(
  List<MedicineModel> medicines, {
  DateTime? now,
}) {
  final ref = now ?? DateTime.now();
  final today = MedicineModel.dateOnly(ref);
  final activeToday = medicines.where((m) => m.isActiveOn(today)).toList();

  final slots = <HomeDoseSlot>[];
  for (final med in activeToday) {
    final times = med.scheduleTimes;
    final statuses = med.slotStatuses;
    for (int i = 0; i < times.length; i++) {
      slots.add(
        HomeDoseSlot(
          medicine: med,
          timeIndex: i,
          time: times[i],
          status: i < statuses.length ? statuses[i] : 'pending',
        ),
      );
    }
  }

  int takenCount = 0;
  HomeDoseSlot? nextPending;
  for (final slot in slots) {
    if (slot.status == 'taken') {
      takenCount++;
    } else if (slot.status == 'pending') {
      if (nextPending == null ||
          (slot.minutesOfDay ?? 0) < (nextPending.minutesOfDay ?? 0)) {
        nextPending = slot;
      }
    }
  }

  final totalCount = slots.length;
  final adherence = totalCount == 0
      ? 0
      : ((takenCount / totalCount) * 100).round();

  final lowStock = medicines
      .where((m) => !m.isExpired(today) && m.isLowStock)
      .toList();

  return HomeScheduleSummary(
    activeTodayCount: activeToday.length,
    totalSlotsToday: totalCount,
    adherencePercent: adherence,
    nextPendingSlot: nextPending,
    lowStockMedicines: lowStock,
  );
}

class HomePage extends StatefulWidget {
  final VoidCallback? onAddMedTap;
  final VoidCallback? onHistoryTap;
  final VoidCallback? onFamilyTap;

  const HomePage({
    super.key,
    this.onAddMedTap,
    this.onHistoryTap,
    this.onFamilyTap,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final MedicineRepository _medicineRepo = MedicineRepository();
  final HistoryRepository _historyRepo = HistoryRepository();

  List<MedicineModel> _medicines = [];
  List<MedicineModel> _lowStockMedicines = [];
  bool _isLoading = true;
  int _activeTodayCount = 0;
  HomeDoseSlot? _nextPendingSlot;
  int _adherencePercent = 0;
  StreakStats _streakStats = StreakStats.empty;

  @override
  void initState() {
    super.initState();
    _loadData();
    // Muat ulang saat sebuah dosis dikonfirmasi dari tempat lain (mis. layar
    // alarm berbunyi) supaya jadwal ikut ter-update tanpa perlu pindah tab.
    medicineDataRevision.addListener(_onMedicineDataChanged);
  }

  @override
  void dispose() {
    medicineDataRevision.removeListener(_onMedicineDataChanged);
    super.dispose();
  }

  void _onMedicineDataChanged() {
    if (mounted) _loadData();
  }

  bool _shouldMarkMissed(String hhmm, DateTime createdAt) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return false;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return false;

    final now = DateTime.now();
    final slotToday = DateTime(now.year, now.month, now.day, hour, minute);

    return slotToday.isBefore(now) && !slotToday.isBefore(createdAt);
  }

  Future<void> _checkAndMarkMissed(List<MedicineModel> medicines) async {
    final today = MedicineModel.dateOnly(DateTime.now());
    for (final med in medicines) {
      if (!med.isActiveOn(today)) continue;

      final statuses = med.slotStatuses;
      final times = med.scheduleTimes;
      bool changed = false;

      for (int i = 0; i < times.length; i++) {
        if (statuses[i] == 'pending' &&
            _shouldMarkMissed(times[i], med.createdAt)) {
          statuses[i] = 'missed';
          changed = true;

          // Ambil jam dan menit dari jadwal obat
          final parts = times[i].split(':');
          final hour = int.tryParse(parts[0]) ?? 0;
          final minute = int.tryParse(parts[1]) ?? 0;

          final now = DateTime.now();
          // Buat tanggal dan jam sesuai jadwal obat yang terlewat
          final scheduleTime = DateTime(
            now.year,
            now.month,
            now.day,
            hour,
            minute,
          );

          final history = HistoryModel(
            id: '${now.millisecondsSinceEpoch}_${med.id}_$i',
            medicineName: med.medicineName,
            takenAt: scheduleTime, // Gunakan waktu jadwal, bukan DateTime.now()
            status: 'missed',
          );
          await _historyRepo.addHistory(history);
        }
      }

      if (changed) {
        await _medicineRepo.updateMedicine(
          med.copyWith(status: MedicineModel.joinStatuses(statuses)),
        );
      }
    }
  }

  Future<List<MedicineModel>> _rollOverOldStatuses(
    List<MedicineModel> medicines,
  ) async {
    final today = MedicineModel.dateKey(DateTime.now());
    final todayDate = DateTime.tryParse(today);
    final updatedMedicines = <MedicineModel>[];

    for (final med in medicines) {
      if (med.statusDate == today) {
        updatedMedicines.add(med);
        continue;
      }

      final statusDate = DateTime.tryParse(med.statusDate);
      final shouldBackfillMissedHistory =
          statusDate != null &&
          todayDate != null &&
          statusDate.isBefore(todayDate) &&
          med.statusDate !=
              MedicineModel.dateKey(DateTime.fromMillisecondsSinceEpoch(0)) &&
          shouldBackfillMissedOnDate(med, statusDate);
      final times = med.scheduleTimes;
      final statuses = med.slotStatuses;

      // Hanya berisi nilai (non-null) bila memang perlu mengisi ulang riwayat
      // terlewat. Pengecekan null di bawah sekaligus melewati kasus yang tidak
      // perlu diisi ulang dan menjadikan tanggal ini siap dipakai sebagai DateTime.
      final backfillDate = shouldBackfillMissedHistory ? statusDate : null;

      for (int i = 0; i < times.length; i++) {
        if (statuses[i] != 'pending' || backfillDate == null) {
          continue;
        }

        final parts = times[i].split(':');
        if (parts.length != 2) continue;

        final hour = int.tryParse(parts[0]);
        final minute = int.tryParse(parts[1]);
        if (hour == null || minute == null) continue;

        final missedAt = DateTime(
          backfillDate.year,
          backfillDate.month,
          backfillDate.day,
          hour,
          minute,
        );
        if (missedAt.isBefore(med.createdAt)) continue;

        final history = HistoryModel(
          id: '${missedAt.millisecondsSinceEpoch}_${med.id}_$i',
          medicineName: med.medicineName,
          takenAt: missedAt,
          status: 'missed',
        );
        await _historyRepo.addHistory(history);
      }

      final resetMedicine = med.resetDailyStatus();
      await _medicineRepo.updateMedicine(resetMedicine);
      updatedMedicines.add(resetMedicine);
    }

    return updatedMedicines;
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final rawList = await _medicineRepo.getAllMedicines();
      final todayList = await _rollOverOldStatuses(rawList);
      await _checkAndMarkMissed(todayList);

      final list = await _medicineRepo.getAllMedicines();
      final summary = computeHomeScheduleSummary(list);

      StreakStats streak = _streakStats;
      try {
        final recentHistories = await _historyRepo.getHistoriesSince(
          DateTime.now().subtract(const Duration(days: 90)),
        );
        streak = StreakCalculator.calculate(
          histories: recentHistories,
          medicines: list,
        );
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _medicines = list;
        _activeTodayCount = summary.activeTodayCount;
        _nextPendingSlot = summary.nextPendingSlot;
        _adherencePercent = summary.adherencePercent;
        _lowStockMedicines = summary.lowStockMedicines;
        _streakStats = streak;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _markSlotAsTaken(HomeDoseSlot slot) async {
    // 1. Perbarui status slot ini + kurangi stok (idempoten).
    final updatedMed = slot.medicine.copyWithSlotTaken(slot.timeIndex);
    await _medicineRepo.updateMedicine(updatedMed);

    // 2. Tambahkan catatan ke tabel riwayat.
    final now = DateTime.now();
    final history = HistoryModel(
      id: '${now.millisecondsSinceEpoch}_${slot.medicine.id}_${slot.timeIndex}',
      medicineName: slot.medicine.medicineName,
      takenAt: now,
      status: 'taken',
    );
    await _historyRepo.addHistory(history);

    // 3. Pasang ulang alarm & pra-pengingat serta cek peringatan stok menipis.
    await NotificationService().scheduleForMedicine(updatedMed);
    await NotificationService().notifyLowStockIfNeeded(updatedMed);

    // 4. Muat ulang tampilan
    await _loadData();

    if (!mounted) return;
    final String stockSuffix;
    if (updatedMed.tracksStock && updatedMed.isOutOfStock) {
      stockSuffix = ' • Stok habis!';
    } else if (updatedMed.tracksStock && updatedMed.isLowStock) {
      stockSuffix = ' • Sisa stok ${updatedMed.stock}';
    } else {
      stockSuffix = '';
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${slot.medicine.medicineName} (${slot.time}) berhasil diminum!$stockSuffix',
        ),
        backgroundColor: AppColors.wellnessGreen,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// Memformat tanggal hari ini dalam format Bahasa Indonesia.
  String _getFormattedDate() {
    final now = DateTime.now();
    const days = [
      'Minggu',
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
    ];
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return '${days[now.weekday % 7]}, ${now.day} ${months[now.month - 1]} ${now.year}';
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) {
      return 'Pagi';
    } else if (hour < 15) {
      return 'Siang';
    } else if (hour < 18) {
      return 'Sore';
    } else {
      return 'Malam';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundBlue,
      body: RefreshIndicator(
        onRefresh: _loadData,
        color: AppColors.medicalBlue,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Bagian sapaan
              const SizedBox(height: 8.0),
              Text(
                'Selamat ${_getGreeting()}, ${PreferenceHandler.userName}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 24.0,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 2.0),
              Text(
                _getFormattedDate(),
                style: GoogleFonts.inter(
                  fontSize: 14.0,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textGrey,
                ),
              ),
              const SizedBox(height: 20.0),

              // Bagian progres kepatuhan
              Container(
                padding: const EdgeInsets.all(20.0),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.circular(16.0),
                  border: Border.all(
                    color: AppColors.outlineVariant.withAlpha(50),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(10),
                      blurRadius: 16.0,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kepatuhan Hari Ini',
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.bold,
                              fontSize: 16.0,
                              color: AppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 2.0),
                          Text(
                            _activeTodayCount == 0 && _medicines.isNotEmpty
                                ? 'Tidak ada jadwal obat untuk hari ini.'
                                : _adherencePercent == 100
                                ? 'Kepatuhan Anda sempurna hari ini!'
                                : 'Bagus, mari minum obat tepat waktu!',
                            style: GoogleFonts.inter(
                              fontSize: 12.0,
                              color: AppColors.textGrey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12.0),
                    // Lingkaran progres
                    SizedBox(
                      width: 64.0,
                      height: 64.0,
                      child: Stack(
                        children: [
                          Center(
                            child: SizedBox(
                              width: 56.0,
                              height: 56.0,
                              child: CircularProgressIndicator(
                                value: _adherencePercent / 100.0,
                                backgroundColor: AppColors.outlineVariant
                                    .withAlpha(60),
                                color: AppColors.wellnessGreen,
                                strokeWidth: 5.5,
                              ),
                            ),
                          ),
                          Center(
                            child: Text(
                              '$_adherencePercent%',
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.0,
                                color: AppColors.wellnessGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12.0),

              // Strip Streak Kepatuhan (ketuk untuk melihat pencapaian di Riwayat)
              _buildStreakBanner(),

              if (_lowStockMedicines.isNotEmpty) ...[
                const SizedBox(height: 12.0),
                _buildLowStockBanner(),
              ],
              const SizedBox(height: 24.0),

              // Kartu jadwal hari ini (pengingat berikutnya)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Jadwal Terdekat',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.bold,
                      fontSize: 18.0,
                      color: AppColors.textDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12.0),

              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 40.0),
                    child: CircularProgressIndicator(
                      color: AppColors.medicalBlue,
                    ),
                  ),
                )
              else if (_medicines.isEmpty)
                _buildNoMedicinesCard()
              else if (_activeTodayCount == 0)
                _buildRestDayCard()
              else if (_nextPendingSlot == null)
                _buildAllTakenCard()
              else
                _buildPendingMedCard(_nextPendingSlot!),

              const SizedBox(height: 24.0),
            ],
          ),
        ),
      ),
    );
  }

  /// Kartu yang ditampilkan saat belum ada obat yang ditambahkan.
  Widget _buildNoMedicinesCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: AppColors.outlineVariant.withAlpha(100)),
      ),
      padding: const EdgeInsets.all(20.0),
      child: Column(
        children: [
          const Icon(
            Icons.medical_services_outlined,
            size: 40.0,
            color: AppColors.textGrey,
          ),
          const SizedBox(height: 12.0),
          Text(
            'Belum Ada Jadwal Obat',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16.0,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6.0),
          Text(
            'Silakan tambahkan jadwal obat Anda terlebih dahulu di menu Meds.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 12.0, color: AppColors.textGrey),
          ),
          const SizedBox(height: 16.0),
          ElevatedButton(
            onPressed: widget.onAddMedTap,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.medicalBlue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8.0),
              ),
            ),
            child: const Text('Tambah Obat'),
          ),
        ],
      ),
    );
  }

  Widget _buildStreakBanner() {
    const flameColor = Color(0xFFE65100);
    final streak = _streakStats.currentStreak;
    final longest = _streakStats.longestStreak;

    return InkWell(
      onTap: widget.onHistoryTap,
      borderRadius: BorderRadius.circular(14.0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(14.0),
          border: Border.all(
            color: streak > 0
                ? flameColor.withAlpha(70)
                : AppColors.outlineVariant.withAlpha(60),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38.0,
              height: 38.0,
              decoration: BoxDecoration(
                color: (streak > 0 ? flameColor : AppColors.textGrey).withAlpha(
                  24,
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.local_fire_department_rounded,
                color: streak > 0 ? flameColor : AppColors.textGrey,
                size: 22.0,
              ),
            ),
            const SizedBox(width: 12.0),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    streak > 0
                        ? '$streak Hari Beruntun'
                        : 'Mulai Streak Hari Ini',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14.0,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    longest > 0
                        ? 'Rekor terbaik: $longest hari • ${_streakStats.unlockedCount} lencana'
                        : 'Minum obat tepat waktu untuk membuka lencana.',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textGrey,
              size: 20.0,
            ),
          ],
        ),
      ),
    );
  }

  /// Banner peringatan stok menipis atau habis untuk obat aktif.
  Widget _buildLowStockBanner() {
    final hasEmpty = _lowStockMedicines.any((m) => m.isOutOfStock);
    final accent = hasEmpty ? Colors.redAccent : Colors.orange.shade800;
    final previewNames = _lowStockMedicines
        .take(2)
        .map((m) => '${m.medicineName} (${m.stock ?? 0})')
        .join(', ');
    final extra = _lowStockMedicines.length > 2
        ? ' +${_lowStockMedicines.length - 2} lainnya'
        : '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      decoration: BoxDecoration(
        color: accent.withAlpha(18),
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(color: accent.withAlpha(70)),
      ),
      child: Row(
        children: [
          Icon(
            hasEmpty ? Icons.warning_amber_rounded : Icons.inventory_2_outlined,
            color: accent,
            size: 22.0,
          ),
          const SizedBox(width: 12.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasEmpty ? 'Ada Stok Obat Habis' : 'Stok Obat Menipis',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 2.0),
                Text(
                  '$previewNames$extra',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: AppColors.textGrey,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: widget.onAddMedTap,
            style: TextButton.styleFrom(
              foregroundColor: accent,
              padding: const EdgeInsets.symmetric(horizontal: 10.0),
            ),
            child: Text(
              'Cek Stok',
              style: GoogleFonts.inter(
                fontSize: 12.0,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRestDayCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: AppColors.outlineVariant.withAlpha(100)),
      ),
      padding: const EdgeInsets.all(20.0),
      child: Column(
        children: [
          const Icon(
            Icons.event_available_rounded,
            size: 42.0,
            color: AppColors.medicalBlue,
          ),
          const SizedBox(height: 12.0),
          Text(
            'Tidak Ada Jadwal Hari Ini',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16.0,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6.0),
          Text(
            'Semua obat Anda sedang libur jadwal hari ini, belum dimulai, atau sudah selesai pengobatannya.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 12.0, color: AppColors.textGrey),
          ),
        ],
      ),
    );
  }

  /// Kartu yang ditampilkan saat semua obat terjadwal sudah ditandai diminum.
  Widget _buildAllTakenCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: AppColors.outlineVariant.withAlpha(100)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(5),
            blurRadius: 10.0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20.0),
      child: Column(
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 44.0,
            color: AppColors.wellnessGreen,
          ),
          const SizedBox(height: 12.0),
          Text(
            'Semua Obat Hari Ini Selesai!',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16.0,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6.0),
          Text(
            'Luar biasa! Anda telah meminum semua obat terjadwal Anda untuk hari ini.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 12.0, color: AppColors.textGrey),
          ),
        ],
      ),
    );
  }

  /// Kartu yang menampilkan detail slot dosis berikutnya yang masih pending.
  Widget _buildPendingMedCard(HomeDoseSlot slot) {
    final medicine = slot.medicine;
    final parts = medicine.dose.split(' • ');
    final isOldFormat = parts.length >= 4;

    final dosage = parts.isNotEmpty ? parts[0] : medicine.dose;
    final form = isOldFormat ? parts[1] : '';
    final relation = isOldFormat
        ? parts[2]
        : (parts.length > 1 ? parts[1] : '');

    IconData icon = Icons.medication_rounded;
    final checkText = (form.isNotEmpty ? form : dosage).toLowerCase();
    if (checkText.contains('kapsul')) {
      icon = Icons.healing_rounded;
    } else if (checkText.contains('sirup') ||
        checkText.contains('sendok') ||
        checkText.contains('ml')) {
      icon = Icons.vaccines_rounded;
    }

    final doseInfo = isOldFormat
        ? '$dosage${form.isNotEmpty ? ' • 1 $form' : ''}${relation.isNotEmpty ? ' • $relation' : ''}'
        : '$dosage${relation.isNotEmpty ? ' • $relation' : ''}';
    final remainingDays = medicine.remainingDays();

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.medicalBlue,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.medicalBlue.withAlpha(60),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48.0,
            height: 48.0,
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite.withAlpha(50),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.surfaceWhite, size: 28.0),
          ),
          const SizedBox(width: 16.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  medicine.medicineName,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 18.0,
                    fontWeight: FontWeight.bold,
                    color: AppColors.surfaceWhite,
                  ),
                ),
                const SizedBox(height: 4.0),
                Text(
                  'Dosis: $doseInfo',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    color: AppColors.surfaceWhite.withAlpha(200),
                  ),
                ),
                const SizedBox(height: 12.0),
                Wrap(
                  spacing: 8.0,
                  runSpacing: 6.0,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 16.0,
                          color: AppColors.surfaceWhite,
                        ),
                        const SizedBox(width: 6.0),
                        Text(
                          slot.time,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16.0,
                            fontWeight: FontWeight.bold,
                            color: AppColors.surfaceWhite,
                          ),
                        ),
                      ],
                    ),
                    if (medicine.tracksStock)
                      _buildCardMetaPill(
                        medicine.isOutOfStock
                            ? 'Stok habis'
                            : 'Sisa ${medicine.stock}',
                      ),
                    if (remainingDays != null)
                      _buildCardMetaPill('Sisa ${remainingDays}h'),
                  ],
                ),
                const SizedBox(height: 20.0),
                SizedBox(
                  width: double.infinity,
                  height: 48.0,
                  child: ElevatedButton.icon(
                    onPressed: () => _markSlotAsTaken(slot),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.surfaceWhite,
                      foregroundColor: AppColors.medicalBlue,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.0),
                      ),
                    ),
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: Text(
                      'Tandai Sudah Diminum',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardMetaPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite.withAlpha(40),
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 11.0,
          fontWeight: FontWeight.w600,
          color: AppColors.surfaceWhite,
        ),
      ),
    );
  }
}
