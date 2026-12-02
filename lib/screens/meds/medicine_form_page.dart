import 'package:aplikasi/models/medicine_model.dart';
import 'package:aplikasi/repositories/medicine_repository.dart';
import 'package:aplikasi/services/medicine_events.dart';
import 'package:aplikasi/services/notification_service.dart';
import 'package:aplikasi/utils/app_colors.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Halaman form serbaguna untuk menambah maupun mengubah data obat.
///
/// Isi [medicine] untuk membuka dalam mode **ubah** (kolom terisi otomatis dan
/// saat disimpan akan memperbarui data yang sudah ada). Biarkan null untuk
/// membuka dalam mode **tambah**.
class MedicineFormPage extends StatefulWidget {
  /// Obat yang akan diubah. Jika null, form berjalan dalam mode "tambah".
  final MedicineModel? medicine;

  const MedicineFormPage({super.key, this.medicine});

  /// Menandakan apakah form sedang mengubah obat yang sudah ada.
  bool get isEditing => medicine != null;

  @override
  State<MedicineFormPage> createState() => _MedicineFormPageState();
}

class _MedicineFormPageState extends State<MedicineFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _dosageValueController = TextEditingController();
  final _intervalDaysController = TextEditingController(text: '2');
  final _stockController = TextEditingController();
  final _stockPerDoseController = TextEditingController(text: '1');
  final _refillThresholdController = TextEditingController(text: '5');

  // Lazy agar halaman dapat dirender di widget test tanpa inisialisasi Firebase.
  late final MedicineRepository _repository = MedicineRepository();
  final NotificationService _notificationService = NotificationService();

  /// True selagi proses simpan berjalan; menonaktifkan tombol dan menampilkan
  /// indikator loading supaya user tidak menekan simpan berkali-kali.
  bool _isSaving = false;

  // Pilihan-pilihan yang dipilih user
  String _selectedDosageUnit = 'Tablet';
  String _selectedFrequency = '1x Sehari';
  String _selectedFoodRelation = 'Sesudah Makan';
  List<TimeOfDay> _selectedTimes = [const TimeOfDay(hour: 8, minute: 0)];

  // Jadwal fleksibel
  String _scheduleType = MedicineModel.scheduleDaily;
  Set<int> _selectedDays = {};

  // Durasi pengobatan
  bool _hasDuration = false;
  DateTime _startDate = MedicineModel.dateOnly(DateTime.now());
  DateTime _endDate = MedicineModel.dateOnly(
    DateTime.now(),
  ).add(const Duration(days: 6));

  // Pelacakan stok (opsional)
  bool _trackStock = false;

  static const Map<int, String> _weekdayLabels = {
    1: 'Sen',
    2: 'Sel',
    3: 'Rab',
    4: 'Kam',
    5: 'Jum',
    6: 'Sab',
    7: 'Min',
  };

  static const List<int> _quickDurationDays = [3, 5, 7, 14, 30];

  final Color _selectedColor = AppColors.medicalBlue;

  final List<String> _dosageUnits = [
    'Tablet',
    'Kapsul',
    'Sendok Makan (sdm)',
    'Sendok Teh (sdt)',
    'Tetes',
    'Semprot',
    'Sachet / Bungkus',
  ];
  final List<String> _frequencies = [
    '1x Sehari',
    '2x Sehari',
    '3x Sehari',
    '4x Sehari',
  ];
  final List<String> _foodRelations = [
    'Sebelum Makan',
    'Sesudah Makan',
    'Bersama Makanan',
    'Sebelum Tidur',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.isEditing) {
      _populateFromMedicine(widget.medicine!);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageValueController.dispose();
    _intervalDaysController.dispose();
    _stockController.dispose();
    _stockPerDoseController.dispose();
    _refillThresholdController.dispose();
    super.dispose();
  }

  /// Mengisi kolom-kolom form dari data obat yang sudah ada saat mode ubah.
  void _populateFromMedicine(MedicineModel med) {
    _nameController.text = med.medicineName;

    // Uraikan teks dosis. Mendukung dua format lama:
    //   Lama: "500 mg • Tablet • Sesudah Makan • 1x Sehari" (4 bagian)
    //   Baru: "500 Tablet • Sesudah Makan • 1x Sehari"      (3 bagian)
    final parts = med.dose.split(' • ');
    if (parts.length >= 4) {
      _applyDoseParts(
        dosageAndUnit: parts[0].trim(),
        relation: parts[2].trim(),
        frequency: parts[3].trim(),
      );
    } else if (parts.length == 3) {
      _applyDoseParts(
        dosageAndUnit: parts[0].trim(),
        relation: parts[1].trim(),
        frequency: parts[2].trim(),
      );
    } else {
      // Format tidak dikenali: simpan nilai apa adanya di kolom dosis.
      _dosageValueController.text = med.dose;
    }

    // Uraikan scheduleTime, misalnya "08:00, 20:00"
    _selectedTimes = _parseScheduleTimes(med.scheduleTime);

    // Jadwal fleksibel
    _scheduleType = med.scheduleType;
    _selectedDays = Set<int>.from(med.scheduleDays);
    _intervalDaysController.text =
        med.intervalDays > 1 ? med.intervalDays.toString() : '2';

    // Durasi pengobatan
    final start = med.startDateTime;
    final end = med.endDateTime;
    _hasDuration = start != null || end != null;
    if (start != null) {
      _startDate = start;
    } else {
      _startDate = MedicineModel.dateOnly(med.createdAt);
    }
    if (end != null) {
      _endDate = end;
    } else {
      _endDate = _startDate.add(const Duration(days: 6));
    }

    // Pelacakan stok
    _trackStock = med.tracksStock;
    _stockController.text = med.stock?.toString() ?? '';
    _stockPerDoseController.text = med.stockPerDose.toString();
    _refillThresholdController.text = med.refillThreshold?.toString() ?? '';
  }

  /// Menerapkan komponen dosis yang sudah diuraikan ke state form, sekaligus
  /// mendaftarkan nilai non-standar agar tetap bisa tampil di dropdown/chip.
  void _applyDoseParts({
    required String dosageAndUnit,
    required String relation,
    required String frequency,
  }) {
    final dosageParts = dosageAndUnit.split(' ');
    if (dosageParts.isNotEmpty) {
      _dosageValueController.text = dosageParts[0];
      if (dosageParts.length > 1) {
        final unit = dosageParts.sublist(1).join(' ');
        if (!_dosageUnits.contains(unit)) {
          _dosageUnits.add(unit);
        }
        _selectedDosageUnit = unit;
      }
    }

    if (!_foodRelations.contains(relation)) {
      _foodRelations.add(relation);
    }
    _selectedFoodRelation = relation;

    if (!_frequencies.contains(frequency)) {
      _frequencies.add(frequency);
    }
    _selectedFrequency = frequency;
  }

  /// Menguraikan string jadwal "HH:mm" yang dipisah koma menjadi nilai TimeOfDay.
  /// Jika tidak ada yang valid, dipakai satu waktu default 08:00.
  List<TimeOfDay> _parseScheduleTimes(String scheduleTime) {
    final result = <TimeOfDay>[];
    for (final tStr in scheduleTime.split(',')) {
      final timeParts = tStr.trim().split(':');
      if (timeParts.length == 2) {
        final hour = int.tryParse(timeParts[0]);
        final minute = int.tryParse(timeParts[1]);
        if (hour != null && minute != null) {
          result.add(TimeOfDay(hour: hour, minute: minute));
        }
      }
    }
    if (result.isEmpty) {
      result.add(const TimeOfDay(hour: 8, minute: 0));
    }
    return result;
  }

  /// Menyesuaikan jumlah pemilih waktu (time picker) dengan frekuensi terpilih.
  void _updateTimePickersCount(String frequency) {
    int count = 1;
    if (frequency == '2x Sehari') {
      count = 2;
    } else if (frequency == '3x Sehari') {
      count = 3;
    } else if (frequency == '4x Sehari') {
      count = 4;
    }

    if (_selectedTimes.length < count) {
      final List<TimeOfDay> defaultTimes = [
        const TimeOfDay(hour: 8, minute: 0),
        const TimeOfDay(hour: 20, minute: 0),
        const TimeOfDay(hour: 14, minute: 0),
        const TimeOfDay(hour: 6, minute: 0),
      ];
      while (_selectedTimes.length < count) {
        _selectedTimes.add(
          defaultTimes[_selectedTimes.length % defaultTimes.length],
        );
      }
    } else if (_selectedTimes.length > count) {
      _selectedTimes = _selectedTimes.sublist(0, count);
    }
  }

  /// Memvalidasi, menyimpan (tambah atau perbarui), lalu menjadwalkan ulang notifikasi.
  void _saveMedication() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    if (_scheduleType == MedicineModel.scheduleSpecificDays &&
        _selectedDays.isEmpty) {
      _showError('Pilih minimal satu hari untuk pola jadwal hari tertentu.');
      return;
    }

    if (_hasDuration && _endDate.isBefore(_startDate)) {
      _showError('Tanggal selesai tidak boleh sebelum tanggal mulai.');
      return;
    }

    final int intervalDays = _scheduleType == MedicineModel.scheduleInterval
        ? (int.tryParse(_intervalDaysController.text.trim()) ?? 2).clamp(2, 365)
        : 1;
    final List<int> scheduleDays =
        _scheduleType == MedicineModel.scheduleSpecificDays
        ? (_selectedDays.toList()..sort())
        : const [];

    final String? startDateStr = _hasDuration
        ? MedicineModel.dateKey(_startDate)
        : null;
    final String? endDateStr = _hasDuration
        ? MedicineModel.dateKey(_endDate)
        : null;

    int? stock;
    int stockPerDose = 1;
    int? refillThreshold;
    if (_trackStock) {
      stock = int.tryParse(_stockController.text.trim())?.clamp(0, 999999);
      stockPerDose = (int.tryParse(_stockPerDoseController.text.trim()) ?? 1)
          .clamp(1, 999999);
      final rawThreshold = _refillThresholdController.text.trim();
      refillThreshold = rawThreshold.isEmpty
          ? null
          : int.tryParse(rawThreshold)?.clamp(0, 999999);
    }

    // Urutkan waktu dari yang paling awal ke paling akhir.
    final sortedTimes = List<TimeOfDay>.from(_selectedTimes)
      ..sort((a, b) {
        final aMinutes = a.hour * 60 + a.minute;
        final bMinutes = b.hour * 60 + b.minute;
        return aMinutes.compareTo(bMinutes);
      });

    final String formattedTime = sortedTimes
        .map((t) {
          return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
        })
        .join(', ');

    // Gabungkan dosis, satuan, hubungan makan, dan frekuensi untuk ditampilkan di UI.
    final String doseDescription =
        '${_dosageValueController.text} $_selectedDosageUnit • $_selectedFoodRelation • $_selectedFrequency';

    final existing = widget.medicine;
    final today = MedicineModel.dateKey(DateTime.now());

    // Bangun string status per slot (satu token untuk tiap waktu jadwal). Saat
    // mode ubah, status slot sebelumnya dipertahankan; slot baru yang ditambahkan
    // otomatis berstatus 'pending'. Obat baru seluruhnya dimulai 'pending'.
    final int slotCount = sortedTimes.length;
    final List<String> slotStatuses;
    if (existing != null && existing.statusDate == today) {
      // Pertahankan status slot lama dengan mencocokkan waktu (jam-menit), bukan
      // urutan di list. User bisa saja mengubah salah satu waktu di sesi ini
      // (yang membuat slot diurutkan ulang), sehingga penyalinan berbasis urutan
      // bisa menempelkan tanda mis. 'taken' ke dosis yang salah. Waktu yang
      // benar-benar baru kembali ke status 'pending'.
      final prevTimes = existing.scheduleTimes;
      final prevStatuses = existing.slotStatuses;
      final statusByTime = <String, String>{
        for (int i = 0; i < prevTimes.length && i < prevStatuses.length; i++)
          prevTimes[i]: prevStatuses[i],
      };
      slotStatuses = sortedTimes.map((t) {
        final label =
            '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
        return statusByTime[label] ?? 'pending';
      }).toList();
    } else {
      slotStatuses = List.filled(slotCount, 'pending');
    }

    final medicine = MedicineModel(
      id: existing?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      medicineName: _nameController.text.trim(),
      dose: doseDescription,
      scheduleTime: formattedTime,
      status: MedicineModel.joinStatuses(slotStatuses),
      statusDate: today,
      enableNotification: existing?.enableNotification ?? true,
      createdAt: existing?.createdAt ?? DateTime.now(),
      scheduleType: _scheduleType,
      scheduleDays: scheduleDays,
      intervalDays: intervalDays,
      startDate: startDateStr,
      endDate: endDateStr,
      stock: stock,
      stockPerDose: stockPerDose,
      refillThreshold: refillThreshold,
    );

    // Bungkus dengan try/catch: tanpa ini, kegagalan write (mis. Firestore
    // menolak karena email belum terverifikasi → 'permission-denied', atau
    // tidak ada koneksi) akan melempar exception yang tidak tertangkap sehingga
    // halaman diam tanpa umpan balik. Loading state mencegah tekan berulang.
    // Hanya kegagalan *write* (repository) yang menghentikan alur dan menandai
    // simpan gagal. Penjadwalan notifikasi/alarm sengaja TIDAK ikut menahan
    // hasil simpan: panggilan plugin (Alarm.set / zonedSchedule) bisa
    // menggantung bila izin exact-alarm/notifikasi belum diberikan atau
    // platform channel tak merespons — dan bila di-await langsung, tombol akan
    // berputar selamanya walau obat sudah tersimpan. Jadi: simpan dulu,
    // tampilkan sukses, lalu jadwalkan notif secara best-effort.
    setState(() => _isSaving = true);
    try {
      if (widget.isEditing) {
        await _repository.updateMedicine(medicine);
      } else {
        await _repository.addMedicine(medicine);
      }
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showError(
        e.code == 'permission-denied'
            ? 'Gagal menyimpan: email Anda belum terverifikasi. Buka link '
                  'verifikasi di email Anda, lalu coba lagi.'
            : 'Gagal menyimpan obat. Periksa koneksi internet Anda lalu coba lagi.',
      );
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showError(
        'Gagal menyimpan obat. Periksa koneksi internet Anda lalu coba lagi.',
      );
      return;
    }

    // Write sukses → segera lepas loading, beri tahu layar lain, dan tampilkan sukses.
    notifyMedicineDataChanged();
    if (!mounted) return;
    setState(() => _isSaving = false);
    _showSuccessSheet();

    // Best-effort: jadwalkan notif/alarm tanpa memblokir. Diberi timeout agar
    // panggilan plugin yang menggantung tidak menjadi kebocoran; kegagalan di
    // sini tidak membatalkan simpan (obat sudah tersimpan) dan sudah ditelan di
    // dalam masing-masing service (di-log, tidak dilempar).
    _scheduleNotifications(medicine);
  }

  /// Menjadwalkan (ulang) notifikasi & alarm untuk [medicine] secara terpisah
  /// dari alur simpan, sehingga penjadwalan yang lambat/menggantung tidak pernah
  /// membekukan tombol simpan. Semua kegagalan hanya di-log.
  Future<void> _scheduleNotifications(MedicineModel medicine) async {
    try {
      await () async {
        if (widget.isEditing) {
          await _notificationService.cancelForMedicine(medicine.id);
        }
        await _notificationService.scheduleForMedicine(medicine);
        if (medicine.tracksStock && medicine.isLowStock) {
          await _notificationService.notifyLowStockIfNeeded(medicine);
        }
      }().timeout(const Duration(seconds: 8));
    } catch (_) {
      // Diabaikan: obat sudah tersimpan. rescheduleAll() saat app dibuka lagi
      // akan mencoba memasang ulang pengingat yang gagal di sini.
    }
  }

  /// Menampilkan pesan error simpan lewat SnackBar merah.
  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.inter()),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  /// Menampilkan bottom sheet sukses, dengan teks yang menyesuaikan mode tambah/ubah.
  void _showSuccessSheet() {
    final String title = widget.isEditing
        ? 'Obat Berhasil Diperbarui'
        : 'Obat Berhasil Disimpan';
    final String message = widget.isEditing
        ? '${_nameController.text} (${_dosageValueController.text} $_selectedDosageUnit) telah diperbarui.'
        : '${_nameController.text} (${_dosageValueController.text} $_selectedDosageUnit) telah ditambahkan ke daftar obat Anda.';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      enableDrag: false,
      builder: (BuildContext context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24.0),
              topRight: Radius.circular(24.0),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64.0,
                height: 64.0,
                decoration: BoxDecoration(
                  color: _selectedColor.withAlpha(25),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: _selectedColor,
                    size: 40.0,
                  ),
                ),
              ),
              const SizedBox(height: 16.0),
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20.0,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 8.0),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 14.0,
                  color: AppColors.textGrey,
                ),
              ),
              const SizedBox(height: 24.0),
              SizedBox(
                width: double.infinity,
                height: 52.0,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context); // Tutup bottom sheet
                    Navigator.pop(
                      context,
                      true,
                    ); // Kembali ke daftar dengan penanda untuk memuat ulang
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _selectedColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                  ),
                  child: Text(
                    'Kembali ke Dashboard',
                    style: GoogleFonts.inter(
                      fontSize: 16.0,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundBlue,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.textDark,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.isEditing ? 'Ubah Detail Obat' : 'Tambah Obat Baru',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 20.0,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Bagian 1: Informasi Dasar
                _buildSectionHeader('Informasi Dasar'),
                const SizedBox(height: 12.0),
                _buildCard(child: _buildBasicInfoSection()),
                const SizedBox(height: 24.0),

                // Bagian 2: Aturan Pakai & Waktu
                _buildSectionHeader('Aturan Pakai & Waktu'),
                const SizedBox(height: 12.0),
                _buildCard(child: _buildScheduleSection()),
                const SizedBox(height: 24.0),

                // Bagian 3: Durasi Pengobatan
                _buildSectionHeader('Durasi Pengobatan'),
                const SizedBox(height: 12.0),
                _buildCard(child: _buildDurationSection()),
                const SizedBox(height: 24.0),

                // Bagian 4: Stok Obat (Opsional)
                _buildSectionHeader('Stok Obat (Opsional)'),
                const SizedBox(height: 12.0),
                _buildCard(child: _buildStockSection()),
                const SizedBox(height: 24.0),

                // Button Simpan
                _buildSaveButton(),
                const SizedBox(height: 24.0),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Pembangun bagian-bagian (section)
  // ---------------------------------------------------------------------------

  Widget _buildBasicInfoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Nama Obat
        _buildLabel('Nama Obat'),
        TextFormField(
          controller: _nameController,
          style: GoogleFonts.inter(color: AppColors.textDark, fontSize: 14.0),
          decoration: _buildInputDecoration(
            hint: 'Contoh: Paracetamol, Amoxicillin',
            icon: Icons.edit_note_rounded,
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Nama obat tidak boleh kosong';
            }
            return null;
          },
        ),
        const SizedBox(height: 16.0),

        // Dosis & Satuan
        Row(
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Dosis'),
                  TextFormField(
                    controller: _dosageValueController,
                    keyboardType: TextInputType.number,
                    style: GoogleFonts.inter(
                      color: AppColors.textDark,
                      fontSize: 14.0,
                    ),
                    decoration: _buildInputDecoration(
                      hint: 'Contoh: 500',
                      icon: Icons.scale_rounded,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12.0),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Satuan'),
                  _buildDropdown(
                    value: _selectedDosageUnit,
                    items: _dosageUnits,
                    horizontalPadding: 12.0,
                    onChanged: (newValue) {
                      if (newValue != null) {
                        setState(() => _selectedDosageUnit = newValue);
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildScheduleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Frekuensi
        _buildLabel('Frekuensi'),
        _buildDropdown(
          value: _selectedFrequency,
          items: _frequencies,
          horizontalPadding: 16.0,
          onChanged: (newValue) {
            if (newValue != null) {
              setState(() {
                _selectedFrequency = newValue;
                _updateTimePickersCount(newValue);
              });
            }
          },
        ),
        const SizedBox(height: 16.0),

        // Hubungan dengan Makanan
        _buildLabel('Hubungan dengan Makanan'),
        Wrap(
          spacing: 8.0,
          runSpacing: 8.0,
          children: _foodRelations.map((relation) {
            final isSelected = _selectedFoodRelation == relation;
            return ChoiceChip(
              label: Text(relation),
              selected: isSelected,
              onSelected: (selected) {
                if (selected) {
                  setState(() => _selectedFoodRelation = relation);
                }
              },
              selectedColor: _selectedColor.withAlpha(40),
              labelStyle: GoogleFonts.inter(
                fontSize: 13.0,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? _selectedColor : AppColors.textGrey,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10.0),
                side: BorderSide(
                  color: isSelected
                      ? _selectedColor
                      : AppColors.outlineVariant.withAlpha(150),
                  width: isSelected ? 1.5 : 1.0,
                ),
              ),
              showCheckmark: false,
              backgroundColor: Colors.transparent,
            );
          }).toList(),
        ),
        const SizedBox(height: 16.0),

        // Pola Jadwal (Fleksibel)
        _buildLabel('Pola Jadwal'),
        Wrap(
          spacing: 8.0,
          runSpacing: 8.0,
          children: [
            _buildScheduleTypeChip('Setiap Hari', MedicineModel.scheduleDaily),
            _buildScheduleTypeChip(
              'Hari Tertentu',
              MedicineModel.scheduleSpecificDays,
            ),
            _buildScheduleTypeChip(
              'Tiap X Hari',
              MedicineModel.scheduleInterval,
            ),
          ],
        ),
        if (_scheduleType == MedicineModel.scheduleSpecificDays) ...[
          const SizedBox(height: 12.0),
          Wrap(
            spacing: 6.0,
            runSpacing: 6.0,
            children: _weekdayLabels.entries.map((entry) {
              final isSelected = _selectedDays.contains(entry.key);
              return ChoiceChip(
                label: Text(entry.value),
                selected: isSelected,
                onSelected: (selected) {
                  setState(() {
                    if (selected) {
                      _selectedDays.add(entry.key);
                    } else {
                      _selectedDays.remove(entry.key);
                    }
                  });
                },
                selectedColor: _selectedColor.withAlpha(40),
                labelStyle: GoogleFonts.inter(
                  fontSize: 12.0,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? _selectedColor : AppColors.textGrey,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.0),
                  side: BorderSide(
                    color: isSelected
                        ? _selectedColor
                        : AppColors.outlineVariant.withAlpha(150),
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                showCheckmark: false,
                backgroundColor: Colors.transparent,
              );
            }).toList(),
          ),
        ],
        if (_scheduleType == MedicineModel.scheduleInterval) ...[
          const SizedBox(height: 12.0),
          _buildLabel('Ulangi setiap (hari)'),
          TextFormField(
            controller: _intervalDaysController,
            keyboardType: TextInputType.number,
            style: GoogleFonts.inter(color: AppColors.textDark, fontSize: 14.0),
            decoration: _buildInputDecoration(
              hint: 'Contoh: 2 (tiap 2 hari)',
              icon: Icons.repeat_rounded,
            ),
            validator: (value) {
              if (_scheduleType != MedicineModel.scheduleInterval) return null;
              final parsed = int.tryParse(value?.trim() ?? '');
              if (parsed == null || parsed < 2 || parsed > 365) {
                return 'Masukkan angka antara 2 sampai 365 hari';
              }
              return null;
            },
          ),
        ],
        const SizedBox(height: 16.0),

        // Waktu Konsumsi (Alarm)
        _buildLabel(
          _selectedFrequency == 'Sesuai Kebutuhan'
              ? 'Waktu Konsumsi (Opsional)'
              : 'Waktu Konsumsi (Alarm)',
        ),
        Column(
          children: List.generate(_selectedTimes.length, (index) {
            final timeStr = _selectedTimes[index].format(context);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: InkWell(
                onTap: () async {
                  final TimeOfDay? picked = await showTimePicker(
                    context: context,
                    initialTime: _selectedTimes[index],
                  );
                  if (picked != null && picked != _selectedTimes[index]) {
                    setState(() {
                      _selectedTimes[index] = picked;
                    });
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 14.0,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.outlineVariant),
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            color: AppColors.textGrey,
                          ),
                          const SizedBox(width: 12.0),
                          Text(
                            _selectedFrequency == 'Sesuai Kebutuhan'
                                ? 'Waktu: $timeStr'
                                : 'Alarm ke-${index + 1}: $timeStr',
                            style: GoogleFonts.inter(
                              color: AppColors.textDark,
                              fontSize: 14.0,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'Ubah Waktu',
                        style: GoogleFonts.inter(
                          color: AppColors.medicalBlue,
                          fontSize: 13.0,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  ChoiceChip _buildScheduleTypeChip(String label, String type) {
    final isSelected = _scheduleType == type;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (!selected) return;
        setState(() {
          _scheduleType = type;
          if (type == MedicineModel.scheduleSpecificDays &&
              _selectedDays.isEmpty) {
            _selectedDays = {DateTime.now().weekday};
          }
          if (type == MedicineModel.scheduleInterval &&
              (int.tryParse(_intervalDaysController.text.trim()) ?? 0) < 2) {
            _intervalDaysController.text = '2';
          }
        });
      },
      selectedColor: _selectedColor.withAlpha(40),
      labelStyle: GoogleFonts.inter(
        fontSize: 13.0,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? _selectedColor : AppColors.textGrey,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10.0),
        side: BorderSide(
          color: isSelected
              ? _selectedColor
              : AppColors.outlineVariant.withAlpha(150),
          width: isSelected ? 1.5 : 1.0,
        ),
      ),
      showCheckmark: false,
      backgroundColor: Colors.transparent,
    );
  }

  Widget _buildDurationSection() {
    final dateFmt = DateFormat('d MMM yyyy', 'id_ID');
    final totalDays = _endDate.difference(_startDate).inDays + 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8.0,
          runSpacing: 8.0,
          children: [
            _buildDurationModeChip('Rutin (Tanpa Batas)', false),
            _buildDurationModeChip('Durasi Terbatas', true),
          ],
        ),
        if (_hasDuration) ...[
          const SizedBox(height: 16.0),
          Row(
            children: [
              Expanded(
                child: _buildDatePickerField(
                  label: 'Tanggal Mulai',
                  value: dateFmt.format(_startDate),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _startDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) {
                      setState(() {
                        _startDate = MedicineModel.dateOnly(picked);
                        if (_endDate.isBefore(_startDate)) {
                          _endDate = _startDate;
                        }
                      });
                    }
                  },
                ),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: _buildDatePickerField(
                  label: 'Tanggal Selesai',
                  value: dateFmt.format(_endDate),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _endDate.isBefore(_startDate)
                          ? _startDate
                          : _endDate,
                      firstDate: _startDate,
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) {
                      setState(() {
                        _endDate = MedicineModel.dateOnly(picked);
                      });
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12.0),
          _buildLabel('Pilihan Durasi Cepat'),
          Wrap(
            spacing: 8.0,
            runSpacing: 8.0,
            children: _quickDurationDays.map((days) {
              final isSelected = totalDays == days;
              return ChoiceChip(
                label: Text('$days Hari'),
                selected: isSelected,
                onSelected: (_) {
                  setState(() {
                    _endDate = _startDate.add(Duration(days: days - 1));
                  });
                },
                selectedColor: _selectedColor.withAlpha(40),
                labelStyle: GoogleFonts.inter(
                  fontSize: 12.0,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? _selectedColor : AppColors.textGrey,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.0),
                  side: BorderSide(
                    color: isSelected
                        ? _selectedColor
                        : AppColors.outlineVariant.withAlpha(150),
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                showCheckmark: false,
                backgroundColor: Colors.transparent,
              );
            }).toList(),
          ),
          const SizedBox(height: 10.0),
          Text(
            'Total ${totalDays < 1 ? 0 : totalDays} hari pengobatan',
            style: GoogleFonts.inter(
              fontSize: 12.0,
              fontWeight: FontWeight.w600,
              color: AppColors.medicalBlue,
            ),
          ),
        ],
      ],
    );
  }

  ChoiceChip _buildDurationModeChip(String label, bool limited) {
    final isSelected = _hasDuration == limited;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setState(() => _hasDuration = limited);
        }
      },
      selectedColor: _selectedColor.withAlpha(40),
      labelStyle: GoogleFonts.inter(
        fontSize: 13.0,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? _selectedColor : AppColors.textGrey,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10.0),
        side: BorderSide(
          color: isSelected
              ? _selectedColor
              : AppColors.outlineVariant.withAlpha(150),
          width: isSelected ? 1.5 : 1.0,
        ),
      ),
      showCheckmark: false,
      backgroundColor: Colors.transparent,
    );
  }

  Widget _buildDatePickerField({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(label),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12.0),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12.0,
              vertical: 14.0,
            ),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.outlineVariant),
              borderRadius: BorderRadius.circular(12.0),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 16.0,
                  color: AppColors.textGrey,
                ),
                const SizedBox(width: 8.0),
                Expanded(
                  child: Text(
                    value,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStockSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Lacak Sisa Stok',
                    style: GoogleFonts.inter(
                      fontSize: 14.0,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    'Stok otomatis berkurang setiap dosis diminum.',
                    style: GoogleFonts.inter(
                      fontSize: 12.0,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: _trackStock,
              activeThumbColor: AppColors.wellnessGreen,
              onChanged: (value) {
                setState(() => _trackStock = value);
              },
            ),
          ],
        ),
        if (_trackStock) ...[
          const SizedBox(height: 16.0),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel('Stok Saat Ini'),
                    TextFormField(
                      controller: _stockController,
                      keyboardType: TextInputType.number,
                      style: GoogleFonts.inter(
                        color: AppColors.textDark,
                        fontSize: 14.0,
                      ),
                      decoration: _buildInputDecoration(
                        hint: 'Contoh: 30',
                        icon: Icons.inventory_2_outlined,
                      ),
                      validator: (value) {
                        if (!_trackStock) return null;
                        final parsed = int.tryParse(value?.trim() ?? '');
                        if (parsed == null || parsed < 0) {
                          return 'Masukkan angka ≥ 0';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel('Per Minum'),
                    TextFormField(
                      controller: _stockPerDoseController,
                      keyboardType: TextInputType.number,
                      style: GoogleFonts.inter(
                        color: AppColors.textDark,
                        fontSize: 14.0,
                      ),
                      decoration: _buildInputDecoration(
                        hint: 'Default: 1',
                        icon: Icons.medication_outlined,
                      ),
                      validator: (value) {
                        if (!_trackStock) return null;
                        final parsed = int.tryParse(value?.trim() ?? '');
                        if (parsed == null || parsed < 1) {
                          return 'Minimal 1';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14.0),
          _buildLabel('Ingatkan Saat Stok ≤'),
          TextFormField(
            controller: _refillThresholdController,
            keyboardType: TextInputType.number,
            style: GoogleFonts.inter(color: AppColors.textDark, fontSize: 14.0),
            decoration: _buildInputDecoration(
              hint: 'Opsional, contoh: 5',
              icon: Icons.notifications_active_outlined,
            ),
            validator: (value) {
              if (!_trackStock) return null;
              final trimmed = value?.trim() ?? '';
              if (trimmed.isEmpty) return null;
              final parsed = int.tryParse(trimmed);
              if (parsed == null || parsed < 0) {
                return 'Masukkan angka ≥ 0';
              }
              return null;
            },
          ),
        ],
      ],
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 54.0,
      child: ElevatedButton(
        onPressed: _isSaving ? null : _saveMedication,
        style: ElevatedButton.styleFrom(
          backgroundColor: _selectedColor,
          foregroundColor: Colors.white,
          disabledBackgroundColor: _selectedColor.withAlpha(120),
          disabledForegroundColor: Colors.white,
          elevation: 4.0,
          shadowColor: _selectedColor.withAlpha(80),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0),
          ),
        ),
        child: _isSaving
            ? const SizedBox(
                width: 22.0,
                height: 22.0,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.save_rounded, size: 20.0),
                  const SizedBox(width: 8.0),
                  Text(
                    widget.isEditing ? 'Simpan Perubahan' : 'Simpan Obat',
                    style: GoogleFonts.inter(
                      fontSize: 16.0,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Widget bantu yang bisa dipakai ulang
  // ---------------------------------------------------------------------------

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: GoogleFonts.plusJakartaSans(
        fontSize: 16.0,
        fontWeight: FontWeight.bold,
        color: AppColors.textDark,
      ),
    );
  }

  Widget _buildCard({required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: AppColors.outlineVariant.withAlpha(60)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(6),
            blurRadius: 10.0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16.0),
      child: child,
    );
  }

  Widget _buildLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 13.0,
          fontWeight: FontWeight.w600,
          color: AppColors.textDark.withAlpha(200),
        ),
      ),
    );
  }

  /// Dropdown bergaya yang dipakai ulang untuk pemilih satuan maupun frekuensi.
  Widget _buildDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    required double horizontalPadding,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.outlineVariant),
        borderRadius: BorderRadius.circular(12.0),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.textGrey,
          ),
          style: GoogleFonts.inter(color: AppColors.textDark, fontSize: 14.0),
          items: items.map((String item) {
            return DropdownMenuItem<String>(value: item, child: Text(item));
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  InputDecoration _buildInputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.inter(
        fontSize: 14.0,
        color: AppColors.textGrey.withAlpha(160),
      ),
      prefixIcon: Icon(icon, color: AppColors.textGrey, size: 20.0),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16.0,
        vertical: 16.0,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.0),
        borderSide: const BorderSide(color: AppColors.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.0),
        borderSide: const BorderSide(color: AppColors.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.0),
        borderSide: BorderSide(color: _selectedColor, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.0),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.0),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.0),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
      errorStyle: GoogleFonts.inter(fontSize: 12.0, color: Colors.redAccent),
    );
  }
}
