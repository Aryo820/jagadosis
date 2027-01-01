import 'package:aplikasi/screens/schedule_style.dart';
import 'package:aplikasi/models/medicine_model.dart';
import 'package:aplikasi/repositories/medicine_repository.dart';
import 'package:aplikasi/screens/meds/medicine_form_page.dart';
import 'package:aplikasi/services/medicine_events.dart';
import 'package:aplikasi/services/notification_service.dart';
import 'package:aplikasi/utils/app_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class MedsPage extends StatefulWidget {
  const MedsPage({super.key, this.medicines});
  final MedicineRepository? medicines;

  @override
  State<MedsPage> createState() => _MedsPageState();
}

class _MedsPageState extends State<MedsPage> {
  late final MedicineRepository _medicineRepo =
      widget.medicines ?? MedicineRepository();
  List<MedicineModel> _medicines = [];
  bool _isLoading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    medicineDataRevision.addListener(_onMedicineDataChanged);
    _loadMedicines();
  }

  @override
  void dispose() {
    medicineDataRevision.removeListener(_onMedicineDataChanged);
    super.dispose();
  }

  void _onMedicineDataChanged() {
    if (mounted) _loadMedicines();
  }

  /// Mengambil semua obat dari database.
  Future<void> _loadMedicines() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final list = await _medicineRepo.getAllMedicines();
      if (!mounted) return;
      setState(() {
        _medicines = list;
        _isLoading = false;
        _failed = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _failed = true;
      });
    }
  }

  /// Menghapus obat berdasarkan ID, membatalkan notifikasinya, lalu memuat ulang daftar.
  Future<void> _deleteMedicine(String id) async {
    // Batalkan notifikasi terjadwal sebelum menghapus dari database
    await NotificationService().cancelForMedicine(id);
    await _medicineRepo.deleteMedicine(id);
    notifyMedicineDataChanged();
    _loadMedicines();
  }

  /// Membuka dialog isi ulang stok obat, menyimpan ke Firestore, dan memperbarui
  /// notifikasi stok menipis.
  Future<void> _showRefillDialog(MedicineModel medicine) async {
    final controller = TextEditingController(text: '10');
    final int? addedAmount = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20.0),
          ),
          title: Text(
            'Isi ulang stok',
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.bold,
              color: ink,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${medicine.medicineName} • Sisa saat ini: ${medicine.stock ?? 0}',
                style: GoogleFonts.inter(
                  fontSize: 13.0,
                  color: AppColors.textGrey,
                ),
              ),
              const SizedBox(height: 12.0),
              Wrap(
                spacing: 8.0,
                children: [10, 20, 30].map((preset) {
                  return ActionChip(
                    label: Text('+$preset'),
                    onPressed: () {
                      controller.text = preset.toString();
                    },
                    labelStyle: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.medicalBlue,
                    ),
                    backgroundColor: AppColors.primaryContainer.withAlpha(80),
                    side: BorderSide.none,
                  );
                }).toList(),
              ),
              const SizedBox(height: 12.0),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Jumlah tambahan',
                  hintText: 'Contoh: 10',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                final parsed = int.tryParse(controller.text.trim());
                if (parsed == null || parsed <= 0) return;
                Navigator.pop(dialogContext, parsed);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: positive,
                foregroundColor: Colors.white,
              ),
              child: const Text('Tambah'),
            ),
          ],
        );
      },
    );
    controller.dispose();

    if (addedAmount == null || addedAmount <= 0) return;

    final updated = medicine.refillStock(addedAmount);
    await _medicineRepo.updateMedicine(updated);
    await NotificationService().notifyLowStockIfNeeded(updated);
    notifyMedicineDataChanged();
    await _loadMedicines();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Stok ${medicine.medicineName} ditambah menjadi ${updated.stock}.',
          style: GoogleFonts.inter(),
        ),
        backgroundColor: positive,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeMeds = _medicines.where((m) => !m.isExpired()).toList();
    final finishedMeds = _medicines.where((m) => m.isExpired()).toList();

    return Scaffold(
      backgroundColor: sheet,
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Judul bagian
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,

              children: [
                Text(
                  'Daftar obat aktif',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold,
                    fontSize: 20.0,
                    color: ink,
                  ),
                ),
                if (!_isLoading && !_failed)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10.0,
                      vertical: 4.0,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer.withAlpha(50),
                      borderRadius: BorderRadius.circular(20.0),
                    ),
                    child: Text(
                      '${activeMeds.length} obat',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.medicalBlue,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16.0),

            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 40.0),
                  child: CircularProgressIndicator(
                    color: AppColors.medicalBlue,
                  ),
                ),
              )
            else if (_failed)
              LoadFailure(_loadMedicines)
            else if (_medicines.isEmpty)
              _buildEmptyState()
            else ...[
              if (activeMeds.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16.0),
                  child: Text(
                    'Tidak ada obat aktif saat ini.',
                    style: GoogleFonts.inter(
                      fontSize: 13.0,
                      color: AppColors.textGrey,
                    ),
                  ),
                )
              else
                ...activeMeds.map((m) => _buildMedCardWrapper(context, m)),
              if (finishedMeds.isNotEmpty) ...[
                const SizedBox(height: 16.0),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  runSpacing: 8,
                  spacing: 12,
                  children: [
                    Text(
                      'Pengobatan selesai',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.bold,
                        fontSize: 16.0,
                        color: AppColors.textGrey,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10.0,
                        vertical: 4.0,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.outlineVariant.withAlpha(70),
                        borderRadius: BorderRadius.circular(20.0),
                      ),
                      child: Text(
                        '${finishedMeds.length} selesai',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textGrey,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12.0),
                ...finishedMeds.map((m) => _buildMedCardWrapper(context, m)),
              ],
            ],
            const SizedBox(height: 72.0),
          ],
        ),
      ),
      floatingActionButton: _medicines.isEmpty && !_failed
          ? null
          : _addButton(),
    );
  }

  Widget _addButton() => FloatingActionButton.extended(
    shape: actionShape,
    elevation: 0,
    onPressed: () async {
      final result = await Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const MedicineFormPage()),
      );
      if (result == true) {
        _loadMedicines();
      }
    },
    backgroundColor: AppColors.medicalBlue,
    foregroundColor: AppColors.surfaceWhite,
    icon: const Icon(Icons.add_rounded),
    label: Text(
      'Tambah obat',
      style: GoogleFonts.inter(fontWeight: FontWeight.bold),
    ),
  );

  Widget _buildMedCardWrapper(BuildContext context, MedicineModel medicine) {
    final parts = medicine.dose.split(' • ');
    final isOldFormat = parts.length >= 4;

    final dosage = parts.isNotEmpty ? parts[0] : medicine.dose;
    final form = isOldFormat ? parts[1] : '';
    final relation = isOldFormat
        ? parts[2]
        : (parts.length > 1 ? parts[1] : '');
    final frequency = isOldFormat
        ? parts[3]
        : (parts.length > 2 ? parts[2] : '');

    // Petakan teks bentuk atau dosis ke ikon dan warna yang sesuai
    IconData icon = Icons.medication_rounded;
    Color color = AppColors.medicalBlue;

    final checkText = (form.isNotEmpty ? form : dosage).toLowerCase();
    if (checkText.contains('kapsul')) {
      icon = Icons.healing_rounded;
      color = positive;
    } else if (checkText.contains('sirup') ||
        checkText.contains('sendok') ||
        checkText.contains('ml')) {
      icon = Icons.vaccines_rounded;
      color = const Color(0xFF934700);
    } else if (checkText.contains('tetes')) {
      icon = Icons.opacity_rounded;
      color = Colors.teal;
    }

    final doseText = isOldFormat
        ? '$dosage${form.isNotEmpty ? ' • 1 $form' : ''}'
        : dosage;
    final instructionText =
        '${medicineLabel(frequency.isNotEmpty ? frequency : '1x Sehari')}${relation.isNotEmpty ? ' • ${medicineLabel(relation)}' : ''}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: _buildMedCard(
        context,
        medicine.medicineName,
        doseText,
        instructionText,
        medicine.scheduleTime,
        icon,
        color,
        medicineId: medicine.id,
        medicine: medicine,
      ),
    );
  }

  /// Tampilan kosong yang rapi ketika belum ada obat yang terdaftar.
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: (MediaQuery.sizeOf(context).height * .12).clamp(32, 120),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: AppColors.medicalBlue.withAlpha(20),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.medical_services_outlined,
                size: 64.0,
                color: AppColors.medicalBlue,
              ),
            ),
            const SizedBox(height: 20.0),
            Text(
              'Belum ada obat',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18.0,
                fontWeight: FontWeight.bold,
                color: ink,
              ),
            ),
            const SizedBox(height: 8.0),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(
                'Tambahkan nama, dosis, dan waktu minum obat untuk membuat jadwal.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 14.0,
                  color: AppColors.textGrey,
                ),
              ),
            ),
            const SizedBox(height: 20),
            _addButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.0, color: color),
          const SizedBox(width: 4.0),
          Flexible(
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildMetaBadges(MedicineModel medicine) {
    final badges = <Widget>[];

    if (medicine.isFlexibleSchedule) {
      badges.add(
        _buildInfoBadge(
          icon: Icons.event_repeat_rounded,
          label: medicine.scheduleSummary,
          color: AppColors.medicalBlue,
        ),
      );
    }

    if (medicine.isExpired()) {
      badges.add(
        _buildInfoBadge(
          icon: Icons.check_circle_outline_rounded,
          label: 'Selesai',
          color: AppColors.textGrey,
        ),
      );
    } else if (medicine.isNotStartedYet() && medicine.startDateTime != null) {
      final startStr = DateFormat(
        'd MMM',
        'id_ID',
      ).format(medicine.startDateTime!);
      badges.add(
        _buildInfoBadge(
          icon: Icons.schedule_rounded,
          label: 'Mulai $startStr',
          color: AppColors.medicalBlue,
        ),
      );
    } else {
      final remaining = medicine.remainingDays();
      if (remaining != null) {
        badges.add(
          _buildInfoBadge(
            icon: Icons.timelapse_rounded,
            label: 'Sisa $remaining hari',
            color: Colors.teal,
          ),
        );
      }
    }

    if (medicine.tracksStock) {
      if (medicine.isOutOfStock) {
        badges.add(
          _buildInfoBadge(
            icon: Icons.warning_amber_rounded,
            label: 'Stok habis',
            color: Colors.redAccent,
          ),
        );
      } else if (medicine.isLowStock) {
        badges.add(
          _buildInfoBadge(
            icon: Icons.inventory_2_outlined,
            label: 'Stok ${medicine.stock} • Menipis',
            color: Colors.orange.shade800,
          ),
        );
      } else {
        final days = medicine.estimatedDaysLeft;
        final suffix = (days != null && days > 0)
            ? ' · sekitar $days hari'
            : '';
        badges.add(
          _buildInfoBadge(
            icon: Icons.inventory_2_outlined,
            label: 'Stok ${medicine.stock}$suffix',
            color: positive,
          ),
        );
      }
    }

    return badges;
  }

  /// Membangun kartu obat dinamis lengkap dengan lencana jadwal/durasi/stok,
  /// aksi isi ulang stok, serta menu ubah/hapus.
  Widget _buildMedCard(
    BuildContext context,
    String name,
    String dosage,
    String instructions,
    String timeInfo,
    IconData icon,
    Color color, {
    required String medicineId,
    required MedicineModel medicine,
  }) {
    final isExpired = medicine.isExpired();
    final cardColor = isExpired ? AppColors.textGrey : color;
    final badges = _buildMetaBadges(medicine);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isExpired
            ? AppColors.surfaceWhite.withAlpha(200)
            : AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(
          color: medicine.isLowStock && !isExpired
              ? Colors.orange.withAlpha(110)
              : AppColors.outlineVariant.withAlpha(50),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(5),
            blurRadius: 8.0,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: cardColor.withAlpha(25),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: cardColor, size: 24.0),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: isExpired ? AppColors.textGrey : ink,
                    ),
                  ),
                  const SizedBox(height: 4.0),
                  Text(
                    dosage,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: ink.withAlpha(isExpired ? 140 : 200),
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    instructions,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      height: 1.4,
                      color: AppColors.textGrey,
                    ),
                  ),
                  const SizedBox(height: 10.0),
                  Row(
                    children: [
                      const Icon(
                        Icons.access_time_rounded,
                        size: 14.0,
                        color: AppColors.textGrey,
                      ),
                      const SizedBox(width: 4.0),
                      Expanded(child: Text(timeInfo, style: clockStyle(15))),
                    ],
                  ),
                  if (badges.isNotEmpty) ...[
                    const SizedBox(height: 8.0),
                    Wrap(spacing: 6.0, runSpacing: 6.0, children: badges),
                  ],
                  if (medicine.isLowStock && !isExpired) ...[
                    const SizedBox(height: 8.0),
                    InkWell(
                      onTap: () => _showRefillDialog(medicine),
                      borderRadius: BorderRadius.circular(8.0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10.0,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: positive.withAlpha(20),
                          borderRadius: BorderRadius.circular(8.0),
                          border: Border.all(color: positive.withAlpha(80)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.add_box_outlined,
                              size: 14.0,
                              color: positive,
                            ),
                            const SizedBox(width: 4.0),
                            Text(
                              'Isi ulang stok',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: positive,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              icon: const Icon(
                Icons.more_vert_rounded,
                color: AppColors.textGrey,
              ),
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  backgroundColor: Colors.transparent,
                  builder: (context) {
                    return Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(20.0),
                          topRight: Radius.circular(20.0),
                        ),
                      ),
                      child: SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(height: 8.0),
                            if (medicine.tracksStock)
                              ListTile(
                                leading: const Icon(
                                  Icons.add_box_rounded,
                                  color: positive,
                                ),
                                title: Text(
                                  'Isi ulang stok',
                                  style: GoogleFonts.inter(
                                    color: positive,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                onTap: () {
                                  Navigator.pop(context);
                                  if (!mounted) return;
                                  _showRefillDialog(medicine);
                                },
                              ),
                            ListTile(
                              leading: const Icon(
                                Icons.delete_outline_rounded,
                                color: Colors.redAccent,
                              ),
                              title: Text(
                                'Hapus obat',
                                style: GoogleFonts.inter(
                                  color: Colors.redAccent,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onTap: () {
                                Navigator.pop(context);
                                // Tampilkan dialog konfirmasi
                                showDialog(
                                  context: context,
                                  builder: (BuildContext context) {
                                    return AlertDialog(
                                      title: const Text('Hapus obat'),
                                      content: Text(
                                        'Apakah Anda yakin ingin menghapus "$name"?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context),
                                          child: const Text('Batal'),
                                        ),
                                        TextButton(
                                          onPressed: () {
                                            Navigator.pop(context);
                                            _deleteMedicine(medicineId);
                                          },
                                          child: const Text(
                                            'Hapus',
                                            style: TextStyle(
                                              color: Colors.redAccent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                );
                              },
                            ),
                            ListTile(
                              leading: const Icon(
                                Icons.edit_note_rounded,
                                color: AppColors.medicalBlue,
                              ),
                              title: Text(
                                'Ubah obat',
                                style: GoogleFonts.inter(
                                  color: AppColors.medicalBlue,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              onTap: () async {
                                // Tutup bottom sheet dulu. Ini me-`pop` route
                                // sheet sehingga `context` di sini (milik sheet)
                                // langsung unmounted. Karena itu, navigasi
                                // HARUS memakai `context` halaman (`this.context`
                                // milik State), bukan `context` sheet yang sudah
                                // mati. Memakai context sheet membuat
                                // `Navigator.push` tak pernah jalan dan form
                                // edit tak pernah terbuka.
                                Navigator.pop(context);
                                if (!mounted) return;
                                final result = await Navigator.push(
                                  this.context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        MedicineFormPage(medicine: medicine),
                                  ),
                                );
                                if (result == true) {
                                  _loadMedicines();
                                }
                              },
                            ),
                            const SizedBox(height: 8.0),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
