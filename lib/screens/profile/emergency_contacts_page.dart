import 'package:aplikasi/screens/schedule_style.dart';
import 'dart:convert';

import 'package:aplikasi/database/preference_handler.dart';
import 'package:aplikasi/utils/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class EmergencyContact {
  final String id;
  final String name;
  final String relation;
  final String phone;

  EmergencyContact({
    required this.id,
    required this.name,
    required this.relation,
    required this.phone,
  });

  Map<String, dynamic> toMap() {
    return {'id': id, 'name': name, 'relation': relation, 'phone': phone};
  }

  factory EmergencyContact.fromMap(Map<String, dynamic> map) {
    return EmergencyContact(
      id: map['id']?.toString() ?? '',
      name: map['name'] ?? '',
      relation: map['relation'] ?? '',
      phone: map['phone'] ?? '',
    );
  }
}

class EmergencyContactsPage extends StatefulWidget {
  const EmergencyContactsPage({super.key});

  @override
  State<EmergencyContactsPage> createState() => _EmergencyContactsPageState();
}

class _EmergencyContactsPageState extends State<EmergencyContactsPage> {
  List<EmergencyContact> _contacts = [];

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  void _loadContacts() {
    final jsonStr = PreferenceHandler.emergencyContacts;
    try {
      final List<dynamic> decoded = jsonDecode(jsonStr);
      setState(() {
        _contacts = decoded
            .map((item) => EmergencyContact.fromMap(item))
            .toList();
      });
    } catch (e) {
      setState(() {
        _contacts = [];
      });
    }
  }

  Future<void> _saveContacts() async {
    final List<Map<String, dynamic>> mapped = _contacts
        .map((c) => c.toMap())
        .toList();
    final jsonStr = jsonEncode(mapped);
    await PreferenceHandler.saveEmergencyContacts(jsonStr);
  }

  void _callNumber(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    try {
      if (await canLaunchUrl(launchUri)) {
        await launchUrl(launchUri);
      } else {
        throw 'Tidak dapat melakukan panggilan';
      }
    } catch (e) {
      // Cadangan: salin nomor ke papan klip dan beri tahu pengguna
      await Clipboard.setData(ClipboardData(text: phoneNumber));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Nomor $phoneNumber telah disalin ke papan klip',
              style: GoogleFonts.inter(),
            ),
            backgroundColor: AppColors.medicalBlue,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    }
  }

  void _showContactDialog({EmergencyContact? contact}) {
    final isEdit = contact != null;
    final nameController = TextEditingController(text: contact?.name ?? '');
    final relationController = TextEditingController(
      text: contact?.relation ?? '',
    );
    final phoneController = TextEditingController(text: contact?.phone ?? '');

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            isEdit ? 'Ubah kontak' : 'Tambah kontak baru',
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.bold,
              color: ink,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  style: GoogleFonts.inter(color: ink),
                  decoration: _buildInputDecoration(
                    label: 'Nama Lengkap',
                    icon: Icons.person_outline_rounded,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: relationController,
                  style: GoogleFonts.inter(color: ink),
                  decoration: _buildInputDecoration(
                    label: 'Hubungan (misal: Ibu, Dokter)',
                    icon: Icons.people_outline_rounded,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  style: GoogleFonts.inter(color: ink),
                  decoration: _buildInputDecoration(
                    label: 'Nomor Telepon',
                    icon: Icons.phone_android_rounded,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Batal',
                style: GoogleFonts.inter(
                  color: AppColors.textGrey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameController.text.trim();
                final relation = relationController.text.trim();
                final phone = phoneController.text.trim();

                if (name.isEmpty || relation.isEmpty || phone.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Semua bidang harus diisi',
                        style: GoogleFonts.inter(),
                      ),
                      backgroundColor: const Color(0xFFEB5757),
                    ),
                  );
                  return;
                }

                setState(() {
                  if (isEdit) {
                    final index = _contacts.indexWhere(
                      (c) => c.id == contact.id,
                    );
                    if (index != -1) {
                      _contacts[index] = EmergencyContact(
                        id: contact.id,
                        name: name,
                        relation: relation,
                        phone: phone,
                      );
                    }
                  } else {
                    _contacts.add(
                      EmergencyContact(
                        id: DateTime.now().millisecondsSinceEpoch.toString(),
                        name: name,
                        relation: relation,
                        phone: phone,
                      ),
                    );
                  }
                });

                await _saveContacts();
                if (context.mounted) Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.medicalBlue,
                foregroundColor: AppColors.surfaceWhite,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                isEdit ? 'Simpan' : 'Tambah',
                style: GoogleFonts.inter(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  void _deleteContact(String id) async {
    setState(() {
      _contacts.removeWhere((c) => c.id == id);
    });
    await _saveContacts();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: sheet,
      appBar: AppBar(
        title: Text(
          'Kontak darurat',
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
      body: _contacts.isEmpty
          ? SingleChildScrollView(child: _buildEmptyState())
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: _contacts.length,
              itemBuilder: (context, index) {
                final contact = _contacts[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: _buildContactCard(contact),
                );
              },
            ),
      floatingActionButton: _contacts.isEmpty ? null : _addContact(),
    );
  }

  Widget _addContact() => FloatingActionButton.extended(
    shape: actionShape,
    elevation: 0,
    onPressed: () => _showContactDialog(),
    backgroundColor: AppColors.medicalBlue,
    foregroundColor: AppColors.surfaceWhite,
    icon: const Icon(Icons.add_rounded),
    label: Text(
      'Tambah kontak',
      style: GoogleFonts.inter(fontWeight: FontWeight.bold),
    ),
  );

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 24,
          vertical: (MediaQuery.sizeOf(context).height * .2).clamp(48, 180),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.medicalBlue.withAlpha(20),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.contact_phone_outlined,
                color: AppColors.medicalBlue,
                size: 44,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Belum ada kontak darurat',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Simpan nomor keluarga atau dokter agar mudah dihubungi saat darurat.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textGrey,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            _addContact(),
          ],
        ),
      ),
    );
  }

  Widget _buildContactCard(EmergencyContact contact) {
    // Tentukan warna berdasarkan jenis hubungan kontak
    final isMedical =
        contact.relation.toLowerCase().contains('dok') ||
        contact.relation.toLowerCase().contains('rs') ||
        contact.relation.toLowerCase().contains('sakit');
    final badgeColor = isMedical ? positive : AppColors.medicalBlue;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: AppColors.outlineVariant.withAlpha(50)),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: badgeColor.withAlpha(20),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      contact.name.isNotEmpty
                          ? contact.name[0].toUpperCase()
                          : '?',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: badgeColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                // Detail kontak
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        contact.name,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Label/badge hubungan
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withAlpha(25),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          contact.relation,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: badgeColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(contact.phone, style: clockStyle(17, color: ink)),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Hubungi',
                  onPressed: () => _callNumber(contact.phone),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.medicalBlue,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.square(48),
                  ),
                  icon: const Icon(Icons.phone_in_talk_rounded),
                ),

                // Menu (Ubah/Hapus)
                PopupMenuButton<String>(
                  color: AppColors.surfaceWhite,
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: AppColors.textGrey,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onSelected: (value) {
                    if (value == 'edit') {
                      _showContactDialog(contact: contact);
                    } else if (value == 'delete') {
                      _showDeleteConfirm(contact);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          const Icon(
                            Icons.edit_rounded,
                            size: 18,
                            color: AppColors.textGrey,
                          ),
                          const SizedBox(width: 8),
                          Text('Ubah', style: GoogleFonts.inter(fontSize: 13)),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: Color(0xFFEB5757),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Hapus',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: const Color(0xFFEB5757),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirm(EmergencyContact contact) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Hapus Kontak?',
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.bold,
              color: ink,
            ),
          ),
          content: Text(
            'Apakah Anda yakin ingin menghapus ${contact.name} dari daftar kontak darurat?',
            style: GoogleFonts.inter(color: AppColors.textGrey, fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Batal',
                style: GoogleFonts.inter(
                  color: AppColors.textGrey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                _deleteContact(contact.id);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEB5757),
                foregroundColor: AppColors.surfaceWhite,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                'Hapus',
                style: GoogleFonts.inter(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  InputDecoration _buildInputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: GoogleFonts.inter(color: AppColors.textGrey, fontSize: 13),
      prefixIcon: Icon(icon, color: AppColors.medicalBlue, size: 20),
      filled: true,
      fillColor: sheet.withAlpha(100),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.outlineVariant.withAlpha(100)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.outlineVariant.withAlpha(100)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.medicalBlue, width: 1.5),
      ),
    );
  }
}
