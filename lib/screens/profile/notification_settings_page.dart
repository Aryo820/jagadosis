import 'package:aplikasi/screens/schedule_style.dart';
import 'package:aplikasi/database/preference_handler.dart';
import 'package:aplikasi/screens/profile/alarm_sound_page.dart';
import 'package:aplikasi/services/notification_service.dart';
import 'package:aplikasi/utils/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  late bool _globalEnabled;
  late bool _soundEnabled;
  late bool _vibrationEnabled;
  late int _snoozeMinutes;
  late String _alarmSoundName;

  final List<int> _snoozeOptions = [5, 10, 15, 30, 60];
  final NotificationService _notificationService = NotificationService();

  @override
  void initState() {
    super.initState();
    _globalEnabled = PreferenceHandler.notificationGlobal;
    _soundEnabled = PreferenceHandler.notificationSound;
    _vibrationEnabled = PreferenceHandler.notificationVibration;
    _snoozeMinutes = PreferenceHandler.notificationSnooze;
    _alarmSoundName = PreferenceHandler.alarmSoundName;
  }

  /// Membuka pemilih nada dering, lalu menyegarkan nama yang ditampilkan.
  /// Pemilih itu sendiri yang menyimpan pilihan dan menjadwalkan ulang alarm,
  /// jadi di sini kita cukup membaca ulang labelnya.
  Future<void> _openSoundPicker() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AlarmSoundPage()),
    );
    // Push di atas baru selesai ketika pengguna keluar dari pemilih, jadi
    // halaman ini bisa saja sudah tidak terpasang lagi. Periksa dulu sebelum
    // memanggil setState.
    if (!mounted) return;
    setState(() {
      _alarmSoundName = PreferenceHandler.alarmSoundName;
    });
  }

  Future<void> _updateGlobal(bool value) async {
    // Simpan dulu supaya proses penjadwalan membaca nilai yang baru, lalu
    // terapkan: mematikan pengingat akan menghapus semua yang sudah dijadwalkan;
    // menyalakannya kembali akan menyusun ulang jadwal dari daftar obat pengguna.
    await PreferenceHandler.setNotificationGlobal(value);
    if (!mounted) return;
    setState(() {
      _globalEnabled = value;
    });
    if (value) {
      await _notificationService.rescheduleAll();
    } else {
      await _notificationService.cancelAll();
    }
  }

  Future<void> _updateSound(bool value) async {
    await PreferenceHandler.setNotificationSound(value);
    if (!mounted) return;
    setState(() {
      _soundEnabled = value;
    });
    // Suara/getaran ditanamkan ke notifikasi saat penjadwalan, jadi jadwal
    // harus disusun ulang agar perubahan berlaku pada pengingat berikutnya.
    await _reapplyIfEnabled();
  }

  Future<void> _updateVibration(bool value) async {
    await PreferenceHandler.setNotificationVibration(value);
    if (!mounted) return;
    setState(() {
      _vibrationEnabled = value;
    });
    await _reapplyIfEnabled();
  }

  /// Menjadwalkan ulang untuk menerapkan perubahan preferensi peringatan, tetapi
  /// hanya jika pengingat global sedang aktif (kalau tidak, tak ada jadwal yang
  /// perlu diperbarui).
  Future<void> _reapplyIfEnabled() async {
    if (_globalEnabled) {
      await _notificationService.rescheduleAll();
    }
  }

  Future<void> _updateSnooze(int? value) async {
    if (value != null) {
      await PreferenceHandler.setNotificationSnooze(value);
      if (!mounted) return;
      setState(() {
        _snoozeMinutes = value;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: sheet,
      appBar: AppBar(
        title: Text(
          'Pengaturan notifikasi',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
            color: ink,
          ),
        ),
        backgroundColor: AppColors.surfaceWhite,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: ink,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Umum',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16.0,
                fontWeight: FontWeight.bold,
                color: ink,
              ),
            ),
            const SizedBox(height: 12.0),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),

              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.medicalBlue.withAlpha(20),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.notifications_active_outlined,
                    color: AppColors.medicalBlue,
                  ),
                ),
                title: Text(
                  'Aktifkan pengingat',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold,
                    color: ink,
                    fontSize: 15,
                  ),
                ),
                subtitle: Text(
                  'Alarm sesuai jadwal obat',
                  style: GoogleFonts.inter(
                    color: AppColors.textGrey,
                    fontSize: 13,
                  ),
                ),
                trailing: Switch.adaptive(
                  value: _globalEnabled,
                  activeThumbColor: positive,
                  onChanged: _updateGlobal,
                ),
              ),
            ),
            const SizedBox(height: 24.0),

            // Bagian pengaturan perilaku peringatan
            AnimatedOpacity(
              opacity: _globalEnabled ? 1.0 : 0.4,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: !_globalEnabled,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Suara dan getaran',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16.0,
                        fontWeight: FontWeight.bold,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 12.0),
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      clipBehavior: Clip.antiAlias,

                      child: Column(
                        children: [
                          // Sakelar suara
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: positive.withAlpha(20),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.volume_up_outlined,
                                color: positive,
                              ),
                            ),
                            title: Text(
                              'Suara alarm',
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.bold,
                                color: ink,
                                fontSize: 15,
                              ),
                            ),
                            trailing: Switch.adaptive(
                              value: _soundEnabled,
                              activeThumbColor: positive,
                              onChanged: _updateSound,
                            ),
                          ),
                          const Divider(
                            height: 1,
                            indent: 20,
                            endIndent: 20,
                            color: Color(0xFFF1F3F9),
                          ),
                          // Sakelar getaran
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.orange.withAlpha(20),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.vibration_rounded,
                                color: Colors.orange,
                              ),
                            ),
                            title: Text(
                              'Getaran',
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.bold,
                                color: ink,
                                fontSize: 15,
                              ),
                            ),
                            trailing: Switch.adaptive(
                              value: _vibrationEnabled,
                              activeThumbColor: positive,
                              onChanged: _updateVibration,
                            ),
                          ),
                          const Divider(
                            height: 1,
                            indent: 20,
                            endIndent: 20,
                            color: Color(0xFFF1F3F9),
                          ),
                          // Pemilih nada dering
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            onTap: _openSoundPicker,
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.medicalBlue.withAlpha(20),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.music_note_rounded,
                                color: AppColors.medicalBlue,
                              ),
                            ),
                            title: Text(
                              'Nada dering',
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.bold,
                                color: ink,
                                fontSize: 15,
                              ),
                            ),
                            subtitle: Text(
                              _alarmSoundName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                color: AppColors.textGrey,
                                fontSize: 13,
                              ),
                            ),
                            trailing: const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textGrey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24.0),

                    // Bagian interval snooze / pengingat ulang
                    Text(
                      'Pengingat ulang',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16.0,
                        fontWeight: FontWeight.bold,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 12.0),
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Jeda alarm',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.bold,
                                      color: ink,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(
                                    'Jika obat belum diminum',
                                    style: GoogleFonts.inter(
                                      color: AppColors.textGrey,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              decoration: BoxDecoration(
                                color: sheet,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: DropdownButton<int>(
                                value: _snoozeMinutes,
                                underline: const SizedBox(),
                                icon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: AppColors.textGrey,
                                ),
                                dropdownColor: AppColors.surfaceWhite,
                                style: GoogleFonts.inter(
                                  color: AppColors.medicalBlue,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                                items: _snoozeOptions.map((opt) {
                                  return DropdownMenuItem<int>(
                                    value: opt,
                                    child: Text('$opt menit'),
                                  );
                                }).toList(),
                                onChanged: _updateSnooze,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
