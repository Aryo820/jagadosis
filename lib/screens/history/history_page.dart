import 'package:aplikasi/screens/schedule_style.dart';
import 'package:aplikasi/models/history_model.dart';
import 'package:aplikasi/repositories/history_repository.dart';
import 'package:aplikasi/repositories/medicine_repository.dart';
import 'package:aplikasi/services/medicine_events.dart';
import 'package:aplikasi/utils/app_colors.dart';
import 'package:aplikasi/utils/streak_calculator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

enum CalendarViewMode { weekly, monthly, yearly }

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, this.medicines, this.history, this.now});
  final MedicineRepository? medicines;
  final HistoryRepository? history;
  final DateTime Function()? now;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage>
    with SingleTickerProviderStateMixin {
  late final HistoryRepository _historyRepo =
      widget.history ?? HistoryRepository();
  late final MedicineRepository _medicineRepo =
      widget.medicines ?? MedicineRepository();
  DateTime _now() => widget.now?.call() ?? DateTime.now();

  late DateTime _selectedDate = _now();
  List<HistoryModel> _histories = [];
  bool _isLoading = true;
  bool _failed = false;
  int _weeklyAdherence = 0;
  int _taken = 0;
  StreakStats _streakStats = StreakStats.empty;
  CalendarViewMode _viewMode = CalendarViewMode.weekly;

  late DateTime _displayedMonth;
  // Untuk navigasi tampilan tahunan
  late int _displayedYear;

  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _displayedMonth = DateTime(_selectedDate.year, _selectedDate.month);
    _displayedYear = _selectedDate.year;

    _animController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeInOut,
    );
    _animController.forward();

    medicineDataRevision.addListener(_onMedicineDataChanged);
    _loadHistory();
    _loadStreak();
  }

  @override
  void dispose() {
    medicineDataRevision.removeListener(_onMedicineDataChanged);
    _animController.dispose();
    super.dispose();
  }

  void _onMedicineDataChanged() {
    if (!mounted) return;
    _loadHistory();
    _loadStreak();
  }

  /// Menghitung streak kepatuhan & pencapaian dari riwayat 365 hari terakhir.
  Future<void> _loadStreak() async {
    try {
      final historiesFuture = _historyRepo.getHistoriesSince(
        _now().subtract(const Duration(days: 365)),
      );
      final medicinesFuture = _medicineRepo.getAllMedicines();
      final recentHistories = await historiesFuture;
      final medicines = await medicinesFuture;
      final stats = StreakCalculator.calculate(
        histories: recentHistories,
        medicines: medicines,
        now: widget.now?.call(),
      );
      if (!mounted) return;
      setState(() => _streakStats = stats);
    } catch (_) {
      // Best-effort: kegagalan memuat streak tidak boleh menghalangi riwayat.
    }
  }

  /// Memuat catatan riwayat sesuai mode tampilan yang sedang aktif.
  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
    });
    try {
      List<HistoryModel> logs;

      switch (_viewMode) {
        case CalendarViewMode.weekly:
          logs = await _historyRepo.getHistoriesByDate(_selectedDate);
          break;
        case CalendarViewMode.monthly:
          logs = await _historyRepo.getHistoriesByMonth(
            _displayedMonth.year,
            _displayedMonth.month,
          );
          break;
        case CalendarViewMode.yearly:
          logs = await _historyRepo.getHistoriesByYear(_displayedYear);
          break;
      }

      // Kepatuhan harus mencerminkan periode yang sedang ditampilkan (catatan
      // yang baru diambil untuk hari/bulan/tahun ini), bukan total sepanjang
      // waktu. Tanpa catatan, panel menyembunyikan nilai hitung sementara 0.
      final takenCount = logs.where((log) => log.status == 'taken').length;
      final totalCount = logs.length;

      // Halaman ini di-dispose saat pindah tab (dashboard memakai switch, bukan
      // IndexedStack). Bila load masih berjalan ketika user meninggalkan tab
      // History, setState/_animController di sini akan menyentuh State yang sudah
      // mati dan melempar exception. Guard mounted mencegahnya.
      if (!mounted) return;
      setState(() {
        _histories = logs;
        _taken = takenCount;
        _weeklyAdherence = totalCount == 0
            ? 0
            : ((takenCount / totalCount) * 100).round();
        _isLoading = false;
        _failed = false;
      });

      // Mulai ulang animasi fade
      _animController.reset();
      _animController.forward();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _failed = true;
      });
    }
  }

  /// Fungsi bantu untuk menghitung tanggal secara dinamis
  List<DateTime> _getWeekDays() {
    // Patokan minggunya adalah tanggal yang dipilih, bukan "hari ini": saat
    // berpindah dari tampilan bulanan ke tanggal lampau, strip minggu harus
    // menampilkan minggu tanggal tersebut, sesuai catatan yang dimuat untuknya.
    final monday = _selectedDate.subtract(
      Duration(days: _selectedDate.weekday - 1),
    );
    return List.generate(7, (index) => monday.add(Duration(days: index)));
  }

  String _getDayName(int weekday) {
    const names = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];
    return names[weekday % 7];
  }

  String _getMonthName(int month) {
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
    return months[month - 1];
  }

  String _getShortMonthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return months[month - 1];
  }

  String _getMonthYearName(DateTime date) {
    return '${_getMonthName(date.month)} ${date.year}';
  }

  String _weekRange(List<DateTime> week) {
    final start = week.first;
    final end = week.last;
    final last = '${end.day} ${_getShortMonthName(end.month)} ${end.year}';
    if (start.month == end.month) return '${start.day}–$last';
    final year = start.year == end.year ? '' : ' ${start.year}';
    return '${start.day} ${_getShortMonthName(start.month)}$year – $last';
  }

  String _getFormattedDay(DateTime date) {
    const days = [
      'Minggu',
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
    ];
    return '${days[date.weekday % 7]}, ${date.day} ${_getMonthName(date.month)}';
  }

  void _switchViewMode(CalendarViewMode mode) {
    if (_viewMode == mode) return;
    setState(() {
      _viewMode = mode;
    });
    _loadHistory();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: sheet,
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: MediaQuery.sizeOf(context).width < 348 ? 4 : 16,
          vertical: 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Riwayat minum obat', style: heading(19)),
            const SizedBox(height: 16),
            _buildViewModeToggle(),
            const SizedBox(height: 12),
            _buildCalendarSection(),
            const SizedBox(height: 20),
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (_failed)
              LoadFailure(_loadHistory)
            else ...[
              FadeTransition(opacity: _fadeAnim, child: _buildDataSection()),
              if (_histories.isNotEmpty) ...[
                const SizedBox(height: 8),
                AdherencePanel(
                  label: 'Kepatuhan',
                  percent: _weeklyAdherence,
                  total: _histories.length,
                  taken: _taken,
                ),
              ],
              const SizedBox(height: 16),
              _buildStreakCard(),
            ],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TOMBOL PENGALIH MODE TAMPILAN
  // ==========================================

  Widget _buildViewModeToggle() {
    return Container(
      padding: const EdgeInsets.all(4.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: AppColors.outlineVariant.withAlpha(80)),
      ),
      child: Row(
        children: [
          _buildToggleButton('Mingguan', CalendarViewMode.weekly),
          _buildToggleButton('Bulanan', CalendarViewMode.monthly),
          _buildToggleButton('Tahunan', CalendarViewMode.yearly),
        ],
      ),
    );
  }

  Widget _buildToggleButton(String label, CalendarViewMode mode) {
    final isActive = _viewMode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () => _switchViewMode(mode),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isActive ? AppColors.medicalBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(10.0),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: AppColors.medicalBlue.withAlpha(40),
                      blurRadius: 8.0,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13.0,
                fontWeight: FontWeight.w600,
                color: isActive ? Colors.white : AppColors.textGrey,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // BAGIAN KALENDER

  Widget _buildCalendarSection() {
    switch (_viewMode) {
      case CalendarViewMode.weekly:
        return _buildWeeklyCalendar();
      case CalendarViewMode.monthly:
        return _buildMonthlyCalendar();
      case CalendarViewMode.yearly:
        return _buildYearlyCalendar();
    }
  }

  // --- MINGGUAN ---
  Widget _buildWeeklyCalendar() {
    final week = _getWeekDays();
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                _weekRange(week),
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: ink,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _selectedDate = _now();
                });
                _loadHistory();
              },
              icon: const Icon(Icons.calendar_today_rounded, size: 16.0),
              label: Text(
                'Hari ini',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.medicalBlue,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12.0,
                  vertical: 8.0,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8.0),
        DecoratedBox(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: week.map((date) {
                final isSameDay =
                    date.year == _selectedDate.year &&
                    date.month == _selectedDate.month &&
                    date.day == _selectedDate.day;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      setState(() {
                        _selectedDate = date;
                      });
                      _loadHistory();
                    },
                    child: _buildCalendarDay(
                      _getDayName(date.weekday),
                      date.day.toString(),
                      isActive: isSameDay,
                      isFuture: date.isAfter(_now()),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  // --- BULANAN ---
  Widget _buildMonthlyCalendar() {
    final now = _now();
    final daysInMonth = DateTime(
      _displayedMonth.year,
      _displayedMonth.month + 1,
      0,
    ).day;
    final firstWeekday = DateTime(
      _displayedMonth.year,
      _displayedMonth.month,
      1,
    ).weekday;
    // Senin = 1, Minggu = 7. Kita ingin Senin sebagai kolom pertama.
    final leadingBlanks = firstWeekday - 1;

    return Container(
      padding: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16.0),
      ),
      child: Column(
        children: [
          // Bagian atas untuk navigasi bulan
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    _displayedMonth = DateTime(
                      _displayedMonth.year,
                      _displayedMonth.month - 1,
                    );
                  });
                  _loadHistory();
                },
                icon: const Icon(Icons.chevron_left_rounded, color: ink),
                splashRadius: 20.0,
              ),
              Text(
                _getMonthYearName(_displayedMonth),
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.bold,
                  fontSize: 16.0,
                  color: ink,
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    _displayedMonth = DateTime(
                      _displayedMonth.year,
                      _displayedMonth.month + 1,
                    );
                  });
                  _loadHistory();
                },
                icon: const Icon(Icons.chevron_right_rounded, color: ink),
                splashRadius: 20.0,
              ),
            ],
          ),
          // Judul nama-nama hari
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min']
                .map(
                  (d) => SizedBox(
                    width: 44.0,
                    child: Center(
                      child: Text(
                        d,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textGrey,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 4),

          // Grid kalender
          ...List.generate(((leadingBlanks + daysInMonth) / 7).ceil(), (
            weekIndex,
          ) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(7, (dayIndex) {
                final cellIndex = weekIndex * 7 + dayIndex;
                final dayNum = cellIndex - leadingBlanks + 1;

                if (dayNum < 1 || dayNum > daysInMonth) {
                  return const SizedBox.square(dimension: 44);
                }

                final cellDate = DateTime(
                  _displayedMonth.year,
                  _displayedMonth.month,
                  dayNum,
                );
                final isToday =
                    cellDate.year == now.year &&
                    cellDate.month == now.month &&
                    cellDate.day == now.day;
                final isSelected =
                    cellDate.year == _selectedDate.year &&
                    cellDate.month == _selectedDate.month &&
                    cellDate.day == _selectedDate.day;
                final isFuture = cellDate.isAfter(now);

                // Cek apakah tanggal ini punya catatan
                final hasLogs = _histories.any(
                  (h) =>
                      h.takenAt.year == cellDate.year &&
                      h.takenAt.month == cellDate.month &&
                      h.takenAt.day == cellDate.day,
                );

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedDate = cellDate;
                      // Beralih ke mode mingguan untuk menampilkan detail harian
                      _viewMode = CalendarViewMode.weekly;
                    });
                    _loadHistory();
                  },
                  child: Container(
                    width: 44.0,
                    height: 44.0,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.medicalBlue
                          : isToday
                          ? AppColors.medicalBlue.withAlpha(20)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10.0),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          dayNum.toString(),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: isToday || isSelected
                                ? FontWeight.bold
                                : FontWeight.w600,
                            color: isSelected
                                ? Colors.white
                                : isFuture
                                ? mutedInk
                                : isToday
                                ? AppColors.medicalBlue
                                : ink,
                          ),
                        ),
                        if (hasLogs && !isSelected)
                          Container(
                            width: 4.0,
                            height: 4.0,
                            margin: const EdgeInsets.only(top: 2.0),
                            decoration: const BoxDecoration(
                              color: positive,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }),
            );
          }),
        ],
      ),
    );
  }

  // --- TAHUNAN ---
  Widget _buildYearlyCalendar() {
    final now = _now();

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16.0),
      ),
      child: Column(
        children: [
          // Bagian atas untuk navigasi tahun
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    _displayedYear--;
                  });
                  _loadHistory();
                },
                icon: const Icon(Icons.chevron_left_rounded, color: ink),
                splashRadius: 20.0,
              ),
              Text(
                '$_displayedYear',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.bold,
                  fontSize: 18.0,
                  color: ink,
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    _displayedYear++;
                  });
                  _loadHistory();
                },
                icon: const Icon(Icons.chevron_right_rounded, color: ink),
                splashRadius: 20.0,
              ),
            ],
          ),
          GridView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.sizeOf(context).width < 360 ? 3 : 4,
              crossAxisSpacing: 4,
              mainAxisSpacing: 4,
              mainAxisExtent: _histories.length >= 100 ? 70 : 54,
            ),
            itemCount: 12,
            itemBuilder: (context, index) {
              final month = index + 1;
              final isCurrentMonth =
                  _displayedYear == now.year && month == now.month;
              final isFutureMonth =
                  _displayedYear > now.year ||
                  (_displayedYear == now.year && month > now.month);

              // Hitung jumlah catatan untuk bulan ini
              final monthLogCount = _histories
                  .where(
                    (h) =>
                        h.takenAt.year == _displayedYear &&
                        h.takenAt.month == month,
                  )
                  .length;

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  setState(() {
                    _displayedMonth = DateTime(_displayedYear, month);
                    _viewMode = CalendarViewMode.monthly;
                  });
                  _loadHistory();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: isCurrentMonth
                        ? const Color(0xFFE8F1FD)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      children: [
                        Text(
                          _getShortMonthName(month),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: isCurrentMonth
                                ? FontWeight.bold
                                : FontWeight.w600,
                            color: isFutureMonth
                                ? mutedInk
                                : isCurrentMonth
                                ? AppColors.medicalBlue
                                : ink,
                          ),
                        ),
                        if (!_isLoading && !_failed && monthLogCount > 0) ...[
                          const SizedBox(height: 2.0),
                          Text(
                            '$monthLogCount catatan',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textGrey,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // BAGIAN DATA
  Widget _buildDataSection() {
    switch (_viewMode) {
      case CalendarViewMode.weekly:
        return _buildDailyLogSection();
      case CalendarViewMode.monthly:
      case CalendarViewMode.yearly:
        return _buildGroupedLogSection();
    }
  }

  // --- Catatan harian (mode mingguan) ---
  Widget _buildDailyLogSection() {
    final List<HistoryModel> morningLogs = [];
    final List<HistoryModel> afternoonLogs = [];
    final List<HistoryModel> nightLogs = [];

    for (final log in _histories) {
      final hour = log.takenAt.hour;
      if (hour >= 5 && hour < 12) {
        morningLogs.add(log);
      } else if (hour >= 12 && hour < 18) {
        afternoonLogs.add(log);
      } else {
        nightLogs.add(log);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _getFormattedDay(_selectedDate),
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
            fontSize: 18.0,
            color: ink,
          ),
        ),
        const SizedBox(height: 16.0),
        if (_histories.isEmpty)
          _buildEmptyState()
        else ...[
          if (morningLogs.isNotEmpty) ...[
            _buildTimeGroupHeader(
              'Pagi',
              Icons.wb_sunny_rounded,
              const Color(0xFF943C00),
            ),
            const SizedBox(height: 8.0),
            ...morningLogs.map((log) => _buildHistoryCard(log)),
            const SizedBox(height: 4),
          ],
          if (afternoonLogs.isNotEmpty) ...[
            _buildTimeGroupHeader(
              'Siang',
              Icons.wb_cloudy_rounded,
              AppColors.medicalBlue,
            ),
            const SizedBox(height: 8.0),
            ...afternoonLogs.map((log) => _buildHistoryCard(log)),
            const SizedBox(height: 4),
          ],
          if (nightLogs.isNotEmpty) ...[
            _buildTimeGroupHeader(
              'Malam',
              Icons.bedtime_rounded,
              AppColors.textGrey,
            ),
            const SizedBox(height: 8.0),
            ...nightLogs.map((log) => _buildHistoryCard(log)),
            const SizedBox(height: 4),
          ],
        ],
      ],
    );
  }

  // --- Catatan yang dikelompokkan (mode bulanan/tahunan) ---
  Widget _buildGroupedLogSection() {
    if (_histories.isEmpty) return _buildEmptyState();

    // Kelompokkan riwayat berdasarkan tanggal
    final Map<String, List<HistoryModel>> grouped = {};
    for (final log in _histories) {
      final dateKey =
          '${log.takenAt.year}-${log.takenAt.month.toString().padLeft(2, '0')}-${log.takenAt.day.toString().padLeft(2, '0')}';
      grouped.putIfAbsent(dateKey, () => []).add(log);
    }

    // Urutkan kunci tanggal dari yang terbaru ke terlama
    final sortedKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...sortedKeys.map((dateKey) {
          final logs = grouped[dateKey]!;
          final date = DateTime.parse(dateKey);
          return _buildDateGroupCard(date, logs);
        }),
      ],
    );
  }

  Widget _buildDateGroupCard(DateTime date, List<HistoryModel> logs) {
    final takenCount = logs.where((l) => l.status == 'taken').length;
    final missed = logs.where((l) => l.status == 'missed').length;

    return Container(
      margin: const EdgeInsets.only(bottom: 12.0),
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: AppColors.outlineVariant.withAlpha(50)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 8.0,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Bagian atas berisi tanggal
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _getFormattedDay(date),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: ink,
                      ),
                    ),
                    Text(
                      '$takenCount/${logs.length} diminum',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.textGrey,
                      ),
                    ),
                  ],
                ),
                // Indikator kecil status kepatuhan
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.0,
                    vertical: 3.0,
                  ),
                  decoration: BoxDecoration(
                    color: takenCount == logs.length
                        ? positive.withAlpha(20)
                        : const Color(0xFFEB5757).withAlpha(20),
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  child: Text(
                    missed > 0
                        ? '$missed dosis terlewat'
                        : takenCount == logs.length
                        ? 'Lengkap'
                        : 'Tidak lengkap',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: takenCount == logs.length ? positive : danger,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (logs.isNotEmpty) ...[
            const SizedBox(height: 12.0),
            const Divider(height: 1.0, color: Color(0xFFEEEEEE)),
            const SizedBox(height: 12.0),
            // Daftar obat untuk hari tersebut
            ...logs.map((log) {
              final timeString =
                  '${log.takenAt.hour.toString().padLeft(2, '0')}:${log.takenAt.minute.toString().padLeft(2, '0')}';
              final isTaken = log.status == 'taken';
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Row(
                  children: [
                    Icon(
                      isTaken
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
                      color: isTaken ? positive : danger,
                      size: 20.0,
                    ),
                    const SizedBox(width: 10.0),
                    Expanded(
                      child: Text(
                        log.medicineName,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                    ),
                    Text(
                      timeString,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        color: AppColors.textGrey,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildStreakCard() {
    final badges = _streakStats.badges.isEmpty
        ? StreakCalculator.milestones
              .map(
                (m) => StreakBadge(
                  targetDays: m.days,
                  title: m.title,
                  subtitle: m.subtitle,
                  unlocked: false,
                ),
              )
              .toList()
        : _streakStats.badges;
    final nextBadge = _streakStats.badges.isEmpty
        ? badges.first
        : _streakStats.nextBadge;
    final milestones = Row(
      children: [
        for (final (index, badge) in badges.indexed)
          Expanded(
            child: _milestone(
              badge,
              first: index == 0,
              last: index == badges.length - 1,
              next: badge == nextBadge,
            ),
          ),
      ],
    );
    if (_streakStats.totalTakenDoses == 0 &&
        _streakStats.longestStreak == 0 &&
        _streakStats.currentStreak == 0 &&
        nextBadge != null) {
      final caption = GoogleFonts.inter(fontSize: 13, color: mutedInk);
      return Padding(
        key: const ValueKey('first-target'),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pencapaian', style: heading(15)),
            const SizedBox(height: 4),
            Text(
              'Mulai dari ${nextBadge.targetDays} hari untuk meraih ${nextBadge.title}.',
              style: GoogleFonts.inter(fontSize: 14, color: mutedInk),
            ),
            const SizedBox(height: 10),
            milestones,
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceEvenly,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    'Beruntun ${_streakStats.currentStreak} hari',
                    style: caption,
                  ),
                  Text(
                    'Rekor ${_streakStats.longestStreak} hari',
                    style: caption,
                  ),
                  Text(
                    'Diminum ${_streakStats.totalTakenDoses}×',
                    style: caption,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.emoji_events_outlined,
                color: AppColors.medicalBlue,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text('Pencapaian', style: heading(16)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            nextBadge == null ? 'Semua target tercapai' : 'Target berikutnya',
            style: GoogleFonts.inter(fontSize: 14, color: AppColors.textGrey),
          ),
          const SizedBox(height: 2),
          Text(
            nextBadge == null
                ? 'Semua lencana terbuka'
                : '${nextBadge.title} · ${nextBadge.targetDays} hari',
            style: heading(19),
          ),
          const SizedBox(height: 14),
          milestones,
          const Divider(height: 24, color: Color(0xFFE3E9F1)),
          Row(
            children: [
              Expanded(
                child: _buildStreakStatTile(
                  label: 'Beruntun',
                  count: _streakStats.currentStreak,
                ),
              ),
              Expanded(
                child: _buildStreakStatTile(
                  label: 'Rekor',
                  count: _streakStats.longestStreak,
                ),
              ),
              Expanded(
                child: _buildStreakStatTile(
                  label: 'Diminum',
                  count: _streakStats.totalTakenDoses,
                  unit: '×',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _milestone(
    StreakBadge badge, {
    required bool first,
    required bool last,
    required bool next,
  }) {
    final color = badge.unlocked
        ? positive
        : next
        ? AppColors.medicalBlue
        : mutedInk;
    final state = badge.unlocked
        ? 'Tercapai'
        : next
        ? 'Target berikutnya'
        : 'Belum tercapai';
    final message = '${badge.title}, ${badge.targetDays} hari. $state';
    return Tooltip(
      message: message,
      excludeFromSemantics: true,
      child: Semantics(
        label: message,
        excludeSemantics: true,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Divider(
                    color: first
                        ? Colors.transparent
                        : AppColors.outlineVariant,
                  ),
                ),
                SizedBox.square(
                  dimension: 24,
                  child: Icon(
                    badge.unlocked
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    key: ValueKey('milestone-${badge.targetDays}'),
                    size: badge.unlocked || next ? 22 : 12,
                    color: color,
                  ),
                ),
                Expanded(
                  child: Divider(
                    color: last ? Colors.transparent : AppColors.outlineVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${badge.targetDays} hari',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: color,
                fontWeight: next ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStreakStatTile({
    required String label,
    required int count,
    String unit = ' hari',
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(fontSize: 13, color: AppColors.textGrey),
        ),
        const SizedBox(height: 2.0),
        Text(
          '$count$unit',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 14.0,
            fontWeight: count == 0 ? FontWeight.w500 : FontWeight.bold,
            color: count == 0 ? mutedInk : ink,
          ),
        ),
      ],
    );
  }

  // ==========================================
  // WIDGET BERSAMA
  // ==========================================

  Widget _buildEmptyState() {
    final period = switch (_viewMode) {
      CalendarViewMode.weekly => 'tanggal ini',
      CalendarViewMode.monthly => 'bulan ini',
      CalendarViewMode.yearly => 'tahun ini',
    };
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.history_rounded, color: mutedInk, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Belum ada catatan minum obat untuk $period.',
              style: GoogleFonts.inter(
                color: AppColors.textGrey,
                fontSize: 15,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(HistoryModel log) {
    final timeString =
        '${log.takenAt.hour.toString().padLeft(2, '0')}:${log.takenAt.minute.toString().padLeft(2, '0')}';
    final isMissed = log.status == 'missed';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: _buildLogCard(
        log.medicineName,

        switch (log.status) {
          'missed' => 'Terlewat',
          'taken' => 'Diminum tepat waktu',
          _ => log.status,
        },
        timeString,
        isMissed ? const Color(0xFFB3261E) : positive,
        isMissed ? Icons.cancel_rounded : Icons.check_circle_rounded,
      ),
    );
  }

  Widget _buildCalendarDay(
    String dayName,
    String dayNumber, {
    bool isActive = false,
    bool isCompleted = false,
    bool isMissed = false,
    bool isFuture = false,
  }) {
    Color bg = AppColors.surfaceWhite;
    Color textColor = ink;
    Color subColor = AppColors.textGrey;

    if (isActive) {
      bg = AppColors.medicalBlue;
      textColor = AppColors.surfaceWhite;
      subColor = AppColors.surfaceWhite.withAlpha(200);
    } else if (isFuture) {
      textColor = const Color(0xFF53657A);
      subColor = textColor;
    }

    return Container(
      height: 64,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12.0),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            dayName,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: subColor,
            ),
          ),
          const SizedBox(height: 4.0),
          Text(
            dayNumber,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16.0,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 4.0),
          if (isCompleted)
            Container(
              width: 5.0,
              height: 5.0,
              decoration: const BoxDecoration(
                color: positive,
                shape: BoxShape.circle,
              ),
            )
          else if (isMissed)
            Container(
              width: 5.0,
              height: 5.0,
              decoration: const BoxDecoration(
                color: Color(0xFFEB5757),
                shape: BoxShape.circle,
              ),
            )
          else
            const SizedBox(height: 5.0),
        ],
      ),
    );
  }

  Widget _buildTimeGroupHeader(String title, IconData icon, Color color) {
    return Row(
      children: [
        Icon(icon, color: color, size: 18.0),
        const SizedBox(width: 6.0),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
          decoration: BoxDecoration(
            color: color.withAlpha(25),
            borderRadius: BorderRadius.circular(20.0),
          ),
          child: Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: color,
              letterSpacing: 1.0,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLogCard(
    String title,

    String status,
    String time,
    Color color,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: AppColors.outlineVariant.withAlpha(50)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 8.0,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44.0,
            height: 44.0,
            decoration: BoxDecoration(
              color: color.withAlpha(30),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24.0),
          ),
          const SizedBox(width: 12.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold,
                    fontSize: 16.0,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 2.0),
                Text(
                  status,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(time, style: clockStyle(16, color: ink)),
        ],
      ),
    );
  }
}
