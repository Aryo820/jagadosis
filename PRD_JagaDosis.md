# Product Requirements Document (PRD)

# JagaDosis — Pendamping Pintar Jadwal Obat Anda

| Informasi Dokumen       | Detail                                |
| ----------------------- | ------------------------------------- |
| **Nama Produk**         | JagaDosis                             |
| **Versi Dokumen**       | 1.0                                   |
| **Tanggal Pembuatan**   | 25 Juli 2026                          |
| **Terakhir Diperbarui** | 25 Juli 2026                          |
| **Versi Aplikasi**      | 1.0.0 (Build 6)                       |
| **Platform**            | Android, iOS (Flutter Cross-Platform) |

---

## Daftar Isi

1. [Ringkasan Eksekutif](#1-ringkasan-eksekutif)
2. [Tujuan Bisnis](#2-tujuan-bisnis)
3. [Persyaratan Fungsional](#3-persyaratan-fungsional)
4. [Persyaratan Non-Fungsional](#4-persyaratan-non-fungsional)
5. [Garis Waktu Pengembangan](#5-garis-waktu-pengembangan)
6. [Kriteria Penerimaan](#6-kriteria-penerimaan)
7. [Rencana Pengujian](#7-rencana-pengujian)
8. [Analisis Pemangku Kepentingan](#8-analisis-pemangku-kepentingan)
9. [Analisis Risiko Potensial](#9-analisis-risiko-potensial)
10. [Rencana Mitigasi Risiko](#10-rencana-mitigasi-risiko)
11. [Lampiran](#11-lampiran)

---

## 1. Ringkasan Eksekutif

### 1.1 Gambaran Umum Produk

**JagaDosis** adalah aplikasi mobile berbasis Flutter yang dirancang sebagai pendamping pintar jadwal konsumsi obat bagi pengguna. Aplikasi ini membantu pengguna mengelola jadwal minum obat harian melalui sistem pengingat otomatis berbasis alarm, pelacakan kepatuhan konsumsi obat (medication adherence), serta pencatatan riwayat konsumsi yang komprehensif.

Tagline produk: **"Pendamping Pintar Jadwal Obat Anda"**

### 1.2 Masalah yang Diselesaikan

| Masalah                                              | Dampak                                                                                                                    | Solusi JagaDosis                                                                                            |
| ---------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------- |
| Ketidakpatuhan minum obat (medication non-adherence) | WHO melaporkan 50% pasien penyakit kronis tidak minum obat sesuai resep, menyebabkan komplikasi dan biaya pengobatan naik | Alarm otomatis dengan layar penuh yang tidak bisa ditutup tanpa konfirmasi, memastikan dosis tidak terlewat |
| Tidak ada catatan riwayat konsumsi obat              | Pasien dan dokter kesulitan mengevaluasi kepatuhan terapi                                                                 | Pencatatan otomatis setiap dosis (diminum/terlewat) dengan tampilan kalender mingguan, bulanan, dan tahunan |
| Pengelolaan jadwal obat yang rumit                   | Pasien dengan beberapa obat sekaligus (polifarmasi) sering bingung jadwal dan dosis                                       | Manajemen obat terpusat: nama, dosis, bentuk sediaan, relasi makan, dan multi-jadwal per obat               |
| Kekhawatiran keluarga terhadap kepatuhan pasien      | Keluarga tidak bisa memantau apakah anggota keluarga telah minum obat                                                     | Fitur kontak darurat dengan akses cepat panggilan dan SMS                                                   |

### 1.3 Target Pasar Utama

| Segmen       | Deskripsi                                                                                                           | Estimasi Ukuran                                             |
| ------------ | ------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------- |
| **Primer**   | Pasien penyakit kronis (diabetes, hipertensi, jantung, TBC) usia 25–65 tahun yang harus minum obat rutin            | ~20 juta penderita penyakit kronis di Indonesia (Riskesdas) |
| **Sekunder** | Lansia (>65 tahun) yang dibantu keluarga/pengasuh dalam mengelola obat                                              | ~30 juta populasi lansia Indonesia                          |
| **Tersier**  | Siapa saja yang sedang dalam masa pengobatan sementara (antibiotik, pasca operasi) dan membutuhkan pengingat jadwal | Target oportunistik                                         |

### 1.4 Nilai Unik (Unique Value Proposition)

1. **Alarm Layar Penuh Paksa** — Alarm obat tampil sebagai layar penuh yang _tidak bisa ditutup_ kecuali pengguna menekan "Sudah Minum" atau "Tunda", menghilangkan kemungkinan mengabaikan notifikasi biasa
2. **Pelacakan Kepatuhan Real-Time** — Persentase kepatuhan harian dihitung otomatis dan ditampilkan di beranda dengan progress circle
3. **Deteksi Otomatis Dosis Terlewat** — Sistem otomatis menandai dosis yang jadwalnya sudah lewat sebagai "missed" dan mencatatnya ke riwayat
4. **Sinkronisasi Cloud (Firestore)** — Data obat dan riwayat tersimpan di cloud, aman dari kehilangan data dan bisa diakses lintas perangkat
5. **Keamanan Berlapis** — Verifikasi email wajib untuk operasi penulisan data, ditegakkan di sisi server (Firestore Security Rules)
6. **Antarmuka Berbahasa Indonesia** — Seluruh UI dan pesan error diterjemahkan ke Bahasa Indonesia untuk aksesibilitas maksimal

---

## 2. Tujuan Bisnis

### 2.1 Tujuan Strategis

| ID    | Tujuan                                         | Metrik Kunci                                                 | Target              | Batas Waktu                |
| ----- | ---------------------------------------------- | ------------------------------------------------------------ | ------------------- | -------------------------- |
| BS-01 | Meningkatkan kepatuhan minum obat pengguna     | Rata-rata persentase kepatuhan harian seluruh pengguna aktif | ≥ 80%               | 6 bulan setelah peluncuran |
| BS-02 | Memperoleh basis pengguna awal yang signifikan | Jumlah unduhan di Google Play Store dan Apple App Store      | 10.000 unduhan      | 3 bulan setelah peluncuran |
| BS-03 | Mempertahankan pengguna aktif                  | Monthly Active Users (MAU) / Total Registrasi                | Retensi ≥ 40% (MAU) | 6 bulan setelah peluncuran |
| BS-04 | Mencapai kepuasan pengguna tinggi              | Rating rata-rata di app store                                | ≥ 4.2 bintang       | Berkelanjutan              |

### 2.2 Tujuan Keuangan

| ID    | Tujuan                                                     | Metrik                                                                              | Target                                                       | Batas Waktu                |
| ----- | ---------------------------------------------------------- | ----------------------------------------------------------------------------------- | ------------------------------------------------------------ | -------------------------- |
| BF-01 | Meminimalkan biaya infrastruktur awal                      | Biaya Firebase (Spark/Blaze plan) per bulan                                         | ≤ Rp 500.000/bulan (Spark plan gratis selama pengguna < 50K) | 6 bulan pertama            |
| BF-02 | Mempersiapkan jalur monetisasi                             | Fitur premium tervalidasi (mis. laporan PDF, reminder keluarga, integrasi wearable) | 3 fitur premium teridentifikasi & tervalidasi                | 6 bulan setelah peluncuran |
| BF-03 | Menarik kerjasama B2B (apotek, klinik, asuransi kesehatan) | Jumlah Letter of Intent (LOI) dari mitra potensial                                  | ≥ 2 LOI                                                      | 9 bulan setelah peluncuran |

### 2.3 Tujuan Operasional

| ID    | Tujuan                              | Metrik                                               | Target          | Batas Waktu                |
| ----- | ----------------------------------- | ---------------------------------------------------- | --------------- | -------------------------- |
| BO-01 | Menjaga stabilitas aplikasi         | Crash-free rate (Firebase Crashlytics)               | ≥ 99.5%         | Berkelanjutan              |
| BO-02 | Merespons laporan bug kritis        | Waktu rata-rata resolusi bug P0                      | ≤ 48 jam        | Berkelanjutan              |
| BO-03 | Merilis update berkala              | Frekuensi rilis minor (bug fix + fitur kecil)        | 1× per 2 minggu | Berkelanjutan              |
| BO-04 | Meningkatkan efisiensi pengembangan | Waktu dari kode selesai sampai tersedia di app store | ≤ 3 hari kerja  | 3 bulan setelah peluncuran |

---

## 3. Persyaratan Fungsional

### 3.1 Modul Autentikasi (AUTH)

#### FR-AUTH-01: Registrasi Akun Baru

| Aspek           | Detail                                                                                                                                                                                                                                           |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Deskripsi**   | Pengguna baru dapat mendaftarkan akun menggunakan email dan kata sandi                                                                                                                                                                           |
| **Prioritas**   | P0 — Wajib                                                                                                                                                                                                                                       |
| **Input**       | Nama lengkap, email, kata sandi, konfirmasi kata sandi, persetujuan Kebijakan Privasi & Syarat Ketentuan                                                                                                                                         |
| **Validasi**    | Email valid, kata sandi minimal 6 karakter, kata sandi & konfirmasi cocok, checkbox persetujuan harus dicentang                                                                                                                                  |
| **Proses**      | 1. Validasi input di sisi klien → 2. Buat akun Firebase Auth → 3. Simpan displayName → 4. Kirim email verifikasi otomatis → 5. Buat dokumen profil `users/{uid}` di Firestore (nama, email, versi consent, timestamp) → 6. Navigasi ke Dashboard |
| **Output**      | Akun terdaftar, email verifikasi terkirim, profil dasar tersimpan di Firestore                                                                                                                                                                   |
| **Pesan Error** | Bahasa Indonesia: "Email ini sudah terdaftar. Silakan masuk.", "Kata sandi terlalu lemah (minimal 6 karakter).", "Format email tidak valid.", dll.                                                                                               |

#### FR-AUTH-02: Login

| Aspek         | Detail                                                                                                                                                     |
| ------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Deskripsi** | Pengguna yang sudah memiliki akun dapat masuk dengan email dan kata sandi                                                                                  |
| **Prioritas** | P0 — Wajib                                                                                                                                                 |
| **Input**     | Email, kata sandi                                                                                                                                          |
| **Proses**    | 1. Validasi input → 2. Login via Firebase Auth → 3. Simpan data user ke SharedPreferences → 4. Jadwalkan ulang semua alarm obat → 5. Navigasi ke Dashboard |
| **Output**    | Sesi aktif, alarm terjadwal, navigasi berhasil                                                                                                             |

#### FR-AUTH-03: Lupa Kata Sandi

| Aspek         | Detail                                                                                      |
| ------------- | ------------------------------------------------------------------------------------------- |
| **Deskripsi** | Pengguna dapat mereset kata sandi melalui email                                             |
| **Prioritas** | P0 — Wajib                                                                                  |
| **Input**     | Email terdaftar                                                                             |
| **Proses**    | 1. Validasi format email → 2. Kirim email reset via Firebase Auth → 3. Tampilkan konfirmasi |
| **Output**    | Email reset kata sandi terkirim                                                             |

#### FR-AUTH-04: Logout

| Aspek                | Detail                                                                                                                                                                                                 |
| -------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Deskripsi**        | Pengguna dapat keluar dari sesi aktif dengan aman                                                                                                                                                      |
| **Prioritas**        | P0 — Wajib                                                                                                                                                                                             |
| **Proses**           | 1. Batalkan semua alarm/notifikasi aktif → 2. Hapus semua data PII lokal (nama, email, foto profil, data medis) dari SharedPreferences → 3. Sign out dari Firebase Auth → 4. Navigasi ke halaman Login |
| **Catatan Keamanan** | Pengaturan notifikasi (suara, getar, snooze) sebagai preferensi perangkat tetap disimpan                                                                                                               |

#### FR-AUTH-05: Auth Gate (Persistensi Sesi)

| Aspek         | Detail                                                                                                   |
| ------------- | -------------------------------------------------------------------------------------------------------- |
| **Deskripsi** | Sistem otomatis mengarahkan pengguna ke Dashboard jika sesi masih aktif, atau ke Login jika tidak        |
| **Prioritas** | P0 — Wajib                                                                                               |
| **Proses**    | 1. Periksa `FirebaseAuth.authStateChanges()` → 2. Jika ada user aktif → Dashboard → 3. Jika null → Login |

#### FR-AUTH-06: Verifikasi Email

| Aspek         | Detail                                                                                                                                                          |
| ------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Deskripsi** | Pengguna harus memverifikasi email untuk mengakses fitur penulisan data (tambah obat, edit profil medis)                                                        |
| **Prioritas** | P0 — Wajib                                                                                                                                                      |
| **Penegakan** | Dua lapis: (1) klien menampilkan banner peringatan & memblokir akses fitur, (2) Firestore Security Rules menolak operasi `write` tanpa `email_verified == true` |
| **UI**        | Banner kuning di beranda dengan tombol "Kirim Ulang" dan "Saya Sudah Verifikasi"                                                                                |

---

### 3.2 Modul Beranda (HOME)

#### FR-HOME-01: Tampilan Sapaan & Tanggal

| Aspek            | Detail                                                                                                                                    |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------- |
| **Deskripsi**    | Menampilkan sapaan personal berdasarkan waktu (Pagi/Siang/Malam) beserta nama pengguna dan tanggal hari ini dalam format Bahasa Indonesia |
| **Prioritas**    | P1 — Penting                                                                                                                              |
| **Format**       | "Selamat [Pagi/Siang/Malam], [Nama]" + "[Hari], [Tanggal] [Bulan] [Tahun]"                                                                |
| **Logika Waktu** | 00:00–11:59 = Pagi, 12:00–17:59 = Siang, 18:00–23:59 = Malam                                                                              |

#### FR-HOME-02: Kartu Kepatuhan Hari Ini

| Aspek             | Detail                                                                                    |
| ----------------- | ----------------------------------------------------------------------------------------- |
| **Deskripsi**     | Menampilkan persentase kepatuhan harian dalam bentuk circular progress indicator          |
| **Prioritas**     | P0 — Wajib                                                                                |
| **Kalkulasi**     | `(jumlah slot dosis berstatus 'taken' / total slot dosis terjadwal hari ini) × 100%`      |
| **Visual**        | Lingkaran progres hijau (AppColors.wellnessGreen) dengan teks persentase di tengah        |
| **Pesan Dinamis** | 100% → "Kepatuhan Anda sempurna hari ini!", <100% → "Bagus, mari minum obat tepat waktu!" |

#### FR-HOME-03: Kartu Jadwal Terdekat

| Aspek            | Detail                                                                                                                      |
| ---------------- | --------------------------------------------------------------------------------------------------------------------------- |
| **Deskripsi**    | Menampilkan slot dosis berikutnya yang masih berstatus 'pending' (belum diminum)                                            |
| **Prioritas**    | P0 — Wajib                                                                                                                  |
| **Informasi**    | Nama obat, waktu jadwal, dosis, bentuk sediaan, relasi makan, ikon sesuai bentuk sediaan                                    |
| **Aksi**         | Tombol "Sudah Minum" untuk menandai dosis sebagai taken langsung dari beranda                                               |
| **State kosong** | Tidak ada obat → Kartu "Belum Ada Jadwal Obat" + tombol "Tambah Obat"; Semua diminum → Kartu "Semua Obat Hari Ini Selesai!" |

#### FR-HOME-04: Deteksi Otomatis Dosis Terlewat

| Aspek          | Detail                                                                                                                                                                                    |
| -------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Deskripsi**  | Sistem otomatis menandai dosis 'pending' menjadi 'missed' jika jam jadwalnya sudah lewat                                                                                                  |
| **Prioritas**  | P0 — Wajib                                                                                                                                                                                |
| **Logika**     | Slot dihitung terlewat jika: (1) jam jadwal < waktu sekarang, DAN (2) jam jadwal ≥ waktu obat dibuat (createdAt). Obat yang ditambahkan setelah jam slot tidak langsung dianggap terlewat |
| **Pencatatan** | Setiap dosis terlewat otomatis dicatat ke riwayat (HistoryModel) dengan status 'missed' dan timestamp jadwal (bukan DateTime.now())                                                       |

#### FR-HOME-05: Rollover Status Harian

| Aspek         | Detail                                                                                                                                                                                              |
| ------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Deskripsi** | Reset status semua slot dosis ke 'pending' saat hari berganti                                                                                                                                       |
| **Prioritas** | P0 — Wajib                                                                                                                                                                                          |
| **Logika**    | Jika `statusDate` obat bukan hari ini → (1) Catat slot pending kemarin yang jadwalnya sudah lewat sebagai missed ke riwayat → (2) Reset semua slot ke 'pending' → (3) Update statusDate ke hari ini |

#### FR-HOME-06: Pull-to-Refresh

| Aspek         | Detail                                                            |
| ------------- | ----------------------------------------------------------------- |
| **Deskripsi** | Pengguna dapat menarik layar ke bawah untuk memuat ulang data     |
| **Prioritas** | P1 — Penting                                                      |
| **Proses**    | Muat ulang: (1) daftar obat & status, (2) status verifikasi email |

---

### 3.3 Modul Manajemen Obat (MEDS)

#### FR-MEDS-01: Daftar Obat Aktif

| Aspek                  | Detail                                                                              |
| ---------------------- | ----------------------------------------------------------------------------------- |
| **Deskripsi**          | Menampilkan seluruh obat yang sedang dikelola oleh pengguna                         |
| **Prioritas**          | P0 — Wajib                                                                          |
| **Informasi per Obat** | Nama obat, dosis, jadwal waktu, status notifikasi (on/off), badge jumlah total obat |
| **Aksi**               | Tap → Detail/Edit obat, Swipe/tombol → Hapus obat                                   |

#### FR-MEDS-02: Tambah Obat Baru

| Aspek         | Detail                                                                                                                                                                                     |
| ------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Deskripsi** | Pengguna dapat menambahkan obat baru beserta jadwalnya                                                                                                                                     |
| **Prioritas** | P0 — Wajib                                                                                                                                                                                 |
| **Prasyarat** | Email terverifikasi (dijaga oleh EmailVerificationGuard di klien & Firestore Rules di server)                                                                                              |
| **Input**     | Nama obat (wajib), dosis (jumlah + satuan), bentuk sediaan (tablet/kapsul/sirup/dll.), relasi makan (sebelum/sesudah/bersama makan), jadwal waktu (satu atau lebih jam dalam format HH:mm) |
| **Proses**    | 1. Validasi input → 2. Simpan ke Firestore `users/{uid}/medicines/{medicineId}` → 3. Jadwalkan alarm sesuai setiap jam dalam jadwal → 4. Catat createdAt untuk logika deteksi missed       |
| **Output**    | Obat tersimpan, alarm terjadwal, daftar obat diperbarui                                                                                                                                    |

#### FR-MEDS-03: Edit Obat

| Aspek                      | Detail                                                                          |
| -------------------------- | ------------------------------------------------------------------------------- |
| **Deskripsi**              | Pengguna dapat mengubah detail obat yang sudah ada                              |
| **Prioritas**              | P0 — Wajib                                                                      |
| **Prasyarat**              | Email terverifikasi                                                             |
| **Field yang bisa diedit** | Nama obat, dosis, bentuk sediaan, relasi makan, jadwal waktu, status notifikasi |
| **Efek Samping**           | Alarm lama dibatalkan, alarm baru dijadwalkan sesuai jadwal yang diperbarui     |

#### FR-MEDS-04: Hapus Obat

| Aspek          | Detail                                                                                                     |
| -------------- | ---------------------------------------------------------------------------------------------------------- |
| **Deskripsi**  | Pengguna dapat menghapus obat dari daftar aktif                                                            |
| **Prioritas**  | P0 — Wajib                                                                                                 |
| **Konfirmasi** | Dialog konfirmasi sebelum menghapus                                                                        |
| **Proses**     | 1. Batalkan semua notifikasi/alarm untuk obat ini → 2. Hapus dokumen dari Firestore → 3. Muat ulang daftar |

#### FR-MEDS-05: Toggle Notifikasi per Obat

| Aspek         | Detail                                                                                          |
| ------------- | ----------------------------------------------------------------------------------------------- |
| **Deskripsi** | Pengguna dapat mengaktifkan atau menonaktifkan pengingat untuk obat tertentu tanpa menghapusnya |
| **Prioritas** | P1 — Penting                                                                                    |
| **Field**     | `enableNotification` (boolean) pada MedicineModel                                               |

---

### 3.4 Modul Alarm & Notifikasi (ALARM)

#### FR-ALARM-01: Alarm Layar Penuh

| Aspek         | Detail                                                                                                            |
| ------------- | ----------------------------------------------------------------------------------------------------------------- |
| **Deskripsi** | Saat waktu jadwal obat tiba, alarm berbunyi dan menampilkan layar penuh dengan informasi obat                     |
| **Prioritas** | P0 — Wajib                                                                                                        |
| **Visual**    | Kartu terang dengan nama obat, dosis, waktu jadwal, ikon lonceng berdenyut (pulsing animation)                    |
| **Perilaku**  | Layar penuh tidak bisa ditutup (PopScope memblokir gesture back/swipe), hanya bisa diselesaikan lewat tombol aksi |
| **Aksi**      | "Sudah Minum" → Tandai taken + catat riwayat + overlay sukses, "Tunda" → Snooze sesuai durasi yang diatur         |
| **Auto-Stop** | Alarm berhenti otomatis setelah 1 menit tanpa respons → dosis ditandai 'missed'                                   |

#### FR-ALARM-02: Sistem Tunda (Snooze)

| Aspek           | Detail                                                                        |
| --------------- | ----------------------------------------------------------------------------- |
| **Deskripsi**   | Pengguna dapat menunda alarm dan akan diingatkan kembali setelah durasi tunda |
| **Prioritas**   | P1 — Penting                                                                  |
| **Opsi Durasi** | 5, 10, 15, 30, atau 60 menit (dapat diatur di Pengaturan Notifikasi)          |
| **Default**     | 10 menit                                                                      |

#### FR-ALARM-03: Pengaturan Notifikasi Global

| Aspek          | Detail                                                                                         |
| -------------- | ---------------------------------------------------------------------------------------------- |
| **Deskripsi**  | Pengguna dapat mengonfigurasi perilaku alarm dan notifikasi                                    |
| **Prioritas**  | P1 — Penting                                                                                   |
| **Pengaturan** | Notifikasi global (on/off), Suara (on/off), Getaran (on/off), Durasi snooze, Nada dering alarm |

#### FR-ALARM-04: Kustomisasi Nada Dering

| Aspek           | Detail                                                                                         |
| --------------- | ---------------------------------------------------------------------------------------------- |
| **Deskripsi**   | Pengguna dapat memilih nada dering dari preset bawaan atau mengimpor file audio dari perangkat |
| **Prioritas**   | P2 — Diinginkan                                                                                |
| **Fitur**       | Pratinjau putar/hentikan untuk setiap opsi suara, impor dari file picker                       |
| **Penyimpanan** | Path dan nama nada dering disimpan di SharedPreferences                                        |

#### FR-ALARM-05: Penjadwalan Ulang Otomatis

| Aspek            | Detail                                                                                                                                |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| **Deskripsi**    | Alarm dijadwalkan ulang secara otomatis saat: (1) aplikasi dibuka, (2) aplikasi kembali ke foreground, (3) setelah dosis dikonfirmasi |
| **Prioritas**    | P0 — Wajib                                                                                                                            |
| **Pengecualian** | Penjadwalan ulang dilewati jika ada alarm yang sedang berbunyi, untuk mencegah `Alarm.stopAll()` mematikan alarm aktif                |

---

### 3.5 Modul Riwayat (HISTORY)

#### FR-HIST-01: Tampilan Riwayat Konsumsi

| Aspek                   | Detail                                                                                       |
| ----------------------- | -------------------------------------------------------------------------------------------- |
| **Deskripsi**           | Menampilkan catatan semua dosis yang diminum (taken) dan terlewat (missed)                   |
| **Prioritas**           | P0 — Wajib                                                                                   |
| **Mode Tampilan**       | Mingguan, Bulanan, Tahunan — dapat diubah pengguna                                           |
| **Filter**              | Berdasarkan tanggal yang dipilih (mode mingguan), bulan (mode bulanan), tahun (mode tahunan) |
| **Informasi per Entri** | Nama obat, waktu pencatatan, status (taken/missed)                                           |

#### FR-HIST-02: Statistik Kepatuhan Mingguan

| Aspek         | Detail                                                           |
| ------------- | ---------------------------------------------------------------- |
| **Deskripsi** | Menampilkan persentase kepatuhan selama satu minggu yang dipilih |
| **Prioritas** | P1 — Penting                                                     |
| **Kalkulasi** | `(jumlah entri 'taken' / total entri minggu itu) × 100%`         |

#### FR-HIST-03: Navigasi Kalender

| Aspek         | Detail                                                                                |
| ------------- | ------------------------------------------------------------------------------------- |
| **Deskripsi** | Pengguna dapat menavigasi kalender untuk melihat riwayat tanggal/bulan/tahun tertentu |
| **Prioritas** | P1 — Penting                                                                          |
| **Interaksi** | Tap tanggal (mode mingguan), swipe/tombol panah kiri-kanan (mode bulanan & tahunan)   |

---

### 3.6 Modul Profil (PROFILE)

#### FR-PROF-01: Halaman Profil Utama

| Aspek         | Detail                                                                                                                     |
| ------------- | -------------------------------------------------------------------------------------------------------------------------- |
| **Deskripsi** | Menampilkan informasi akun pengguna dan menyediakan akses ke pengaturan                                                    |
| **Prioritas** | P0 — Wajib                                                                                                                 |
| **Informasi** | Foto profil, nama, email                                                                                                   |
| **Menu**      | Data Diri, Kontak Darurat, Pengaturan Notifikasi, Nada Alarm, Pusat Bantuan, Kebijakan Privasi, Syarat & Ketentuan, Logout |

#### FR-PROF-02: Foto Profil

| Aspek         | Detail                                                                                                                                    |
| ------------- | ----------------------------------------------------------------------------------------------------------------------------------------- |
| **Deskripsi** | Pengguna dapat mengunggah foto profil dari galeri atau kamera                                                                             |
| **Prioritas** | P2 — Diinginkan                                                                                                                           |
| **Proses**    | Pilih sumber (galeri/kamera) → Kompres (max 800×800px, kualitas 85%) → Simpan ke penyimpanan permanen aplikasi → Update SharedPreferences |
| **Manajemen** | File foto lama dihapus saat diganti dengan yang baru                                                                                      |

#### FR-PROF-03: Data Diri (Informasi Medis)

| Aspek           | Detail                                                      |
| --------------- | ----------------------------------------------------------- |
| **Deskripsi**   | Pengguna dapat mengisi dan mengedit data medis pribadi      |
| **Prioritas**   | P1 — Penting                                                |
| **Prasyarat**   | Email terverifikasi                                         |
| **Field**       | Tanggal lahir, Jenis kelamin, Golongan darah, Alergi        |
| **Penyimpanan** | Firestore (`users/{uid}`) + cache lokal (SharedPreferences) |

#### FR-PROF-04: Kontak Darurat

| Aspek           | Detail                                                                      |
| --------------- | --------------------------------------------------------------------------- |
| **Deskripsi**   | Pengguna dapat menyimpan daftar kontak darurat (keluarga, pengasuh, dokter) |
| **Prioritas**   | P1 — Penting                                                                |
| **Input**       | Nama, hubungan, nomor telepon                                               |
| **Aksi Cepat**  | Panggilan telepon langsung, SMS langsung via url_launcher                   |
| **Penyimpanan** | JSON string di SharedPreferences                                            |

#### FR-PROF-05: Pusat Bantuan

| Aspek         | Detail                                      |
| ------------- | ------------------------------------------- |
| **Deskripsi** | Halaman FAQ dan panduan penggunaan aplikasi |
| **Prioritas** | P2 — Diinginkan                             |

#### FR-PROF-06: Dokumen Legal

| Aspek          | Detail                                                                                          |
| -------------- | ----------------------------------------------------------------------------------------------- |
| **Deskripsi**  | Menampilkan Kebijakan Privasi dan Syarat & Ketentuan                                            |
| **Prioritas**  | P0 — Wajib (kepatuhan regulasi)                                                                 |
| **Pencatatan** | Versi consent dan versi terms yang disetujui pengguna dicatat saat registrasi beserta timestamp |

---

### 3.7 Modul Splash Screen (SPLASH)

#### FR-SPLASH-01: Layar Pembuka Animasi

| Aspek                 | Detail                                                                                                                                                    |
| --------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Deskripsi**         | Layar pembuka saat aplikasi diluncurkan dengan animasi logo dan tagline                                                                                   |
| **Prioritas**         | P1 — Penting                                                                                                                                              |
| **Durasi**            | 4 detik sebelum navigasi otomatis                                                                                                                         |
| **Animasi**           | Logo: scale (elastic out) + fade in selama 0–60% durasi; Tagline: fade in selama 60–100% durasi                                                           |
| **Navigasi**          | Setelah 4 detik → AuthGate (menentukan Dashboard atau Login)                                                                                              |
| **Penanganan Khusus** | Jika AlarmRingPage sudah ditampilkan di atas splash (aplikasi dibuka dari notifikasi alarm), navigasi ditunda sampai splash kembali menjadi route teratas |

---

## 4. Persyaratan Non-Fungsional

### 4.1 Performa

| ID      | Persyaratan                                      | Metrik                                          | Target                                      | Metode Pengukuran                      |
| ------- | ------------------------------------------------ | ----------------------------------------------- | ------------------------------------------- | -------------------------------------- |
| NFR-P01 | Waktu cold start aplikasi (splash → beranda)     | Waktu dari tap ikon hingga konten beranda siap  | ≤ 5 detik (termasuk 4 detik animasi splash) | Profiling Flutter DevTools             |
| NFR-P02 | Waktu respons UI untuk setiap interaksi pengguna | Waktu dari tap hingga umpan balik visual muncul | ≤ 300ms                                     | Flutter Performance Overlay            |
| NFR-P03 | Waktu muat daftar obat dari Firestore            | Waktu dari permintaan hingga data ditampilkan   | ≤ 2 detik pada koneksi 4G                   | Logging timestamp                      |
| NFR-P04 | Frame rate animasi                               | Frames per second selama animasi                | ≥ 55 FPS (target 60 FPS)                    | Flutter DevTools                       |
| NFR-P05 | Ukuran APK/IPA terinstal                         | Ukuran setelah instalasi                        | ≤ 50 MB (Android APK), ≤ 80 MB (iOS IPA)    | Build output                           |
| NFR-P06 | Penggunaan memori (RAM)                          | Peak memory usage selama penggunaan normal      | ≤ 150 MB                                    | Android Profiler / Xcode Instruments   |
| NFR-P07 | Ketepatan waktu alarm                            | Deviasi alarm dari waktu terjadwal              | ≤ ± 60 detik                                | Pengujian manual di berbagai perangkat |

### 4.2 Keamanan

| ID      | Persyaratan                       | Detail                                                                                                                                               | Standar/Referensi                      |
| ------- | --------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------- |
| NFR-S01 | Autentikasi                       | Email/password via Firebase Auth dengan hash bcrypt sisi server                                                                                      | Firebase Authentication Best Practices |
| NFR-S02 | Transmisi data                    | Semua komunikasi klien–server melalui HTTPS/TLS 1.2+                                                                                                 | OWASP Mobile Top 10                    |
| NFR-S03 | Otorisasi data                    | Firestore Security Rules: (1) hanya pemilik yang bisa mengakses datanya (`isOwner`), (2) operasi tulis memerlukan email terverifikasi (`isVerified`) | Firestore Security Best Practices      |
| NFR-S04 | Penyimpanan lokal                 | Data sensitif (PII) dihapus dari SharedPreferences saat logout; pengaturan perangkat yang tidak mengandung PII dipertahankan                         | Minimal Data Exposure                  |
| NFR-S05 | Kebijakan privasi                 | Versi kebijakan privasi dan syarat ketentuan yang disetujui dicatat per pengguna (consentVersion, termsVersion, consentAcceptedAt)                   | GDPR/UU PDP Indonesia                  |
| NFR-S06 | Kepatuhan regulasi data Indonesia | Kepatuhan terhadap UU Perlindungan Data Pribadi (UU PDP) No. 27 Tahun 2022                                                                           | UU PDP                                 |

### 4.3 Keandalan (Reliability)

| ID      | Persyaratan                                  | Target                                                                                    |
| ------- | -------------------------------------------- | ----------------------------------------------------------------------------------------- |
| NFR-R01 | Uptime layanan backend (Firebase)            | ≥ 99.95% (Firebase SLA)                                                                   |
| NFR-R02 | Crash-free rate                              | ≥ 99.5% sesi bebas crash                                                                  |
| NFR-R03 | Konsistensi data offline                     | Alarm lokal tetap berfungsi tanpa koneksi internet; data disinkronkan saat kembali online |
| NFR-R04 | Recovery setelah force-close                 | Alarm dijadwalkan ulang secara otomatis saat aplikasi dibuka kembali                      |
| NFR-R05 | Ketahanan data lama (backward compatibility) | Model data mendukung format status lama (satu token) dan baru (multi-token) tanpa error   |

### 4.4 Skalabilitas

| ID       | Persyaratan              | Target                                                                            |
| -------- | ------------------------ | --------------------------------------------------------------------------------- |
| NFR-SC01 | Jumlah obat per pengguna | Mendukung hingga 50 obat aktif per pengguna tanpa penurunan performa              |
| NFR-SC02 | Volume riwayat           | Mendukung hingga 10.000 entri riwayat per pengguna tanpa penurunan performa query |
| NFR-SC03 | Jumlah pengguna konkuren | Mendukung hingga 50.000 pengguna terdaftar pada Firebase Spark/Blaze plan         |
| NFR-SC04 | Jumlah alarm bersamaan   | Mendukung hingga 20 alarm aktif per perangkat                                     |

### 4.5 Kegunaan (Usability)

| ID      | Persyaratan                 | Target                                                                                                              |
| ------- | --------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| NFR-U01 | Bahasa antarmuka            | Seluruh UI dan pesan dalam Bahasa Indonesia                                                                         |
| NFR-U02 | Tipografi                   | Konsisten menggunakan Google Fonts: Plus Jakarta Sans (heading), Inter (body)                                       |
| NFR-U03 | Desain responsif            | Mendukung layar 4"–7" (phone) dan 7"–12" (tablet)                                                                   |
| NFR-U04 | Aksesibilitas               | Kontras warna memenuhi WCAG 2.1 Level AA (rasio ≥ 4.5:1 untuk teks normal)                                          |
| NFR-U05 | Waktu belajar pengguna baru | Pengguna baru dapat menambah obat pertama dan mengonfirmasi dosis dalam ≤ 3 menit tanpa panduan                     |
| NFR-U06 | Desain sistem               | Palet warna konsisten: Medical Blue (#0F6BD7), Background Blue, Surface White, Wellness Green, Text Dark, Text Grey |

### 4.6 Kompatibilitas

| ID      | Persyaratan           | Target                                                  |
| ------- | --------------------- | ------------------------------------------------------- |
| NFR-C01 | Versi Android minimum | Android 6.0 (API level 23)                              |
| NFR-C02 | Versi iOS minimum     | iOS 14.0                                                |
| NFR-C03 | Versi Flutter SDK     | ^3.11.5 (Dart ^3.11.5)                                  |
| NFR-C04 | Orientasi layar       | Potrait-only (sesuai standar aplikasi mobile kesehatan) |

---

## 5. Garis Waktu Pengembangan

### 5.1 Ikhtisar Garis Waktu

```mermaid
gantt
    title Garis Waktu Pengembangan JagaDosis v1.0
    dateFormat YYYY-MM-DD
    axisFormat %d %b

    section Perencanaan
    Riset & Analisis Kebutuhan     :done, p1, 2026-04-01, 14d
    Desain UI/UX (Wireframe)       :done, p2, 2026-04-08, 14d
    Arsitektur Teknis              :done, p3, 2026-04-15, 7d
    Finalisasi PRD                 :active, p4, 2026-07-25, 5d

    section Pengembangan
    Sprint 1: Auth + Splash        :done, d1, 2026-04-22, 14d
    Sprint 2: Manajemen Obat       :done, d2, 2026-05-06, 14d
    Sprint 3: Alarm & Notifikasi   :done, d3, 2026-05-20, 14d
    Sprint 4: Riwayat & Kepatuhan  :done, d4, 2026-06-03, 14d
    Sprint 5: Profil & Pengaturan  :done, d5, 2026-06-17, 14d
    Sprint 6: Polish & Bug Fix     :done, d6, 2026-07-01, 14d

    section Pengujian
    Pengujian Internal (QA)        :active, t1, 2026-07-15, 14d
    UAT (Beta Testing)             :t2, 2026-07-29, 14d

    section Pra-Peluncuran
    Persiapan Store Listing        :pre1, 2026-08-05, 7d
    Submission ke App Store        :pre2, 2026-08-12, 7d

    section Peluncuran
    Soft Launch (Indonesia)        :l1, 2026-08-19, 7d
    Full Launch                    :l2, 2026-08-26, 7d
```

### 5.2 Detail Tonggak Pencapaian (Milestones)

| #   | Tahap          | Milestone                             | Tenggat     | Deliverable                                                                  | Status         |
| --- | -------------- | ------------------------------------- | ----------- | ---------------------------------------------------------------------------- | -------------- |
| M1  | Perencanaan    | PRD Final & Design System disetujui   | 30 Jul 2026 | Dokumen PRD, Wireframe, Color System, Typography                             | ⏳ In Progress |
| M2  | Pengembangan   | Sprint 1: Auth + Splash selesai       | 05 Mei 2026 | Login, Register, Forgot Password, Auth Gate, Splash Screen                   | ✅ Selesai     |
| M3  | Pengembangan   | Sprint 2: Manajemen Obat selesai      | 19 Mei 2026 | CRUD Obat, Form Obat, Daftar Obat Aktif                                      | ✅ Selesai     |
| M4  | Pengembangan   | Sprint 3: Alarm & Notifikasi selesai  | 02 Jun 2026 | Alarm layar penuh, Snooze, Notifikasi, Auto-stop                             | ✅ Selesai     |
| M5  | Pengembangan   | Sprint 4: Riwayat & Kepatuhan selesai | 16 Jun 2026 | Halaman Riwayat, Kalender, Statistik Kepatuhan, Deteksi Missed               | ✅ Selesai     |
| M6  | Pengembangan   | Sprint 5: Profil & Pengaturan selesai | 30 Jun 2026 | Profil, Data Diri, Kontak Darurat, Pengaturan Notifikasi, Alarm Sound, Legal | ✅ Selesai     |
| M7  | Pengembangan   | Sprint 6: Polish & Bug Fix selesai    | 14 Jul 2026 | Bug fix, UI polish, edge case handling, backward compat                      | ✅ Selesai     |
| M8  | Pengujian      | QA Internal selesai                   | 28 Jul 2026 | Laporan pengujian internal, daftar bug, fix verification                     | ⏳ In Progress |
| M9  | Pengujian      | UAT selesai                           | 11 Agu 2026 | Laporan UAT, umpan balik beta tester, perbaikan final                        | 📋 Planned     |
| M10 | Pra-Peluncuran | Store submission selesai              | 18 Agu 2026 | APK/IPA final, Store listing (screenshot, deskripsi), Review approval        | 📋 Planned     |
| M11 | Peluncuran     | Soft Launch                           | 19 Agu 2026 | Rilis terbatas di Indonesia, monitoring crash & performa                     | 📋 Planned     |
| M12 | Peluncuran     | Full Launch                           | 26 Agu 2026 | Rilis publik penuh di Google Play & App Store                                | 📋 Planned     |

---

## 6. Kriteria Penerimaan

### 6.1 Kriteria Penerimaan per Fitur

#### 6.1.1 Autentikasi

| ID         | Kriteria                               | Skenario UAT                                                                                                                                                                                                          | Status |
| ---------- | -------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ |
| AC-AUTH-01 | Registrasi berhasil dengan data valid  | **Given** form registrasi terbuka **When** user mengisi nama "Budi", email "budi@test.com", password "123456", centang persetujuan, tap Daftar **Then** akun dibuat, email verifikasi terkirim, navigasi ke Dashboard | ⬜     |
| AC-AUTH-02 | Registrasi gagal dengan email duplikat | **Given** email "budi@test.com" sudah terdaftar **When** user mencoba mendaftar dengan email yang sama **Then** pesan error "Email ini sudah terdaftar. Silakan masuk." ditampilkan                                   | ⬜     |
| AC-AUTH-03 | Login berhasil dengan kredensial valid | **Given** akun "budi@test.com" terdaftar **When** user memasukkan email & password benar, tap Masuk **Then** navigasi ke Dashboard, sapaan menampilkan nama "Budi"                                                    | ⬜     |
| AC-AUTH-04 | Login gagal dengan password salah      | **Given** akun terdaftar **When** user memasukkan password salah **Then** pesan "Email atau kata sandi salah." ditampilkan                                                                                            | ⬜     |
| AC-AUTH-05 | Reset password mengirim email          | **Given** form lupa password terbuka **When** user memasukkan email terdaftar, tap Kirim **Then** email reset terkirim, pesan konfirmasi ditampilkan                                                                  | ⬜     |
| AC-AUTH-06 | Logout menghapus data lokal PII        | **Given** user sudah login **When** user tap Logout di Profil **Then** SharedPreferences kosong dari PII, navigasi ke Login, alarm dibatalkan                                                                         | ⬜     |
| AC-AUTH-07 | Persistensi sesi                       | **Given** user sudah login **When** user menutup & membuka kembali aplikasi **Then** navigasi langsung ke Dashboard tanpa perlu login ulang                                                                           | ⬜     |

#### 6.1.2 Manajemen Obat

| ID         | Kriteria                              | Skenario UAT                                                                                                                                                                                         | Status |
| ---------- | ------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ |
| AC-MEDS-01 | Tambah obat berhasil                  | **Given** email terverifikasi, form tambah obat terbuka **When** user mengisi nama "Amoxicillin", dosis "500mg", jadwal "08:00, 20:00", tap Simpan **Then** obat muncul di daftar, 2 alarm terjadwal | ⬜     |
| AC-MEDS-02 | Tambah obat diblokir tanpa verifikasi | **Given** email belum diverifikasi **When** user mencoba menambah obat **Then** dialog peringatan verifikasi ditampilkan, aksi diblokir                                                              | ⬜     |
| AC-MEDS-03 | Edit obat memperbarui alarm           | **Given** obat "Amoxicillin" ada dengan jadwal 08:00, 20:00 **When** user mengubah jadwal menjadi 09:00, 21:00 **Then** alarm lama (08:00, 20:00) dibatalkan, alarm baru (09:00, 21:00) dijadwalkan  | ⬜     |
| AC-MEDS-04 | Hapus obat membatalkan alarm          | **Given** obat "Amoxicillin" ada **When** user tap hapus, konfirmasi Ya **Then** obat hilang dari daftar, alarm dibatalkan, dokumen Firestore dihapus                                                | ⬜     |

#### 6.1.3 Alarm & Notifikasi

| ID          | Kriteria                         | Skenario UAT                                                                                                                                                                                  | Status |
| ----------- | -------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ |
| AC-ALARM-01 | Alarm berbunyi tepat waktu       | **Given** obat terjadwal jam 08:00 **When** jam 08:00 tiba **Then** alarm berbunyi, layar penuh muncul menampilkan nama obat dan dosis                                                        | ⬜     |
| AC-ALARM-02 | Konfirmasi "Sudah Minum"         | **Given** alarm layar penuh muncul **When** user tap "Sudah Minum" **Then** status slot → taken, riwayat tercatat, overlay sukses muncul, alarm berhenti, alarm dijadwalkan ulang untuk besok | ⬜     |
| AC-ALARM-03 | Tunda (Snooze)                   | **Given** alarm layar penuh muncul, snooze diatur 10 menit **When** user tap "Tunda" **Then** alarm berhenti, alarm baru berbunyi dalam 10 menit                                              | ⬜     |
| AC-ALARM-04 | Auto-stop setelah 1 menit        | **Given** alarm berbunyi **When** 60 detik berlalu tanpa respons **Then** alarm berhenti, dosis ditandai 'missed', riwayat tercatat                                                           | ⬜     |
| AC-ALARM-05 | Alarm tidak mati saat reschedule | **Given** alarm sedang berbunyi **When** aplikasi kembali ke foreground memicu rescheduleAll() **Then** alarm yang sedang berbunyi TIDAK dimatikan                                            | ⬜     |

#### 6.1.4 Riwayat & Kepatuhan

| ID         | Kriteria                         | Skenario UAT                                                                                                                                                       | Status |
| ---------- | -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------ |
| AC-HIST-01 | Riwayat menampilkan entri taken  | **Given** dosis Amoxicillin 08:00 dikonfirmasi diminum **When** user buka tab Riwayat **Then** entri "Amoxicillin - taken" muncul untuk tanggal hari ini           | ⬜     |
| AC-HIST-02 | Riwayat menampilkan entri missed | **Given** dosis Amoxicillin 08:00 terlewat **When** user buka tab Riwayat **Then** entri "Amoxicillin - missed" muncul dengan waktu 08:00                          | ⬜     |
| AC-HIST-03 | Kepatuhan harian dihitung benar  | **Given** 3 dosis terjadwal, 2 diminum, 1 terlewat **When** user lihat beranda **Then** kepatuhan = 67% (2/3 × 100, dibulatkan)                                    | ⬜     |
| AC-HIST-04 | Mode tampilan kalender berfungsi | **Given** halaman riwayat terbuka **When** user beralih antara mode Mingguan, Bulanan, Tahunan **Then** data dimuat ulang sesuai mode, navigasi kalender berfungsi | ⬜     |

#### 6.1.5 Profil

| ID         | Kriteria                       | Skenario UAT                                                                                                                                                                                         | Status |
| ---------- | ------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ |
| AC-PROF-01 | Upload foto profil             | **Given** halaman profil terbuka **When** user tap foto → pilih Galeri → pilih gambar **Then** foto profil diperbarui, file tersimpan permanen, file lama dihapus                                    | ⬜     |
| AC-PROF-02 | Simpan data diri               | **Given** email terverifikasi, halaman Data Diri terbuka **When** user mengisi tanggal lahir, jenis kelamin, golongan darah, alergi, tap Simpan **Then** data tersimpan di Firestore dan cache lokal | ⬜     |
| AC-PROF-03 | Kontak darurat dapat dihubungi | **Given** kontak darurat "Ibu - 081234567890" tersimpan **When** user tap ikon telepon di samping kontak **Then** aplikasi telepon terbuka dengan nomor terisi                                       | ⬜     |

### 6.2 Kriteria Penerimaan Produk Keseluruhan

| #   | Kriteria                                                      | Target                                  | Metode Verifikasi          |
| --- | ------------------------------------------------------------- | --------------------------------------- | -------------------------- |
| 1   | Semua persyaratan fungsional P0 terimplementasi dan lulus UAT | 100% fitur P0 lulus                     | Checklist skenario UAT     |
| 2   | Persyaratan fungsional P1 terimplementasi                     | ≥ 90% fitur P1 lulus                    | Checklist skenario UAT     |
| 3   | Crash-free rate selama UAT                                    | ≥ 99.5%                                 | Firebase Crashlytics       |
| 4   | Tidak ada bug kritis (P0) yang belum diselesaikan             | 0 bug P0 open                           | Bug tracker                |
| 5   | Bug berat (P1) yang belum diselesaikan                        | ≤ 3 bug P1 open                         | Bug tracker                |
| 6   | Performa memenuhi standar NFR                                 | 100% NFR Performa terpenuhi             | Laporan pengujian performa |
| 7   | Keamanan memenuhi standar NFR                                 | 100% NFR Keamanan terpenuhi             | Laporan pengujian keamanan |
| 8   | Store listing siap                                            | Screenshot, deskripsi, ikon tervalidasi | Checklist pre-submission   |
| 9   | Dokumen legal (Privacy Policy, Terms) tersedia                | Kedua dokumen dipublikasikan            | Review legal               |

---

## 7. Rencana Pengujian

### 7.1 Strategi Pengujian

```mermaid
flowchart TD
    A["Unit Testing"] --> B["Integration Testing"]
    B --> C["Functional Testing (Manual)"]
    C --> D["Performance Testing"]
    D --> E["Security Testing"]
    E --> F["Compatibility Testing"]
    F --> G["UAT (User Acceptance Testing)"]
    G --> H["Regression Testing (Pre-Release)"]
```

### 7.2 Pengujian Fungsional

| Aspek              | Detail                                                                    |
| ------------------ | ------------------------------------------------------------------------- |
| **Tujuan**         | Memverifikasi semua fitur berfungsi sesuai persyaratan fungsional         |
| **Cakupan**        | Seluruh modul: Auth, Home, Meds, Alarm, History, Profile, Splash          |
| **Metode**         | Manual testing berdasarkan skenario UAT di Bagian 6                       |
| **Sumber Daya**    | 2 QA tester, perangkat Android (min 3 model), perangkat iOS (min 2 model) |
| **Jadwal**         | 15 Jul – 28 Jul 2026 (14 hari)                                            |
| **Kriteria Lulus** | 100% skenario P0 lulus, ≥ 90% skenario P1 lulus                           |

**Tabel Kasus Uji Fungsional Utama:**

| #     | Modul   | Kasus Uji                                      | Prioritas | Hasil yang Diharapkan                                   |
| ----- | ------- | ---------------------------------------------- | --------- | ------------------------------------------------------- |
| FT-01 | Auth    | Registrasi → Login → Logout → Login ulang      | P0        | Alur lengkap berjalan tanpa error                       |
| FT-02 | Auth    | Registrasi tanpa centang persetujuan           | P0        | Tombol Daftar disabled / error ditampilkan              |
| FT-03 | Auth    | Login offline (tanpa koneksi)                  | P0        | Pesan "Tidak ada koneksi internet" ditampilkan          |
| FT-04 | Meds    | Tambah obat multi-jadwal (08:00, 14:00, 20:00) | P0        | 3 alarm terjadwal, 3 slot dosis dibuat                  |
| FT-05 | Meds    | Edit jadwal obat saat ada alarm pending        | P0        | Alarm lama diganti, status slot disesuaikan             |
| FT-06 | Alarm   | Alarm berbunyi saat aplikasi di foreground     | P0        | Layar alarm muncul di atas layar aktif                  |
| FT-07 | Alarm   | Alarm berbunyi saat aplikasi di background     | P0        | Layar alarm muncul sebagai layar penuh                  |
| FT-08 | Alarm   | Alarm berbunyi dari cold start (app killed)    | P0        | Aplikasi terbuka, layar alarm muncul                    |
| FT-09 | Home    | Rollover hari: buka aplikasi keesokan harinya  | P0        | Status reset, dosis kemarin yang pending dicatat missed |
| FT-10 | History | Verifikasi konsistensi data riwayat 7 hari     | P1        | Data riwayat akurat dan konsisten                       |
| FT-11 | Profile | Update data diri → logout → login ulang        | P1        | Data diri terambil ulang dari Firestore                 |
| FT-12 | Profile | Kontak darurat: panggil & SMS                  | P1        | Intent telepon/SMS terbuka dengan nomor benar           |

### 7.3 Pengujian Performa

| Aspek           | Detail                                                           |
| --------------- | ---------------------------------------------------------------- |
| **Tujuan**      | Memastikan aplikasi memenuhi persyaratan non-fungsional performa |
| **Sumber Daya** | Flutter DevTools, Android Profiler, Xcode Instruments            |
| **Jadwal**      | 20 Jul – 25 Jul 2026 (6 hari, paralel dengan QA fungsional)      |

| #     | Kasus Uji                           | Metrik     | Target   | Metode                                  |
| ----- | ----------------------------------- | ---------- | -------- | --------------------------------------- |
| PT-01 | Cold start ke beranda siap          | Waktu (ms) | ≤ 5000ms | Timestamp logging                       |
| PT-02 | Muat daftar 50 obat                 | Waktu (ms) | ≤ 2000ms | Stopwatch di kode + Firestore profiling |
| PT-03 | Muat riwayat 1000+ entri            | Waktu (ms) | ≤ 3000ms | Stopwatch di kode                       |
| PT-04 | Scrolling daftar obat panjang       | FPS        | ≥ 55 FPS | Flutter Performance Overlay             |
| PT-05 | Animasi alarm (pulsing)             | FPS        | ≥ 55 FPS | Flutter Performance Overlay             |
| PT-06 | Memory usage setelah 30 menit aktif | MB         | ≤ 150 MB | Platform profiler                       |
| PT-07 | Ukuran APK final (release)          | MB         | ≤ 50 MB  | Build output                            |

**Kriteria Lulus:** Semua 7 kasus uji memenuhi target.

### 7.4 Pengujian Keamanan

| Aspek      | Detail                                                    |
| ---------- | --------------------------------------------------------- |
| **Tujuan** | Memverifikasi keamanan data pengguna dan integritas akses |
| **Jadwal** | 22 Jul – 28 Jul 2026 (7 hari)                             |

| #     | Kasus Uji                         | Metode                                                                 | Kriteria Lulus                                            |
| ----- | --------------------------------- | ---------------------------------------------------------------------- | --------------------------------------------------------- |
| ST-01 | Akses Firestore tanpa login       | Kirim request REST API langsung ke endpoint Firestore tanpa token auth | Request ditolak (permission-denied)                       |
| ST-02 | Akses data user lain              | Login sebagai User A, coba baca/tulis koleksi User B via REST API      | Request ditolak (permission-denied)                       |
| ST-03 | Tulis data tanpa verifikasi email | Login dengan akun belum terverifikasi, coba tambah obat via REST API   | Request ditolak (permission-denied)                       |
| ST-04 | Logout membersihkan PII           | Logout, inspeksi SharedPreferences                                     | Tidak ada data nama, email, foto, data medis yang tersisa |
| ST-05 | Password tidak tersimpan lokal    | Inspeksi SharedPreferences dan file lokal setelah login                | Tidak ditemukan plaintext password di manapun             |
| ST-06 | Validasi input (injection)        | Masukkan karakter khusus dan skrip HTML/JS di semua field input        | Input di-escape dengan benar, tidak ada eksekusi skrip    |
| ST-07 | Keamanan transmisi data           | Inspeksi traffic jaringan via proxy (Charles/mitmproxy)                | Semua request menggunakan HTTPS, tidak ada plaintext      |

**Kriteria Lulus:** Semua 7 kasus uji lulus tanpa temuan kritis.

### 7.5 Pengujian Kompatibilitas

| Aspek      | Detail                                                                      |
| ---------- | --------------------------------------------------------------------------- |
| **Tujuan** | Memastikan aplikasi berjalan dengan baik di berbagai perangkat dan versi OS |
| **Jadwal** | 25 Jul – 28 Jul 2026 (4 hari, paralel)                                      |

**Matriks Perangkat Uji:**

| #     | Perangkat            | OS         | Ukuran Layar | Resolusi  | Prioritas        |
| ----- | -------------------- | ---------- | ------------ | --------- | ---------------- |
| CD-01 | Samsung Galaxy A14   | Android 13 | 6.6"         | 1080×2408 | P0               |
| CD-02 | Xiaomi Redmi Note 12 | Android 14 | 6.67"        | 1080×2400 | P0               |
| CD-03 | Samsung Galaxy S23   | Android 14 | 6.1"         | 1080×2340 | P1               |
| CD-04 | Google Pixel 7       | Android 15 | 6.3"         | 1080×2400 | P1               |
| CD-05 | Oppo A78             | Android 13 | 6.56"        | 720×1612  | P1               |
| CD-06 | iPhone 13            | iOS 16     | 6.1"         | 1170×2532 | P0               |
| CD-07 | iPhone 15            | iOS 17     | 6.1"         | 1179×2556 | P0               |
| CD-08 | iPhone SE (3rd gen)  | iOS 16     | 4.7"         | 750×1334  | P1 — layar kecil |

**Kriteria Lulus:** Semua kasus uji fungsional P0 lulus di perangkat P0; ≥ 90% lulus di perangkat P1.

### 7.6 Pengujian Penerimaan Pengguna (UAT)

| Aspek         | Detail                                                                                                                                |
| ------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| **Tujuan**    | Memvalidasi bahwa produk memenuhi kebutuhan dan harapan pengguna nyata                                                                |
| **Peserta**   | 15–25 beta tester: 60% pasien penyakit kronis, 20% lansia (dibantu keluarga), 20% pengguna umum                                       |
| **Rekrutmen** | Melalui komunitas kesehatan, apotek mitra, media sosial                                                                               |
| **Jadwal**    | 29 Jul – 11 Agu 2026 (14 hari)                                                                                                        |
| **Metode**    | Distribusi via Firebase App Distribution (Android) + TestFlight (iOS), formulir umpan balik, wawancara 1-on-1 untuk 5 tester terpilih |

**Skenario UAT:**

| #      | Skenario                   | Tugas Tester                                                 | Kriteria Sukses                                                         |
| ------ | -------------------------- | ------------------------------------------------------------ | ----------------------------------------------------------------------- |
| UAT-01 | Onboarding                 | Daftar akun → Verifikasi email → Login                       | Selesai tanpa bantuan dalam ≤ 5 menit                                   |
| UAT-02 | Tambah obat pertama        | Tambah obat dengan 2 jadwal waktu                            | Obat tersimpan, 2 alarm aktif, muncul di daftar                         |
| UAT-03 | Penggunaan harian (3 hari) | Gunakan aplikasi selama 3 hari, respons alarm, lihat riwayat | Alarm berbunyi sesuai jadwal, riwayat akurat, kepatuhan terhitung benar |
| UAT-04 | Kelola profil              | Isi data diri, tambah kontak darurat, ubah nada alarm        | Semua data tersimpan dan dapat diakses kembali                          |
| UAT-05 | Edge case                  | Force-close aplikasi → buka kembali → periksa alarm          | Alarm tetap berfungsi setelah force-close                               |

**Formulir Umpan Balik:**

- System Usability Scale (SUS) — Target skor ≥ 68 (di atas rata-rata)
- Net Promoter Score (NPS) — Target ≥ +30
- Pertanyaan terbuka: fitur favorit, pain point, saran fitur baru

**Kriteria Lulus UAT:**

1. ≥ 90% tester menyelesaikan UAT-01 sampai UAT-04 tanpa hambatan kritis
2. Skor SUS ≥ 68
3. Tidak ada temuan bug P0 baru yang belum di-resolve
4. ≤ 5 bug P1 baru yang diidentifikasi

---

## 8. Analisis Pemangku Kepentingan

### 8.1 Pemangku Kepentingan Internal

| #     | Peran                        | Tanggung Jawab                                                    | Kebutuhan                                                            | Ekspektasi                                                                  |
| ----- | ---------------------------- | ----------------------------------------------------------------- | -------------------------------------------------------------------- | --------------------------------------------------------------------------- |
| SI-01 | **Product Owner**            | Menentukan visi produk, memprioritaskan backlog, menyetujui rilis | Pemahaman jelas tentang kebutuhan pasar dan pengguna                 | Produk yang memenuhi kebutuhan nyata pengguna dengan kualitas tinggi        |
| SI-02 | **Flutter Developer (Lead)** | Arsitektur teknis, implementasi fitur inti, code review           | Spesifikasi teknis yang jelas, infrastruktur development stabil      | Kode yang bersih, maintainable, dan sesuai standar Flutter                  |
| SI-03 | **Flutter Developer**        | Implementasi fitur, bug fixing, unit testing                      | Requirement yang tidak ambigu, akses ke lingkungan staging           | Timeline yang realistis, documentation yang memadai                         |
| SI-04 | **UI/UX Designer**           | Desain antarmuka, prototyping, user research                      | Akses ke data pengguna dan feedback, design tools                    | Desain diimplementasikan sesuai spesifikasi, feedback pengguna terintegrasi |
| SI-05 | **QA Tester**                | Pengujian fungsional, regresi, pelaporan bug                      | Akses ke build terbaru, test plan yang terdokumentasi, perangkat uji | Bug dilaporkan dan di-fix sebelum rilis, kriteria kualitas terpenuhi        |
| SI-06 | **Project Manager**          | Manajemen timeline, koordinasi tim, pelaporan progres             | Dashboard progres real-time, akses ke semua artefak proyek           | Proyek selesai tepat waktu dan sesuai anggaran                              |

### 8.2 Pemangku Kepentingan Eksternal

| #     | Peran                                  | Tanggung Jawab                                   | Kebutuhan                                                    | Ekspektasi                                                        |
| ----- | -------------------------------------- | ------------------------------------------------ | ------------------------------------------------------------ | ----------------------------------------------------------------- |
| SE-01 | **Pengguna Akhir (Pasien)**            | Menggunakan aplikasi untuk mengelola jadwal obat | Aplikasi mudah digunakan, alarm yang andal, data yang aman   | Tidak pernah melewatkan dosis obat, merasa dibantu oleh teknologi |
| SE-02 | **Keluarga/Pengasuh Pasien**           | Mendukung pasien dalam menggunakan aplikasi      | Keyakinan bahwa pasien meminum obat tepat waktu              | Visibilitas terhadap kepatuhan pasien (fitur masa depan)          |
| SE-03 | **Tenaga Medis (Dokter/Apoteker)**     | Mereferensikan aplikasi kepada pasien            | Data kepatuhan yang akurat untuk evaluasi terapi             | Laporan kepatuhan yang bisa dibagikan pasien (fitur masa depan)   |
| SE-04 | **Google/Apple (App Store)**           | Review dan distribusi aplikasi                   | Kepatuhan terhadap kebijakan store (konten, privasi, teknis) | Aplikasi memenuhi semua pedoman app store                         |
| SE-05 | **Firebase/Google Cloud**              | Penyedia infrastruktur backend                   | Penggunaan sesuai terms of service                           | Penggunaan yang fair dan taat aturan                              |
| SE-06 | **Regulator (Kominfo / Otoritas PDP)** | Pengawasan kepatuhan regulasi data pribadi       | Kepatuhan terhadap UU PDP                                    | Perlindungan data pribadi pengguna yang memadai                   |

### 8.3 Matriks RACI

| Aktivitas              | Product Owner | Lead Dev | Developer | UI/UX   | QA      | PM  |
| ---------------------- | ------------- | -------- | --------- | ------- | ------- | --- |
| Definisi requirement   | **A**         | C        | I         | C       | I       | R   |
| Desain UI/UX           | C             | I        | I         | **R/A** | I       | I   |
| Arsitektur teknis      | C             | **R/A**  | C         | I       | I       | I   |
| Implementasi fitur     | I             | **A**    | **R**     | C       | I       | I   |
| Pengujian fungsional   | I             | C        | C         | I       | **R/A** | I   |
| Rilis & deployment     | **A**         | **R**    | C         | I       | C       | R   |
| Monitoring pasca-rilis | **A**         | **R**    | C         | I       | C       | R   |

> **R** = Responsible, **A** = Accountable, **C** = Consulted, **I** = Informed

---

## 9. Analisis Risiko Potensial

### 9.1 Matriks Risiko

```mermaid
quadrantChart
    title Matriks Probabilitas vs Dampak Risiko
    x-axis "Dampak Rendah" --> "Dampak Tinggi"
    y-axis "Probabilitas Rendah" --> "Probabilitas Tinggi"
    quadrant-1 "Prioritas Tinggi"
    quadrant-2 "Monitor Ketat"
    quadrant-3 "Prioritas Rendah"
    quadrant-4 "Monitor Berkala"
    "R01: Alarm Tdk Bunyi": [0.85, 0.65]
    "R02: Battery Optimization": [0.80, 0.75]
    "R03: Data Loss": [0.90, 0.20]
    "R04: Store Rejection": [0.60, 0.30]
    "R05: Low Adoption": [0.70, 0.50]
    "R06: Firebase Cost": [0.50, 0.35]
    "R07: Competitor": [0.55, 0.55]
    "R08: Dev Turnover": [0.65, 0.25]
    "R09: Scope Creep": [0.40, 0.60]
    "R10: Regulation": [0.75, 0.30]
```

### 9.2 Register Risiko Detail

| ID  | Kategori    | Risiko                                                                                                                                             | Probabilitas | Dampak              | Skor (P×D) | Level     |
| --- | ----------- | -------------------------------------------------------------------------------------------------------------------------------------------------- | ------------ | ------------------- | ---------- | --------- |
| R01 | Teknis      | **Alarm tidak berbunyi** pada beberapa perangkat Android karena aggressive battery optimization (Doze mode, OEM-specific killers)                  | Tinggi (4/5) | Tinggi (5/5)        | 20         | 🔴 Kritis |
| R02 | Teknis      | **Battery optimization OEM** (Xiaomi, Oppo, Vivo, Samsung) mematikan proses background aplikasi, menyebabkan alarm dan notifikasi tidak terkirim   | Tinggi (4/5) | Tinggi (5/5)        | 20         | 🔴 Kritis |
| R03 | Teknis      | **Kehilangan data** akibat kegagalan sinkronisasi Firestore saat offline berkepanjangan, atau bug pada rollover status harian                      | Rendah (2/5) | Sangat Tinggi (5/5) | 10         | 🟡 Sedang |
| R04 | Operasional | **Penolakan app store** karena ketidaksesuaian dengan kebijakan terbaru Google Play/App Store (terutama terkait izin alarm/notifikasi Android 13+) | Sedang (3/5) | Tinggi (4/5)        | 12         | 🟡 Sedang |
| R05 | Pasar       | **Adopsi pengguna rendah** karena kurangnya awareness, UX yang belum optimal untuk segmen lansia, atau persaingan dengan aplikasi serupa           | Sedang (3/5) | Tinggi (4/5)        | 12         | 🟡 Sedang |
| R06 | Operasional | **Biaya Firebase melonjak** jika jumlah pengguna aktif melebihi batas gratis Spark plan tanpa kesiapan monetisasi                                  | Sedang (3/5) | Sedang (3/5)        | 9          | 🟡 Sedang |
| R07 | Pasar       | **Persaingan** dari aplikasi pengingat obat yang sudah mapan (Medisafe, MyTherapy, dll.) dengan basis pengguna besar                               | Sedang (3/5) | Sedang (3/5)        | 9          | 🟡 Sedang |
| R08 | Sumber Daya | **Pergantian developer** di tengah proyek menyebabkan knowledge gap dan keterlambatan                                                              | Rendah (2/5) | Tinggi (4/5)        | 8          | 🟢 Rendah |
| R09 | Operasional | **Scope creep** — penambahan fitur di luar cakupan awal yang menyebabkan keterlambatan rilis                                                       | Sedang (3/5) | Sedang (3/5)        | 9          | 🟡 Sedang |
| R10 | Regulasi    | **Perubahan regulasi** perlindungan data (UU PDP enforcement) yang membutuhkan modifikasi signifikan pada penanganan data                          | Rendah (2/5) | Tinggi (4/5)        | 8          | 🟢 Rendah |

---

## 10. Rencana Mitigasi Risiko

### 10.1 R01 & R02: Alarm Tidak Berbunyi / Battery Optimization OEM

| Aspek           | Strategi                                                                                                                                                                                  |
| --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Level**       | 🔴 Kritis                                                                                                                                                                                 |
| **Pencegahan**  | 1. Gunakan library `alarm` Flutter yang memanfaatkan `AlarmManager.setExactAndAllowWhileIdle()` di Android untuk melewati Doze mode                                                       |
|                 | 2. Implementasi penjadwalan ulang otomatis saat aplikasi di-resume (`didChangeAppLifecycleState`) sebagai safety net                                                                      |
|                 | 3. Tambahkan panduan di onboarding/Pusat Bantuan yang menjelaskan cara menonaktifkan battery optimization per OEM (Xiaomi: AutoStart, Samsung: Battery Optimization, Oppo: Battery Saver) |
|                 | 4. Uji pada minimal 5 merek Android teratas di Indonesia (Samsung, Xiaomi, Oppo, Vivo, Realme)                                                                                            |
| **Kontingensi** | 1. Implementasi fallback notifikasi push via Firebase Cloud Messaging (FCM) sebagai lapisan kedua jika alarm lokal gagal                                                                  |
|                 | 2. Tambahkan monitoring alarm delivery rate via analytics, trigger alert jika rate < 95%                                                                                                  |
|                 | 3. Sediakan tombol "Test Alarm" di pengaturan agar pengguna bisa memverifikasi alarm berfungsi                                                                                            |
| **PIC**         | Lead Developer                                                                                                                                                                            |
| **Status**      | ⏳ Pencegahan poin 1 & 2 sudah terimplementasi                                                                                                                                            |

### 10.2 R03: Kehilangan Data

| Aspek           | Strategi                                                                                                                                                    |
| --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Level**       | 🟡 Sedang                                                                                                                                                   |
| **Pencegahan**  | 1. Firestore persistence mode aktif (data tetap bisa dibaca offline)                                                                                        |
|                 | 2. Rollover status harian menggunakan logika yang aman: periksa `statusDate` sebelum reset, simpan riwayat missed hanya untuk slot yang benar-benar pending |
|                 | 3. Backward compatibility: MedicineModel mendukung format status lama (satu token) dan baru (multi-token)                                                   |
|                 | 4. Gunakan `DateTime.fromMillisecondsSinceEpoch(0)` sebagai penanda eksplisit data rusak, bukan `DateTime.now()`                                            |
| **Kontingensi** | 1. Implementasi export/import data manual (fitur v1.1)                                                                                                      |
|                 | 2. Hubungi Firebase Support jika terjadi corruption level Firestore                                                                                         |
| **PIC**         | Lead Developer                                                                                                                                              |
| **Status**      | ✅ Pencegahan poin 1–4 sudah terimplementasi                                                                                                                |

### 10.3 R04: Penolakan App Store

| Aspek           | Strategi                                                                                                  |
| --------------- | --------------------------------------------------------------------------------------------------------- |
| **Level**       | 🟡 Sedang                                                                                                 |
| **Pencegahan**  | 1. Review checklist terbaru Google Play Policy dan Apple App Store Review Guidelines sebelum submission   |
|                 | 2. Implementasi runtime permission request sesuai Android 13+ (POST_NOTIFICATIONS, SCHEDULE_EXACT_ALARM)  |
|                 | 3. Sertakan Privacy Policy URL dan Data Safety declaration yang lengkap                                   |
|                 | 4. Pastikan app tidak mengklaim sebagai perangkat medis (hanya "pengingat", bukan "diagnosis/pengobatan") |
| **Kontingensi** | 1. Siapkan buffer 7 hari di timeline untuk iterasi submission jika ditolak                                |
|                 | 2. Dokumentasikan setiap permintaan izin dengan justifikasi yang jelas untuk disampaikan ke reviewer      |
| **PIC**         | Project Manager + Lead Developer                                                                          |
| **Status**      | 📋 Planned — akan dieksekusi di fase Pra-Peluncuran                                                       |

### 10.4 R05: Adopsi Pengguna Rendah

| Aspek           | Strategi                                                                                       |
| --------------- | ---------------------------------------------------------------------------------------------- |
| **Level**       | 🟡 Sedang                                                                                      |
| **Pencegahan**  | 1. Validasi kebutuhan pengguna melalui UAT dengan 15–25 beta tester dari segmen target         |
|                 | 2. Optimalkan ASO (App Store Optimization): judul, deskripsi, keyword, screenshot yang menarik |
|                 | 3. Kerja sama dengan komunitas kesehatan dan apotek untuk distribusi awal                      |
|                 | 4. Desain onboarding yang sangat sederhana (≤ 3 menit sampai alarm pertama aktif)              |
| **Kontingensi** | 1. Pivot strategi pemasaran: dari B2C ke B2B (kemitraan dengan klinik, rumah sakit, asuransi)  |
|                 | 2. Tambahkan referral system untuk mendorong word-of-mouth                                     |
|                 | 3. Iterasi cepat berdasarkan umpan balik pengguna awal                                         |
| **PIC**         | Product Owner + Project Manager                                                                |
| **Status**      | 📋 Planned                                                                                     |

### 10.5 R06: Biaya Firebase Melonjak

| Aspek           | Strategi                                                                                                     |
| --------------- | ------------------------------------------------------------------------------------------------------------ |
| **Level**       | 🟡 Sedang                                                                                                    |
| **Pencegahan**  | 1. Arsitektur data per-user (`users/{uid}/...`) membatasi read/write scope, menghindari full-collection scan |
|                 | 2. Gunakan SharedPreferences sebagai cache lokal untuk mengurangi Firestore reads                            |
|                 | 3. Monitoring Firebase Usage Dashboard mingguan                                                              |
|                 | 4. Set billing alert di Google Cloud Console pada threshold Rp 300.000/bulan                                 |
| **Kontingensi** | 1. Migrate ke self-hosted backend (Supabase, Appwrite) jika biaya melebihi Rp 1.000.000/bulan tanpa revenue  |
|                 | 2. Implementasi hard limit jumlah obat dan entri riwayat per pengguna untuk mengontrol volume data           |
| **PIC**         | Lead Developer + Product Owner                                                                               |
| **Status**      | 📋 Planned                                                                                                   |

### 10.6 R07: Persaingan

| Aspek           | Strategi                                                                                                                                              |
| --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Level**       | 🟡 Sedang                                                                                                                                             |
| **Pencegahan**  | 1. Fokus pada diferensiasi: alarm layar penuh paksa (tidak bisa di-dismiss), UI Bahasa Indonesia penuh, desain yang familiar untuk pengguna Indonesia |
|                 | 2. Respons cepat terhadap umpan balik pengguna — iterasi 2 minggu sekali                                                                              |
|                 | 3. Roadmap fitur unik: integrasi dengan BPJS data, laporan kepatuhan PDF untuk dokter                                                                 |
| **Kontingensi** | 1. Pivot ke niche market yang belum terlayani (mis. pengingat obat untuk TBC — program nasional)                                                      |
|                 | 2. White-label solution untuk klinik/apotek                                                                                                           |
| **PIC**         | Product Owner                                                                                                                                         |
| **Status**      | 📋 Planned                                                                                                                                            |

### 10.7 R08–R10: Risiko Rendah

| ID  | Risiko               | Strategi Pencegahan                                                                                                                                       | Strategi Kontingensi                                                                                   |
| --- | -------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| R08 | Pergantian developer | Dokumentasi kode yang baik (komentar Bahasa Indonesia di kode), arsitektur repository pattern yang modular (models → repositories → services → screens)   | Onboarding developer baru dipermudah oleh arsitektur yang terstruktur; PRD ini menjadi referensi utama |
| R09 | Scope creep          | PRD ini sebagai kontrak scope; setiap permintaan fitur baru harus melalui proses prioritisasi oleh Product Owner                                          | Fitur tambahan masuk ke backlog v1.1+, bukan v1.0                                                      |
| R10 | Perubahan regulasi   | Arsitektur consent versioning sudah terimplementasi (consentVersion, termsVersion, consentAcceptedAt); Privacy Policy & Terms dapat diperbarui kapan saja | Jika UU PDP membutuhkan perubahan signifikan, alokasikan sprint khusus compliance                      |

---

## 11. Lampiran

### 11.1 Arsitektur Teknis

```mermaid
graph TB
    subgraph "Presentasi (Flutter UI)"
        A["Splash Screen"] --> B["Auth Gate"]
        B --> C["Login / Register"]
        B --> D["Dashboard"]
        D --> E["Home Page"]
        D --> F["History Page"]
        D --> G["Meds Page"]
        D --> H["Profile Page"]
        I["Alarm Ring Page"]
    end

    subgraph "Layanan (Services)"
        J["AuthService"]
        K["AlarmService"]
        L["NotificationService"]
        M["ProfileService"]
        N["MedicineEvents"]
    end

    subgraph "Data (Repositories + Models)"
        O["MedicineRepository"]
        P["HistoryRepository"]
        Q["UserProfileRepository"]
        R["PreferenceHandler"]
    end

    subgraph "Backend (Firebase)"
        S["Firebase Auth"]
        T["Cloud Firestore"]
        U["Firestore Security Rules"]
    end

    subgraph "Platform"
        V["Android Alarm Manager"]
        W["iOS Notification Center"]
    end

    C --> J
    E --> O
    E --> P
    E --> K
    F --> P
    G --> O
    G --> L
    H --> M
    H --> Q
    H --> R
    I --> O
    I --> P
    I --> K

    J --> S
    O --> T
    P --> T
    Q --> T
    T --> U
    K --> V
    K --> W
    L --> V
    L --> W
```

### 11.2 Struktur Data Firestore

```
Firestore Database
└── users/
    └── {uid}/                          # Dokumen profil pengguna
        ├── name: string
        ├── email: string
        ├── birthDate: string
        ├── gender: string
        ├── bloodType: string
        ├── allergies: string
        ├── consentVersion: string
        ├── termsVersion: string
        ├── consentAcceptedAt: string
        ├── updatedAt: timestamp
        │
        ├── medicines/
        │   └── {medicineId}/           # Dokumen obat
        │       ├── medicineName: string
        │       ├── dose: string
        │       ├── scheduleTime: string    # "08:00, 20:00"
        │       ├── status: string          # "taken, pending"
        │       ├── statusDate: string      # "2026-07-25"
        │       ├── enableNotification: int # 0 atau 1
        │       └── createdAt: string       # ISO 8601
        │
        └── history/
            └── {historyId}/            # Dokumen riwayat konsumsi
                ├── medicineName: string
                ├── takenAt: string         # ISO 8601
                └── status: string          # "taken" | "missed"
```

### 11.3 Palet Warna (Design System)

| Nama              | Hex               | Penggunaan                                |
| ----------------- | ----------------- | ----------------------------------------- |
| Medical Blue      | `#0F6BD7`         | Primary color, tombol utama, AppBar       |
| Dark Blue         | `#003D7C`         | Gradient bawah splash screen              |
| Background Blue   | _Lihat AppColors_ | Latar belakang halaman                    |
| Surface White     | _Lihat AppColors_ | Latar belakang kartu                      |
| Wellness Green    | _Lihat AppColors_ | Indikator keberhasilan, progres kepatuhan |
| Text Dark         | _Lihat AppColors_ | Teks utama                                |
| Text Grey         | _Lihat AppColors_ | Teks sekunder, caption                    |
| Primary Container | _Lihat AppColors_ | Container navigasi aktif                  |
| Outline Variant   | _Lihat AppColors_ | Border dan divider                        |

### 11.4 Daftar Teknologi & Dependencies

| Teknologi                   | Versi   | Tujuan                               |
| --------------------------- | ------- | ------------------------------------ |
| Flutter SDK                 | ^3.11.5 | Framework UI cross-platform          |
| Firebase Core               | ^4.11.0 | Inisialisasi Firebase                |
| Firebase Auth               | ^6.5.4  | Autentikasi pengguna                 |
| Cloud Firestore             | ^6.6.0  | Database cloud                       |
| Alarm                       | ^5.0.0  | Penjadwalan alarm native             |
| Flutter Local Notifications | ^22.0.1 | Notifikasi lokal                     |
| Google Fonts                | ^8.1.0  | Tipografi (Plus Jakarta Sans, Inter) |
| SharedPreferences           | ^2.5.5  | Cache lokal                          |
| Image Picker                | ^1.1.2  | Pilih foto profil                    |
| URL Launcher                | ^6.3.0  | Buka telepon/SMS/URL                 |
| Audioplayers                | ^6.1.0  | Pratinjau nada dering                |
| File Picker                 | ^8.1.4  | Impor file audio kustom              |
| Path Provider               | ^2.1.5  | Path folder permanen                 |
| Intl                        | ^0.20.2 | Format tanggal Bahasa Indonesia      |
| Flutter Timezone            | ^5.1.0  | Zona waktu lokal                     |

### 11.5 Glosarium

| Istilah                   | Definisi                                                                                                   |
| ------------------------- | ---------------------------------------------------------------------------------------------------------- |
| **Dosis (Dose Slot)**     | Satu obat pada satu jam terjadwal. Obat yang diminum 2× sehari menghasilkan 2 dose slot                    |
| **Kepatuhan (Adherence)** | Persentase dosis yang diminum tepat waktu dari total dosis yang dijadwalkan                                |
| **Taken**                 | Status dosis yang sudah dikonfirmasi diminum oleh pengguna                                                 |
| **Missed**                | Status dosis yang terlewat (jam sudah lewat tanpa konfirmasi atau alarm auto-stop)                         |
| **Pending**               | Status dosis yang belum jatuh tempo atau belum dikonfirmasi                                                |
| **Snooze**                | Menunda alarm untuk diingatkan kembali dalam durasi tertentu                                               |
| **Rollover**              | Proses reset status harian saat hari berganti (slot pending kemarin → missed, lalu semua reset ke pending) |
| **Auth Gate**             | Mekanisme routing otomatis berdasarkan status sesi Firebase Auth                                           |
| **PII**                   | Personally Identifiable Information — data yang bisa mengidentifikasi individu                             |
| **Cold Start**            | Membuka aplikasi dari nol (bukan dari background)                                                          |

---

> [!IMPORTANT]
> Dokumen ini adalah sumber kebenaran tunggal (_single source of truth_) untuk ruang lingkup, target, dan standar kualitas JagaDosis v1.0. Setiap perubahan signifikan terhadap cakupan produk harus didiskusikan dan disetujui oleh Product Owner sebelum diimplementasikan, dan tercermin dalam pembaruan dokumen ini.

---

**Disusun oleh:** Tim Pengembangan JagaDosis  
**Ditinjau oleh:** _[Nama Product Owner]_  
**Disetujui oleh:** _[Nama Stakeholder]_  
**Tanggal Persetujuan:** _[Menunggu persetujuan]_
