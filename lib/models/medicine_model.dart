class MedicineModel {
  static const String scheduleDaily = 'daily';
  static const String scheduleSpecificDays = 'specific_days';
  static const String scheduleInterval = 'interval';

  final String id;
  final String medicineName;
  final String dose;
  final String scheduleTime;

  /// Status konsumsi untuk tiap slot waktu, disimpan dipisah koma dan sejajar
  /// dengan [scheduleTime]. Untuk obat yang diminum dua kali sehari nilainya
  /// seperti "taken, pending" — satu token untuk tiap jadwal. Data lama yang
  /// hanya menyimpan satu token (misal "pending") tetap terbaca benar lewat
  /// [slotStatuses].
  final String status;
  final String statusDate;
  final bool enableNotification;

  /// Waktu obat ini pertama kali ditambahkan. Dipakai agar slot dosis yang
  /// jamnya sudah lewat *sebelum* obat dibuat tidak langsung ditandai 'missed'
  /// (terlewat) — melainkan dihitung mulai dari jadwal berikutnya.
  final DateTime createdAt;

  /// Pola jadwal pengulangan:
  ///   * [scheduleDaily] ('daily') — setiap hari (default, kompatibel data lama)
  ///   * [scheduleSpecificDays] ('specific_days') — hari tertentu dalam seminggu
  ///   * [scheduleInterval] ('interval') — tiap [intervalDays] hari
  final String scheduleType;

  /// Daftar hari aktif untuk [scheduleSpecificDays], memakai konvensi
  /// [DateTime.weekday] (`1` = Senin .. `7` = Minggu).
  final List<int> scheduleDays;

  /// Jarak hari pengulangan untuk [scheduleInterval] (misal `2` = tiap 2 hari).
  final int intervalDays;

  /// Tanggal mulai pengobatan dalam format `yyyy-MM-dd`, atau null jika mulai
  /// sejak [createdAt].
  final String? startDate;

  /// Tanggal selesai pengobatan dalam format `yyyy-MM-dd`, atau null jika
  /// pengobatan bersifat rutin tanpa batas akhir.
  final String? endDate;

  /// Sisa stok obat saat ini, atau null jika pengguna tidak melacak stok obat ini.
  final int? stock;

  /// Jumlah stok yang dikurangi setiap kali satu dosis diminum (default `1`).
  final int stockPerDose;

  /// Ambang batas pengingat isi ulang (peringatan muncul saat `stock <= refillThreshold`).
  final int? refillThreshold;

  MedicineModel({
    required this.id,
    required this.medicineName,
    required this.dose,
    required this.scheduleTime,
    required this.status,
    required this.statusDate,
    this.enableNotification = true,
    required this.createdAt,
    this.scheduleType = scheduleDaily,
    this.scheduleDays = const [],
    this.intervalDays = 1,
    this.startDate,
    this.endDate,
    this.stock,
    this.stockPerDose = 1,
    this.refillThreshold,
  });

  /// Daftar jam jadwal satu per satu, misal ["08:00", "20:00"].
  List<String> get scheduleTimes => scheduleTime
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  /// Menormalkan [DateTime] ke awal hari kalender lokal (00:00:00).
  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Memformat [DateTime] menjadi kunci tanggal lokal `yyyy-MM-dd`.
  static String dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Menguraikan kunci tanggal `yyyy-MM-dd` menjadi [DateTime] lokal 00:00:00.
  static DateTime? parseDateKey(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parts = raw.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    return DateTime(y, m, d);
  }

  DateTime? get startDateTime => parseDateKey(startDate);
  DateTime? get endDateTime => parseDateKey(endDate);

  /// Bernilai true jika [date] berada di dalam rentang [startDate]..[endDate].
  bool isWithinDateRange(DateTime date) {
    final day = dateOnly(date);
    final start = startDateTime;
    final end = endDateTime;
    if (start != null && day.isBefore(start)) return false;
    if (end != null && day.isAfter(end)) return false;
    return true;
  }

  /// Bernilai true jika [date] cocok dengan pola jadwal ([scheduleType]).
  bool isScheduledOnDay(DateTime date) {
    final day = dateOnly(date);
    switch (scheduleType) {
      case scheduleSpecificDays:
        if (scheduleDays.isEmpty) return true;
        return scheduleDays.contains(day.weekday);
      case scheduleInterval:
        final step = intervalDays < 1 ? 1 : intervalDays;
        final anchor = startDateTime ?? dateOnly(createdAt);
        final diff = day.difference(anchor).inDays;
        return diff >= 0 && diff % step == 0;
      case scheduleDaily:
      default:
        return true;
    }
  }

  /// Bernilai true jika obat ini aktif (dalam masa pengobatan DAN terjadwal)
  /// pada hari kalender [date].
  bool isActiveOn(DateTime date) =>
      isWithinDateRange(date) && isScheduledOnDay(date);

  /// Bernilai true jika tanggal selesai ([endDate]) sudah terlewati.
  bool isExpired([DateTime? reference]) {
    final end = endDateTime;
    if (end == null) return false;
    final today = dateOnly(reference ?? DateTime.now());
    return today.isAfter(end);
  }

  /// Bernilai true jika tanggal mulai ([startDate]) masih di masa depan.
  bool isNotStartedYet([DateTime? reference]) {
    final start = startDateTime;
    if (start == null) return false;
    final today = dateOnly(reference ?? DateTime.now());
    return today.isBefore(start);
  }

  /// Sisa hari pengobatan (inklusif hari terakhir), atau null bila rutin.
  int? remainingDays([DateTime? reference]) {
    final end = endDateTime;
    if (end == null) return null;
    final today = dateOnly(reference ?? DateTime.now());
    final start = startDateTime;
    final effectiveStart = (start != null && start.isAfter(today))
        ? start
        : today;
    if (effectiveStart.isAfter(end)) return 0;
    return end.difference(effectiveStart).inDays + 1;
  }

  /// Mencari kemunculan jadwal valid berikutnya untuk jam [hour]:[minute]
  /// setelah [now], menghormati [startDate], [endDate], dan [scheduleType].
  ///
  /// Set [skipToday] ke true jika slot hari ini sudah dikonfirmasi (taken/missed)
  /// sehingga pencarian dimulai dari besok. Mengembalikan null jika obat sudah
  /// selesai atau tidak ada lagi jadwal yang memenuhi hingga [endDate].
  DateTime? nextOccurrence(
    int hour,
    int minute, {
    DateTime? now,
    bool skipToday = false,
  }) {
    final ref = now ?? DateTime.now();
    if (isExpired(ref)) return null;

    final today = dateOnly(ref);
    DateTime cursor = skipToday ? today.add(const Duration(days: 1)) : today;
    final start = startDateTime;
    if (start != null && cursor.isBefore(start)) {
      cursor = start;
    }
    final end = endDateTime;

    for (int i = 0; i < 366; i++) {
      if (end != null && cursor.isAfter(end)) return null;
      if (isActiveOn(cursor)) {
        final candidate = DateTime(
          cursor.year,
          cursor.month,
          cursor.day,
          hour,
          minute,
        );
        if (candidate.isAfter(ref)) return candidate;
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return null;
  }

  /// Mencari waktu jadwal terdekat berikutnya dari seluruh [scheduleTimes].
  DateTime? nextScheduledDateTime({DateTime? now, bool skipToday = false}) {
    DateTime? earliest;
    for (final raw in scheduleTimes) {
      final parts = raw.split(':');
      if (parts.length != 2) continue;
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);
      if (hour == null || minute == null) continue;

      final next = nextOccurrence(
        hour,
        minute,
        now: now,
        skipToday: skipToday,
      );
      if (next != null && (earliest == null || next.isBefore(earliest))) {
        earliest = next;
      }
    }
    return earliest;
  }

  /// Ringkasan pola jadwal dalam Bahasa Indonesia untuk ditampilkan di UI.
  String get scheduleSummary {
    switch (scheduleType) {
      case scheduleSpecificDays:
        const labels = {
          1: 'Sen',
          2: 'Sel',
          3: 'Rab',
          4: 'Kam',
          5: 'Jum',
          6: 'Sab',
          7: 'Min',
        };
        final sorted = scheduleDays.where((d) => d >= 1 && d <= 7).toSet().toList()
          ..sort();
        if (sorted.isEmpty || sorted.length == 7) return 'Setiap Hari';
        return sorted.map((d) => labels[d]!).join(', ');
      case scheduleInterval:
        final step = intervalDays < 1 ? 1 : intervalDays;
        return step == 1 ? 'Setiap Hari' : 'Tiap $step Hari';
      case scheduleDaily:
      default:
        return 'Setiap Hari';
    }
  }

  /// True jika obat ini memakai penjadwalan non-harian.
  bool get isFlexibleSchedule => scheduleSummary != 'Setiap Hari';

  /// True jika obat ini sedang melacak stok.
  bool get tracksStock => stock != null;

  /// True jika stok sedang dilacak dan nilainya habis (0).
  bool get isOutOfStock => stock != null && stock! <= 0;

  /// True jika stok sedang dilacak dan menyentuh/di bawah ambang batas isi ulang.
  bool get isLowStock {
    if (stock == null) return false;
    if (stock! <= 0) return true;
    final threshold = refillThreshold;
    return threshold != null && stock! <= threshold;
  }

  /// Rata-rata pemakaian unit stok per hari kalender, dipakai untuk estimasi
  /// berapa hari lagi stok akan habis.
  double get averageDailyConsumption {
    final slotsPerDay = scheduleTimes.isEmpty ? 1 : scheduleTimes.length;
    final perDose = stockPerDose < 1 ? 1 : stockPerDose;
    final activeDayConsumption = slotsPerDay * perDose;
    switch (scheduleType) {
      case scheduleSpecificDays:
        final activeDays = scheduleDays.isEmpty ? 7 : scheduleDays.length;
        return activeDayConsumption * (activeDays / 7.0);
      case scheduleInterval:
        final step = intervalDays < 1 ? 1 : intervalDays;
        return activeDayConsumption / step;
      case scheduleDaily:
      default:
        return activeDayConsumption.toDouble();
    }
  }

  /// Perkiraan sisa hari berdasarkan [stock] dan rata-rata pemakaian harian.
  int? get estimatedDaysLeft {
    if (stock == null) return null;
    if (stock! <= 0) return 0;
    final avg = averageDailyConsumption;
    if (avg <= 0) return null;
    return (stock! / avg).floor();
  }

  /// Status untuk tiap jam jadwal, sejajar dengan [scheduleTimes].
  ///
  /// Menormalkan string [status] yang tersimpan agar jumlahnya selalu sama
  /// dengan jumlah jam jadwal:
  ///   * satu token lama (misal "pending") diterapkan ke semua slot,
  ///   * daftar yang lebih pendek ditambahi 'pending',
  ///   * daftar yang lebih panjang dipotong.
  List<String> get slotStatuses {
    final times = scheduleTimes;
    final slotCount = times.isEmpty ? 1 : times.length;

    final raw = status
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    if (raw.isEmpty) {
      return List.filled(slotCount, 'pending');
    }
    // Nilai lama yang cuma satu → terapkan ke semua slot.
    if (raw.length == 1 && slotCount > 1) {
      return List.filled(slotCount, raw.first);
    }
    if (raw.length < slotCount) {
      return [...raw, ...List.filled(slotCount - raw.length, 'pending')];
    }
    if (raw.length > slotCount) {
      return raw.sublist(0, slotCount);
    }
    return raw;
  }

  /// Bernilai true jika masih ada minimal satu jadwal yang berstatus pending.
  bool get hasPendingSlot => slotStatuses.any((s) => s == 'pending');

  /// Bernilai true jika semua jadwal sudah ditandai taken (sudah diminum).
  bool get isFullyTaken => slotStatuses.every((s) => s == 'taken');

  /// Menyusun nilai [status] yang dipisah koma dari daftar status tiap slot.
  static String joinStatuses(List<String> statuses) => statuses.join(', ');

  bool get isStatusForToday => isStatusForDate(DateTime.now());

  bool isStatusForDate(DateTime date) => statusDate == dateKey(date);

  MedicineModel resetDailyStatus({DateTime? date}) {
    final slotCount = scheduleTimes.isEmpty ? 1 : scheduleTimes.length;
    return copyWith(
      status: joinStatuses(List.filled(slotCount, 'pending')),
      statusDate: dateKey(date ?? DateTime.now()),
    );
  }

  /// Mengembalikan salinan objek dengan status slot pada [index] diubah menjadi
  /// [newStatus], sedangkan slot lainnya tetap tidak berubah.
  ///
  /// Jika status tersimpan masih milik hari sebelumnya, semua slot direset ke
  /// 'pending' terlebih dahulu. Tanpa reset ini, konfirmasi dari layar alarm
  /// yang berjalan *sebelum* rollover harian HomePage akan mengecap status
  /// kemarin (mis. "taken, taken") sebagai status hari ini, sehingga dosis lain
  /// dianggap sudah diminum padahal belum.
  MedicineModel copyWithSlotStatus(
    int index,
    String newStatus, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final base = isStatusForDate(ref) ? this : resetDailyStatus(date: ref);
    final statuses = base.slotStatuses;
    if (index < 0 || index >= statuses.length) return base;
    statuses[index] = newStatus;
    return base.copyWith(
      status: joinStatuses(statuses),
      statusDate: dateKey(ref),
    );
  }

  /// Menandai slot pada [index] sebagai `'taken'` dan mengurangi [stock]
  /// sebesar [stockPerDose] secara idempoten (tidak mengurangi dua kali jika
  /// slot tersebut sudah berstatus `'taken'` pada hari yang sama).
  MedicineModel copyWithSlotTaken(int index, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final base = isStatusForDate(ref) ? this : resetDailyStatus(date: ref);
    final statuses = base.slotStatuses;
    if (index < 0 || index >= statuses.length) return base;

    final alreadyTaken = statuses[index] == 'taken';
    statuses[index] = 'taken';

    int? nextStock = base.stock;
    if (!alreadyTaken && nextStock != null) {
      final deduct = base.stockPerDose < 1 ? 1 : base.stockPerDose;
      nextStock = (nextStock - deduct).clamp(0, 999999);
    }

    return base.copyWith(
      status: joinStatuses(statuses),
      statusDate: dateKey(ref),
      stock: nextStock,
    );
  }

  /// Menambahkan jumlah stok saat pengguna melakukan isi ulang obat.
  MedicineModel refillStock(int addedAmount) {
    if (addedAmount <= 0) return this;
    final current = stock ?? 0;
    return copyWith(stock: (current + addedAmount).clamp(0, 999999));
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'medicineName': medicineName,
      'dose': dose,
      'scheduleTime': scheduleTime,
      'status': status,
      'statusDate': statusDate,
      'enableNotification': enableNotification ? 1 : 0,
      'createdAt': createdAt.toIso8601String(),
      'scheduleType': scheduleType,
      'scheduleDays': scheduleDays,
      'intervalDays': intervalDays,
      'startDate': startDate,
      'endDate': endDate,
      'stock': stock,
      'stockPerDose': stockPerDose,
      'refillThreshold': refillThreshold,
    };
  }

  factory MedicineModel.fromMap(Map<String, dynamic> map) {
    final rawType = map['scheduleType'];
    final scheduleType =
        (rawType == scheduleDaily ||
            rawType == scheduleSpecificDays ||
            rawType == scheduleInterval)
        ? rawType as String
        : scheduleDaily;

    final rawDays = map['scheduleDays'];
    final parsedDays = <int>{};
    if (rawDays is List) {
      for (final item in rawDays) {
        final d = item is num ? item.toInt() : int.tryParse(item.toString());
        if (d != null && d >= 1 && d <= 7) {
          parsedDays.add(d);
        }
      }
    }
    final sortedDays = parsedDays.toList()..sort();

    final rawInterval = map['intervalDays'];
    final parsedInterval = rawInterval is num
        ? rawInterval.toInt()
        : int.tryParse(rawInterval?.toString() ?? '');
    final intervalDays = (parsedInterval != null && parsedInterval >= 1)
        ? parsedInterval
        : 1;

    final rawStart = map['startDate'];
    final startDate = (rawStart is String && rawStart.trim().isNotEmpty)
        ? rawStart.trim()
        : null;

    final rawEnd = map['endDate'];
    final endDate = (rawEnd is String && rawEnd.trim().isNotEmpty)
        ? rawEnd.trim()
        : null;

    final rawStock = map['stock'];
    final parsedStock = rawStock is num
        ? rawStock.toInt()
        : (rawStock != null ? int.tryParse(rawStock.toString()) : null);
    final stock = parsedStock?.clamp(0, 999999);

    final rawStockPerDose = map['stockPerDose'];
    final parsedStockPerDose = rawStockPerDose is num
        ? rawStockPerDose.toInt()
        : int.tryParse(rawStockPerDose?.toString() ?? '');
    final stockPerDose = (parsedStockPerDose != null && parsedStockPerDose >= 1)
        ? parsedStockPerDose
        : 1;

    final rawThreshold = map['refillThreshold'];
    final parsedThreshold = rawThreshold is num
        ? rawThreshold.toInt()
        : (rawThreshold != null ? int.tryParse(rawThreshold.toString()) : null);
    final refillThreshold = parsedThreshold?.clamp(0, 999999);

    return MedicineModel(
      id: map['id'] ?? '',
      medicineName: map['medicineName'] ?? '',
      dose: map['dose'] ?? '',
      scheduleTime: map['scheduleTime'] ?? '',
      status: map['status'] ?? 'pending',
      statusDate:
          (map['statusDate'] != null &&
              (map['statusDate'] as String).isNotEmpty)
          ? map['statusDate']
          : dateKey(DateTime.fromMillisecondsSinceEpoch(0)),
      enableNotification: (map['enableNotification'] ?? 1) == 1,
      // Data lama tanpa createdAt dianggap dibuat sejak lama, supaya perilaku
      // 'missed' (terlewat) tetap berjalan normal.
      createdAt:
          (map['createdAt'] != null && (map['createdAt'] as String).isNotEmpty)
          ? DateTime.parse(map['createdAt'])
          : DateTime.fromMillisecondsSinceEpoch(0),
      scheduleType: scheduleType,
      scheduleDays: sortedDays,
      intervalDays: intervalDays,
      startDate: startDate,
      endDate: endDate,
      stock: stock,
      stockPerDose: stockPerDose,
      refillThreshold: refillThreshold,
    );
  }

  MedicineModel copyWith({
    String? id,
    String? medicineName,
    String? dose,
    String? scheduleTime,
    String? status,
    String? statusDate,
    bool? enableNotification,
    DateTime? createdAt,
    String? scheduleType,
    List<int>? scheduleDays,
    int? intervalDays,
    String? startDate,
    bool clearStartDate = false,
    String? endDate,
    bool clearEndDate = false,
    int? stock,
    bool clearStock = false,
    int? stockPerDose,
    int? refillThreshold,
    bool clearRefillThreshold = false,
  }) {
    return MedicineModel(
      id: id ?? this.id,
      medicineName: medicineName ?? this.medicineName,
      dose: dose ?? this.dose,
      scheduleTime: scheduleTime ?? this.scheduleTime,
      status: status ?? this.status,
      statusDate: statusDate ?? this.statusDate,
      enableNotification: enableNotification ?? this.enableNotification,
      createdAt: createdAt ?? this.createdAt,
      scheduleType: scheduleType ?? this.scheduleType,
      scheduleDays: scheduleDays ?? this.scheduleDays,
      intervalDays: intervalDays ?? this.intervalDays,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      stock: clearStock ? null : (stock ?? this.stock),
      stockPerDose: stockPerDose ?? this.stockPerDose,
      refillThreshold: clearRefillThreshold
          ? null
          : (refillThreshold ?? this.refillThreshold),
    );
  }
}
