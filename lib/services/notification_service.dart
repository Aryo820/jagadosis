import 'dart:developer';

import 'package:aplikasi/database/preference_handler.dart';
import 'package:aplikasi/models/medicine_model.dart';
import 'package:aplikasi/repositories/medicine_repository.dart';
import 'package:aplikasi/services/alarm_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Layanan singleton yang mengatur penjadwalan notifikasi lokal untuk pengingat obat.
/// Untuk setiap waktu minum obat, dijadwalkan dua notifikasi: 30 menit dan 15 menit sebelumnya.
class NotificationService {
  // Pola singleton (hanya ada satu instance)
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// Alarm berbunyi tepat pada jam-H didelegasikan ke sini. NotificationService
  /// menjadi satu-satunya pintu (façade) yang dipakai semua pemanggil, jadi dengan
  /// menautkan alarm di tiap titik penting, seluruh alur jadwal/batal/jadwal ulang
  /// otomatis selalu selaras.
  final AlarmService _alarmService = AlarmService();

  /// Detail channel notifikasi Android
  ///
  /// [_channelIdBase] hanyalah awalan (prefix): id channel sebenarnya menyertakan
  /// preferensi suara/getar (lihat [_channelIdFor]). Pada Android 8+ perilaku
  /// peringatan sebuah channel dikunci saat channel dibuat, jadi memakai satu
  /// channel untuk tiap kombinasi adalah cara andal agar tombol suara/getar
  /// benar-benar berefek saat diubah — sekadar flag per-notifikasi akan diabaikan.
  static const String _channelIdBase = 'jagadosis_reminders';
  static const String _channelName = 'Pengingat Obat';
  static const String _channelDescription =
      'Notifikasi pengingat untuk minum obat tepat waktu';

  /// Id channel untuk konfigurasi peringatan tertentu (suara/getar).
  String _channelIdFor(bool sound, bool vibration) =>
      '${_channelIdBase}_s${sound ? 1 : 0}_v${vibration ? 1 : 0}';

  /// Selisih waktu pengingat (dalam menit) sebelum jadwal minum obat
  static const List<int> _reminderOffsets = [30, 15];

  /// Jumlah maksimum waktu jadwal yang didukung per obat. Membatasi baik
  /// penyusunan id-notifikasi maupun proses pembersihan (cancel), sehingga saat
  /// frekuensi sebuah obat dikurangi (misal 4x → 2x), pengingat lama yang sudah
  /// dijadwalkan tetap ikut dibersihkan. UI saat ini memperbolehkan hingga 4;
  /// cadangan ini menjaga id tetap stabil bila nanti jumlahnya bertambah.
  static const int _maxScheduleTimes = 8;

  /// Ruang ID per obat: (maks waktu × jumlah offset) untuk pra-pengingat + 1 slot
  /// khusus notifikasi stok menipis/habis.
  static const int _slotSpace = _maxScheduleTimes * 2 + 1;

  /// Menghitung rencana pra-pengingat berikutnya (waktu + mode pengulangan)
  /// untuk satu slot obat, menghormati durasi, jadwal fleksibel, dan status hari ini.
  static ({DateTime when, DateTimeComponents? matchComponents})?
  computeNextReminder(
    MedicineModel medicine,
    int timeIndex,
    int offsetMinutes, {
    DateTime? now,
  }) {
    final times = medicine.scheduleTimes;
    if (timeIndex < 0 || timeIndex >= times.length) return null;

    final parts = times[timeIndex].split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;

    final ref = now ?? DateTime.now();
    final statuses = medicine.slotStatuses;
    final skipToday =
        medicine.isStatusForDate(ref) &&
        timeIndex < statuses.length &&
        statuses[timeIndex] != 'pending';

    final doseTime = medicine.nextOccurrence(
      hour,
      minute,
      now: ref,
      skipToday: skipToday,
    );
    if (doseTime == null) return null;

    var reminderTime = doseTime.subtract(Duration(minutes: offsetMinutes));
    if (!reminderTime.isAfter(ref)) {
      final nextDose = medicine.nextOccurrence(hour, minute, now: doseTime);
      if (nextDose == null) return null;
      reminderTime = nextDose.subtract(Duration(minutes: offsetMinutes));
      if (!reminderTime.isAfter(ref)) return null;
    }

    // Ulang harian otomatis hanya aman untuk obat rutin tanpa batas akhir dan
    // tanpa melewati jadwal hari ini. Untuk jadwal fleksibel, durasi terbatas,
    // atau slot hari ini yang sudah dikonfirmasi, jadwalkan one-shot.
    final bool canRepeatDaily =
        medicine.scheduleType == MedicineModel.scheduleDaily &&
        medicine.endDate == null &&
        !medicine.isNotStartedYet(ref) &&
        !skipToday;

    return (
      when: reminderTime,
      matchComponents: canRepeatDaily ? DateTimeComponents.time : null,
    );
  }

  /// Menyusun judul & isi notifikasi stok menipis/habis, atau null bila obat
  /// tidak melacak stok atau stok masih aman.
  static ({String title, String body})? buildLowStockMessage(
    MedicineModel medicine,
  ) {
    if (!medicine.tracksStock || !medicine.isLowStock) return null;
    if (medicine.isOutOfStock) {
      return (
        title: 'Stok Obat Habis',
        body:
            'Stok ${medicine.medicineName} sudah habis. Segera isi ulang obat Anda.',
      );
    }
    final days = medicine.estimatedDaysLeft;
    final estimate = (days != null && days > 0)
        ? ' (perkiraan $days hari)'
        : '';
    return (
      title: 'Stok Obat Menipis',
      body:
          'Sisa stok ${medicine.medicineName} tinggal ${medicine.stock}$estimate. Segera isi ulang.',
    );
  }

  /// Menghasilkan ID notifikasi unik untuk pra-pengingat obat.
  static int reminderNotificationId(
    String medicineId,
    int timeIndex,
    int offsetIndex,
  ) {
    final int slotIndex = timeIndex * _reminderOffsets.length + offsetIndex;
    final int base = medicineId.hashCode.abs() % (0x7FFFFFFF ~/ _slotSpace);
    return base * _slotSpace + slotIndex;
  }

  /// Menghasilkan ID notifikasi unik untuk peringatan stok menipis/habis.
  static int lowStockNotificationId(String medicineId) {
    final int slotIndex = _maxScheduleTimes * _reminderOffsets.length;
    final int base = medicineId.hashCode.abs() % (0x7FFFFFFF ~/ _slotSpace);
    return base * _slotSpace + slotIndex;
  }

  /// Menginisialisasi plugin notifikasi, data timezone, dan channel Android.
  /// Harus dipanggil sekali sebelum penjadwalan apa pun, biasanya di main().
  Future<void> init() async {
    // Inisialisasi database timezone
    tz.initializeTimeZones();
    // flutter_timezone v5 mengembalikan TimezoneInfo; pakai identifier IANA-nya.
    final timezoneInfo = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));

    // Pengaturan inisialisasi untuk Android
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const initSettings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(settings: initSettings);

    // Minta izin notifikasi pada Android 13+
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin != null) {
      await androidPlugin.requestNotificationsPermission();
      await androidPlugin.requestExactAlarmsPermission();
    }

    // Inisialisasi juga subsistem alarm berbunyi bersama notifikasi.
    await _alarmService.init();
  }

  /// Menjadwalkan notifikasi pengingat untuk satu obat.
  /// Membuat 2 notifikasi per waktu jadwal (30 menit dan 15 menit sebelumnya).
  /// Menghormati sakelar per-obat, sakelar global, durasi pengobatan, jadwal
  /// fleksibel, dan status slot hari ini.
  Future<void> scheduleForMedicine(MedicineModel medicine) async {
    // Aktifkan juga alarm berbunyi jam-H. AlarmService menerapkan pembatasan
    // per-obat, global, durasi, dan jadwal fleksibel yang sama secara internal.
    await _alarmService.scheduleForMedicine(medicine);

    // Hormati sakelar per-obat maupun sakelar pengingat global. Ini adalah satu-
    // satunya titik utama penjadwalan, jadi pengecekan di sini juga mencakup
    // rescheduleAll() serta alur tambah/edit obat.
    if (!medicine.enableNotification) return;
    if (!PreferenceHandler.notificationGlobal) return;

    if (medicine.isExpired()) {
      await _cancelRemindersOnly(medicine.id);
      return;
    }

    // Ambil preferensi peringatan sekali saja; nilai ini memilih channel dan
    // sekaligus dipasang pada notifikasi agar keduanya konsisten.
    final bool soundOn = PreferenceHandler.notificationSound;
    final bool vibrationOn = PreferenceHandler.notificationVibration;
    final String channelId = _channelIdFor(soundOn, vibrationOn);
    final now = DateTime.now();

    final timeStrings = medicine.scheduleTimes;

    for (int timeIndex = 0; timeIndex < timeStrings.length; timeIndex++) {
      final timeParts = timeStrings[timeIndex].split(':');
      if (timeParts.length != 2) continue;

      final hour = int.tryParse(timeParts[0]);
      final minute = int.tryParse(timeParts[1]);
      if (hour == null || minute == null) continue;

      final scheduleTimeStr =
          '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

      for (
        int offsetIndex = 0;
        offsetIndex < _reminderOffsets.length;
        offsetIndex++
      ) {
        final offsetMinutes = _reminderOffsets[offsetIndex];
        final notificationId = reminderNotificationId(
          medicine.id,
          timeIndex,
          offsetIndex,
        );

        final plan = computeNextReminder(
          medicine,
          timeIndex,
          offsetMinutes,
          now: now,
        );
        if (plan == null) {
          await _plugin.cancel(id: notificationId);
          continue;
        }

        final w = plan.when;
        final scheduledDate = tz.TZDateTime(
          tz.local,
          w.year,
          w.month,
          w.day,
          w.hour,
          w.minute,
          w.second,
        );

        // Judul dan isi berbeda tergantung selisih waktunya
        final String title;
        final String body;
        if (offsetMinutes == 30) {
          title = 'Pengingat Obat (30 menit lagi)';
          body =
              'Waktunya minum ${medicine.medicineName} pukul $scheduleTimeStr';
        } else {
          title = 'Segera Minum Obat (15 menit lagi)';
          body =
              'Jangan lupa minum ${medicine.medicineName} pukul $scheduleTimeStr';
        }

        try {
          await _plugin.zonedSchedule(
            id: notificationId,
            title: title,
            body: body,
            scheduledDate: scheduledDate,
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                channelId,
                _channelName,
                channelDescription: _channelDescription,
                importance: Importance.high,
                priority: Priority.high,
                icon: '@mipmap/ic_launcher',
                // Dibuat konsisten dengan channel yang dipilih di atas; halaman
                // pengaturan menjadwalkan ulang saat nilai ini berubah, sehingga
                // channel berbeda (dengan perilaku baru) dipakai untuk pengingat
                // berikutnya.
                enableVibration: vibrationOn,
                playSound: soundOn,
              ),
            ),
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            matchDateTimeComponents: plan.matchComponents,
          );
          log(
            'NotificationService: Scheduled id=$notificationId for '
            '${medicine.medicineName} at ${scheduledDate.toString()} '
            '($offsetMinutes min before $scheduleTimeStr)',
          );
        } catch (e) {
          log('NotificationService: Failed to schedule id=$notificationId: $e');
        }
      }
    }

    if (!medicine.isLowStock) {
      await cancelLowStockNotification(medicine.id);
    }
  }

  /// Menampilkan notifikasi peringatan stok menipis atau habis bila obat sedang
  /// melacak stok dan menyentuh ambang isi ulang; menghapus notifikasi lama
  /// bila stok sudah aman.
  Future<void> notifyLowStockIfNeeded(MedicineModel medicine) async {
    if (!PreferenceHandler.notificationGlobal) return;

    final message = buildLowStockMessage(medicine);
    if (message == null) {
      await cancelLowStockNotification(medicine.id);
      return;
    }

    final bool soundOn = PreferenceHandler.notificationSound;
    final bool vibrationOn = PreferenceHandler.notificationVibration;
    final String channelId = _channelIdFor(soundOn, vibrationOn);
    final int id = lowStockNotificationId(medicine.id);

    try {
      await _plugin.show(
        id: id,
        title: message.title,
        body: message.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            enableVibration: vibrationOn,
            playSound: soundOn,
          ),
        ),
      );
      log(
        'NotificationService: Shown low-stock alert id=$id for ${medicine.medicineName}',
      );
    } catch (e) {
      log('NotificationService: Failed to show low-stock alert id=$id: $e');
    }
  }

  /// Menghapus notifikasi stok menipis/habis untuk [medicineId].
  Future<void> cancelLowStockNotification(String medicineId) async {
    await _plugin.cancel(id: lowStockNotificationId(medicineId));
  }

  Future<void> _cancelRemindersOnly(String medicineId) async {
    for (int timeIndex = 0; timeIndex < _maxScheduleTimes; timeIndex++) {
      for (
        int offsetIndex = 0;
        offsetIndex < _reminderOffsets.length;
        offsetIndex++
      ) {
        final id = reminderNotificationId(medicineId, timeIndex, offsetIndex);
        await _plugin.cancel(id: id);
      }
    }
  }

  /// Membatalkan semua notifikasi terjadwal untuk ID obat tertentu.
  Future<void> cancelForMedicine(String medicineId) async {
    // Hapus juga alarm berbunyi milik obat tersebut.
    await _alarmService.cancelForMedicine(medicineId);

    // Sapu setiap slot yang mungkin (maksimum waktu yang didukung × selisih)
    // beserta notifikasi stok menipisnya.
    await _cancelRemindersOnly(medicineId);
    await cancelLowStockNotification(medicineId);
    log(
      'NotificationService: Cancelled all notifications for medicine $medicineId',
    );
  }

  /// Membatalkan seluruh notifikasi terjadwal di perangkat.
  ///
  /// Dipanggil saat logout agar pengingat milik satu pengguna tidak tertinggal
  /// untuk akun berikutnya yang login di perangkat yang sama.
  Future<void> cancelAll() async {
    await _alarmService.cancelAll();
    await _plugin.cancelAll();
    log('NotificationService: Cancelled all notifications');
  }

  /// Menjadwalkan ulang notifikasi untuk semua obat di database.
  /// Membatalkan semua notifikasi yang ada terlebih dahulu, lalu membuatnya kembali.
  /// Sebaiknya dipanggil saat aplikasi dimulai.
  Future<void> rescheduleAll() async {
    await _plugin.cancelAll();
    // Potret alarm tunda (snooze) yang masih menunggu sebelum disapu, supaya
    // bisa dipulihkan setelah jadwal baru terpasang — tanpa ini, membuka
    // aplikasi setelah menekan Tunda akan menghapus alarm tundanya.
    final pendingAlarms = await _alarmService.snapshotPendingAlarms();
    // Bersihkan alarm berbunyi yang usang; perulangan di bawah mengaktifkannya
    // kembali per obat lewat scheduleForMedicine (yang mendelegasikan ke AlarmService).
    await _alarmService.cancelAll();

    // Jangan pernah biarkan kegagalan di lapisan data menyebar: fungsi ini berjalan
    // saat aplikasi dimulai dan tepat setelah login, di mana error yang tak tertangani
    // bisa merusak proses buka aplikasi atau alur login. Jika pengambilan data gagal,
    // artinya cukup tidak ada pengingat pada putaran ini.
    try {
      final repo = MedicineRepository();
      final medicines = await repo.getAllMedicines();

      for (final medicine in medicines) {
        // scheduleForMedicine sudah melakukan pengecekan pada sakelar per-obat
        // dan global, jadi tidak perlu memeriksa enableNotification lagi di sini.
        await scheduleForMedicine(medicine);
      }

      await _alarmService.restoreSnoozedAlarms(pendingAlarms, medicines);

      log(
        'NotificationService: Rescheduled notifications for '
        '${medicines.length} medicines',
      );
    } catch (e) {
      log('NotificationService: rescheduleAll failed: $e');
    }
  }
}
