import 'dart:async';
import 'dart:developer';

import 'package:alarm/alarm.dart';
import 'package:aplikasi/database/preference_handler.dart';
import 'package:aplikasi/models/history_model.dart';
import 'package:aplikasi/models/medicine_model.dart';
import 'package:aplikasi/repositories/history_repository.dart';
import 'package:aplikasi/repositories/medicine_repository.dart';
import 'package:aplikasi/services/alarm_service.dart';
import 'package:aplikasi/services/medicine_events.dart';
import 'package:aplikasi/services/notification_service.dart';
import 'package:aplikasi/utils/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Tampilan layar penuh yang muncul saat alarm obat berbunyi. Gayanya mengikuti
/// desain JagaDosis: kartu terang berisi nama obat, dosis, dan waktu (diambil
/// dari id alarm yang berbunyi), dengan lonceng berdenyut dan overlay sukses
/// setelah dosis dikonfirmasi.
///
/// Dibuka lewat listener Alarm.ringing di main.dart. Menutup diam-diam diblokir
/// (lihat [PopScope] di bawah): dosis yang sedang berbunyi hanya bisa
/// diselesaikan lewat "Sudah Minum" atau "Tunda", tidak bisa di-swipe.
class AlarmRingPage extends StatefulWidget {
  const AlarmRingPage({super.key, required this.settings});

  /// Alarm yang sedang berbunyi. Nama obat dan waktunya dibawa di judul/isi
  /// notifikasi, dipakai sebagai cadangan kalau obatnya sudah tidak bisa
  /// ditemukan lagi (misal dihapus saat alarm berbunyi).
  final AlarmSettings settings;

  @override
  State<AlarmRingPage> createState() => _AlarmRingPageState();
}

class _AlarmRingPageState extends State<AlarmRingPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  /// Berapa lama alarm berdering sebelum menyerah: alarm berhenti otomatis dan
  /// dosis ditandai 'missed', supaya alarm yang tidak dijawab tidak berdering
  /// selamanya.
  static const Duration _autoStopAfter = Duration(minutes: 1);

  /// Dosis di balik alarm ini, atau null selama masih dimuat / tidak ditemukan.
  MedicineModel? _medicine;
  int _timeIndex = 0;
  bool _resolved = false;

  /// Bernilai true setelah dosis dikonfirmasi; memunculkan overlay sukses.
  bool _taken = false;

  /// Menjaga tiga aksi terminal (taken / snooze / auto-miss) agar tap manual
  /// yang terjadi tepat saat timer auto-stop menyala hanya dijalankan sekali.
  bool _finalizing = false;

  /// Menghitung mundur countdown auto-stop tiap satu detik; memicu auto-miss
  /// saat mencapai nol. Dibatalkan begitu user beraksi atau halaman ditutup.
  Timer? _autoStopTimer;
  int _remainingSeconds = _autoStopAfter.inSeconds;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _resolveDose();
    _startAutoStopCountdown();
  }

  /// Memulai hitung mundur per detik yang menghentikan alarm otomatis saat
  /// mencapai nol, lalu menandai dosis sebagai terlewat (missed).
  void _startAutoStopCountdown() {
    _autoStopTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _remainingSeconds--);
      if (_remainingSeconds <= 0) {
        timer.cancel();
        _onAutoMissed();
      }
    });
  }

  /// Sisa waktu auto-stop dalam format "m:ss" untuk teks hitung mundur.
  String get _countdownLabel {
    final s = _remainingSeconds.clamp(0, _autoStopAfter.inSeconds);
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  /// Mencari obat + slot dosis mana yang berbunyi supaya kartu bisa menampilkan
  /// data asli. Kalau gagal, tampilan memakai teks notifikasi alarm.
  Future<void> _resolveDose() async {
    final resolved = await AlarmService().resolveSlot(widget.settings.id);
    if (!mounted) return;
    setState(() {
      _medicine = resolved?.medicine;
      _timeIndex = resolved?.timeIndex ?? 0;
      _resolved = true;
    });
  }

  @override
  void dispose() {
    _autoStopTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  /// Mengonfirmasi dosis: menandai slot 'taken', mencatat riwayat, menghentikan
  /// alarm, memasang lagi alarm untuk jadwal berikutnya, lalu menampilkan
  /// overlay sukses. Sama seperti _markSlotAsTaken di home_page.dart supaya
  /// dashboard dan riwayat tetap konsisten, baik dosis dikonfirmasi dari alarm
  /// maupun dari dalam aplikasi.
  Future<void> _onTaken() async {
    if (_finalizing) return;
    _finalizing = true;
    _autoStopTimer?.cancel();

    final medicine = _medicine;
    if (medicine != null) {
      // Penulisan data bisa gagal (mis. permission-denied atau gangguan
      // jaringan). Apa pun hasilnya, alarm HARUS tetap dihentikan di
      // bawah — kalau tidak, exception di sini membuat alarm berbunyi terus
      // sementara kedua tombol sudah terkunci oleh _finalizing.
      try {
        final updated = medicine.copyWithSlotTaken(_timeIndex);
        await MedicineRepository().updateMedicine(updated);

        final now = DateTime.now();
        await HistoryRepository().addHistory(
          HistoryModel(
            id: '${now.millisecondsSinceEpoch}_${medicine.id}_$_timeIndex',
            medicineName: medicine.medicineName,
            takenAt: now,
            status: 'taken',
          ),
        );

        // Beri tahu layar yang sedang terbuka (mis. "jadwal terdekat" di HomePage)
        // agar refresh, sehingga dosis langsung hilang dari jadwal tanpa perlu
        // pindah tab.
        notifyMedicineDataChanged();

        // Hentikan alarm lalu pasang lagi untuk jadwal obat berikutnya berdasarkan
        // jadwal aslinya. Memakai jadwal (bukan ringing.dateTime + 1 hari) membuat
        // alarm hari berikutnya tetap di jam yang benar walau tadi sempat ditunda.
        await Alarm.stop(widget.settings.id);
        await NotificationService().scheduleForMedicine(updated);
        await NotificationService().notifyLowStockIfNeeded(updated);
      } catch (e) {
        log('AlarmRingPage: _onTaken failed to record dose: $e');
        await Alarm.stop(widget.settings.id);
      }
    } else {
      // Obat dihapus saat alarm berbunyi: cukup hentikan saja. Sisa alarm yang
      // menggantung akan dibersihkan oleh rescheduleAll berikutnya (saat
      // aplikasi dibuka/dilanjutkan).
      await Alarm.stop(widget.settings.id);
    }

    if (mounted) setState(() => _taken = true);
  }

  Future<void> _onSnooze() async {
    if (_finalizing) return;
    _finalizing = true;
    _autoStopTimer?.cancel();

    final minutes = PreferenceHandler.notificationSnooze;
    await AlarmService().snooze(widget.settings, Duration(minutes: minutes));
    if (mounted) Navigator.of(context).pop();
  }

  /// Dijalankan saat hitung mundur auto-stop habis tanpa ada aksi user:
  /// mematikan alarm, mencatat dosis sebagai terlewat (missed), memasang lagi
  /// alarm untuk besok, dan menutup layar. Sama seperti [_onTaken] tapi menulis
  /// status 'missed'.
  Future<void> _onAutoMissed() async {
    if (_finalizing) return;
    _finalizing = true;
    _autoStopTimer?.cancel();

    final medicine = _medicine;
    if (medicine != null) {
      // Sama seperti _onTaken: kegagalan tulis tidak boleh mencegah alarm
      // dihentikan, apalagi di jalur otomatis ini yang berjalan tanpa pengguna.
      try {
        final updated = medicine.copyWithSlotStatus(_timeIndex, 'missed');
        await MedicineRepository().updateMedicine(updated);

        final now = DateTime.now();
        await HistoryRepository().addHistory(
          HistoryModel(
            id: '${now.millisecondsSinceEpoch}_${medicine.id}_$_timeIndex',
            medicineName: medicine.medicineName,
            takenAt: now,
            status: 'missed',
          ),
        );

        notifyMedicineDataChanged();

        await Alarm.stop(widget.settings.id);
        await NotificationService().scheduleForMedicine(updated);
      } catch (e) {
        log('AlarmRingPage: _onAutoMissed failed to record dose: $e');
        await Alarm.stop(widget.settings.id);
      }
    } else {
      await Alarm.stop(widget.settings.id);
    }

    if (mounted) Navigator.of(context).pop();
  }

  // --- Bagian dosis hasil pecahan dari string gabungan `dose` milik obat.
  // Cara pecahnya sama dengan yang dipakai di halaman home:
  //   Lama: "500 mg • Tablet • Sesudah Makan • 1x Sehari" (4 bagian)
  //   Baru: "500 Tablet • Sesudah Makan • 1x Sehari"      (3 bagian)

  List<String> get _doseParts => (_medicine?.dose ?? '').split(' • ');
  bool get _isOldFormat => _doseParts.length >= 4;

  String get _dosage =>
      _doseParts.isNotEmpty ? _doseParts.first : (_medicine?.dose ?? '');

  String get _form => _isOldFormat ? _doseParts[1] : '';

  String get _relation => _isOldFormat
      ? _doseParts[2]
      : (_doseParts.length > 1 ? _doseParts[1] : '');

  /// Jam dosis untuk slot ini, mis. "08:00". Memakai jam terjadwal dari alarm
  /// sebagai cadangan kalau obatnya tidak bisa ditemukan.
  String get _timeLabel {
    final times = _medicine?.scheduleTimes ?? const [];
    if (_timeIndex >= 0 && _timeIndex < times.length) return times[_timeIndex];
    final dt = widget.settings.dateTime;
    return '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }

  /// Nama obat untuk kartu; memakai isi judul notifikasi sebagai cadangan.
  String get _medicineName =>
      _medicine?.medicineName ?? (_resolved ? 'Obat Anda' : '');

  /// Subjudul di bawah nama: dosis + aturan makan bila tersedia.
  String get _doseSubtitle {
    if (_medicine == null) return widget.settings.notificationSettings.body;
    final buffer = StringBuffer(_dosage);
    if (_relation.isNotEmpty) buffer.write(' • $_relation');
    return buffer.toString();
  }

  /// Nilai yang tampil di kotak "Dosis", mis. "1 Tablet" atau dosis apa adanya.
  String get _dosisValue => _form.isNotEmpty ? '1 $_form' : _dosage;

  IconData get _medIcon {
    final check = (_form.isNotEmpty ? _form : _dosage).toLowerCase();
    if (check.contains('kapsul')) return Icons.healing_rounded;
    if (check.contains('sirup') ||
        check.contains('sendok') ||
        check.contains('ml')) {
      return Icons.vaccines_rounded;
    }
    return Icons.medication_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final snoozeMinutes = PreferenceHandler.notificationSnooze;

    // Blokir tombol back perangkat: alarm harus dihentikan atau ditunda lewat
    // tombol, tidak boleh ditutup diam-diam selagi masih berbunyi.
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.backgroundBlue, Color(0xFFE6E8F1)],
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                _buildContent(snoozeMinutes),
                if (_taken) _buildSuccessOverlay(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(int snoozeMinutes) {
    return Column(
      children: [
        // Judul brand
        SizedBox(
          height: 64,
          child: Center(
            child: Text(
              'JagaDosis',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.medicalBlue,
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              children: [
                // Lonceng berdenyut
                ScaleTransition(
                  scale: Tween<double>(begin: 1.0, end: 1.06).animate(
                    CurvedAnimation(
                      parent: _pulseController,
                      curve: Curves.easeInOut,
                    ),
                  ),
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.medicalBlue.withAlpha(50),
                          blurRadius: 20,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.notifications_active_rounded,
                      color: AppColors.medicalBlue,
                      size: 44,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Waktunya Minum Obat!',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AppColors.medicalBlue,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Jangan lupa untuk menjaga kesehatan Anda hari ini.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    color: AppColors.textGrey,
                  ),
                ),
                const SizedBox(height: 28),
                _buildMedicineCard(),
                const SizedBox(height: 28),
                _buildActions(snoozeMinutes),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMedicineCard() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 400),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.outlineVariant.withAlpha(60)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(12),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Garis atas kartu
          Container(height: 12, color: AppColors.medicalBlue),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.backgroundBlue,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(_medIcon, color: AppColors.medicalBlue, size: 36),
                ),
                const SizedBox(height: 16),
                if (!_resolved)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: CircularProgressIndicator(),
                  )
                else ...[
                  Text(
                    _medicineName,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _doseSubtitle,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _buildInfoTile(
                        icon: Icons.medication_rounded,
                        label: 'DOSIS',
                        value: _resolved && _dosisValue.isNotEmpty
                            ? _dosisValue
                            : '-',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildInfoTile(
                        icon: Icons.schedule_rounded,
                        label: 'WAKTU',
                        value: '$_timeLabel WIB',
                      ),
                    ),
                  ],
                ),
                if (_resolved &&
                    _medicine != null &&
                    _medicine!.tracksStock) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _medicine!.isLowStock
                          ? Colors.orange.withAlpha(24)
                          : AppColors.backgroundBlue,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          size: 14,
                          color: _medicine!.isOutOfStock
                              ? Colors.redAccent
                              : _medicine!.isLowStock
                              ? Colors.orange.shade800
                              : AppColors.textGrey,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _medicine!.isOutOfStock
                              ? 'Stok habis'
                              : 'Sisa stok: ${_medicine!.stock}',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _medicine!.isOutOfStock
                                ? Colors.redAccent
                                : _medicine!.isLowStock
                                ? Colors.orange.shade800
                                : AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.backgroundBlue,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.medicalBlue, size: 22),
          const SizedBox(height: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textGrey,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(int snoozeMinutes) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Column(
        children: [
          // Tombol utama: sudah minum
          SizedBox(
            width: double.infinity,
            height: 72,
            child: ElevatedButton.icon(
              onPressed: _onTaken,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.wellnessGreen,
                foregroundColor: Colors.white,
                elevation: 4,
                shadowColor: AppColors.wellnessGreen.withAlpha(80),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              icon: const Icon(Icons.check_circle_rounded, size: 28),
              label: Text(
                'Sudah Minum',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Tombol kedua: tunda
          SizedBox(
            width: double.infinity,
            height: 60,
            child: OutlinedButton.icon(
              onPressed: _onSnooze,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.medicalBlue,
                side: const BorderSide(color: AppColors.medicalBlue, width: 2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              icon: const Icon(Icons.snooze_rounded),
              label: Text(
                'Tunda $snoozeMinutes Menit',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            "Menekan 'Sudah Minum' akan mencatat riwayat hari ini.",
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 12, color: AppColors.textGrey),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.timer_outlined,
                size: 14,
                color: AppColors.textGrey,
              ),
              const SizedBox(width: 4),
              Text(
                'Alarm berhenti otomatis dalam $_countdownLabel',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textGrey,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessOverlay() {
    return Positioned.fill(
      child: Container(
        color: AppColors.backgroundBlue.withAlpha(245),
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 128,
              height: 128,
              decoration: const BoxDecoration(
                color: AppColors.wellnessGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.done_all_rounded,
                color: Colors.white,
                size: 68,
              ),
            ),
            const SizedBox(height: 32),
            Text(
              'Hebat! Obat Diminum',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppColors.medicalBlue,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Data Anda telah diperbarui. Tetap sehat bersama JagaDosis!',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 15, color: AppColors.textGrey),
            ),
            const SizedBox(height: 40),
            SizedBox(
              height: 56,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.medicalBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: Text(
                  'Kembali ke Beranda',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
