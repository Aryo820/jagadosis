# CONTEXT — JagaDosis

> Ringkasan project buat dibaca cepat sebelum ngoding. Sumber: `PRD_JagaDosis.md`, `pubspec.yaml`, `firestore.rules`, dan kode di `lib/`.
> Terakhir diperbarui: 2 Jan 2027.
>
> **Aturan untuk agent:** setiap selesai mengerjakan sesuatu, update file ini. Perbaiki bagian yang berubah (status fitur, temuan, arsitektur), lalu tambahkan satu baris di bagian **Log perubahan** paling bawah.

## Apa ini

**JagaDosis** adalah aplikasi Flutter (Android + iOS) untuk pengingat minum obat. Fiturnya: alarm layar penuh, pelacakan kepatuhan harian, riwayat konsumsi, dan profil medis. Semua UI berbahasa Indonesia.

- Package Dart: `aplikasi` (import pakai `package:aplikasi/...`)
- Versi: `1.0.2+8`, Dart SDK `^3.11.5`
- Firebase project: `jagadosis-cfc6e` (Auth + Firestore + Crashlytics). Belum ada Storage, Analytics, atau Cloud Functions.
- Status: sudah rilis di Play Store; QA & pengembangan lanjutan tetap jalan (PRD Sprint 1–6 selesai).

## Stack

| Kebutuhan | Package |
|---|---|
| Backend | `firebase_core`, `firebase_auth`, `google_sign_in`, `cloud_firestore`, `firebase_crashlytics` |
| Alarm bunyi jam-H (layar penuh) | `alarm` ^5 |
| Notifikasi pra-pengingat (30 & 15 menit sebelum) | `flutter_local_notifications`, `timezone`, `flutter_timezone` |
| Cache lokal | `shared_preferences` |
| Media | `image_picker` (foto profil), `file_picker` + `audioplayers` (nada alarm kustom) |
| Lain-lain | `url_launcher` (telp/SMS), `google_fonts`, `intl` (`id_ID`), `path_provider` |

State management: **tidak pakai library**. Pakai `StatefulWidget` + `setState`, ditambah satu `ValueNotifier` global (`medicineDataRevision` di `services/medicine_events.dart`) buat memberi tahu layar kalau data obat berubah dari luar, misalnya dari layar alarm.

## Arsitektur

Berlapis sederhana: **Screens → Services → Repositories → Firebase / SharedPreferences**.

```
lib/
├── main.dart                 # init Firebase, notif, reschedule alarm, listener Alarm.ringing → AlarmRingPage
├── firebase_options.dart     # generated (flutterfire)
├── database/preference_handler.dart   # wrapper SharedPreferences (static)
├── models/                   # MedicineModel, HistoryModel, UserProfile (toMap/fromMap manual)
├── repositories/             # akses Firestore per-uid
│   ├── medicine_repository.dart       # users/{uid}/medicines
│   ├── history_repository.dart        # users/{uid}/history
│   └── user_profile_repository.dart   # users/{uid}
├── services/
│   ├── auth_service.dart          # wrapper FirebaseAuth (+Google) + pesan error Indonesia
│   ├── account_deletion_service.dart # hapus akun: reauth (password/Google) → hapus data → bersihkan perangkat
│   ├── profile_service.dart       # sinkron profil Firestore ⇄ cache prefs
│   ├── notification_service.dart  # FAÇADE: notif pra-pengingat + mendelegasikan ke AlarmService
│   ├── alarm_service.dart         # alarm one-shot, emulasi harian, snooze, resolveSlot
│   └── medicine_events.dart       # ValueNotifier revisi data
├── screens/
│   ├── splash/ → auth/auth_gate → login | dashboard_page (bottom nav)
│   ├── home/ (beranda, kepatuhan, jadwal terdekat, rollover & deteksi missed)
│   ├── meds/ (daftar + form tambah/edit)
│   ├── history/ (mingguan/bulanan/tahunan)
│   ├── profile/ (data diri, kontak darurat, notif, nada alarm, bantuan)
│   ├── alarm/alarm_ring_page.dart (layar penuh, Sudah Minum / Tunda, auto-missed 1 menit)
│   └── legal/ (privasi, S&K)
├── extensions/navigator.dart
└── utils/ (app_colors, streak_calculator)
```

```mermaid
flowchart TD
    UI["Screens"] --> NS["NotificationService (facade)"]
    NS --> AS["AlarmService"]
    UI --> PS["ProfileService"]
    UI --> AuthS["AuthService"]
    UI --> MR["MedicineRepository"]
    UI --> HR["HistoryRepository"]
    PS --> UPR["UserProfileRepository"]
    PS --> PH["PreferenceHandler"]
    AS --> MR
    MR --> FS[("Firestore")]
    HR --> FS
    UPR --> FS
    AuthS --> FA[("Firebase Auth")]
    AS --> OS["Alarm native OS"]
```

### Konvensi penting

- **Repository selalu scoped ke `currentUser.uid`**. Kalau belum login, `_col` bernilai `null`, jadi operasi diam saja atau mengembalikan list kosong.
- **Tulis ke Firestore pakai timeout 3 detik** (`_commit`). Saat offline, Future tulis baru selesai setelah server ack. Timeout ini bikin UI tetap lanjut karena cache lokal sudah ter-update.
- **ID dokumen dibuat di sisi app** (`MedicineModel.id`, `HistoryModel.id`).
- **Status multi-slot disimpan sebagai string CSV** yang sejajar dengan `scheduleTime`. Contoh: `scheduleTime: "08:00, 20:00"` dan `status: "taken, pending"`. Selalu baca lewat `slotStatuses` karena getter itu juga menormalkan data lama yang cuma punya satu token.
- **`dose` itu string gabungan**, contoh `"500 Tablet • Sesudah Makan • 1x Sehari"`. Bentuk sediaan dan relasi makan **bukan field terpisah** di Firestore. Form mem-parse string ini dan mendukung format lama yang terdiri dari 4 bagian.
- **ID alarm dibuat deterministik**: `(hash(medicineId) % space + 1) * 8 + timeIndex`, dengan maksimal 8 jadwal per obat. `resolveSlot()` menghitung balik ID ini ke obat dan slotnya.
- **Jangan panggil `rescheduleAll()` saat ada alarm yang sedang bunyi**, karena fungsi itu memanggil `Alarm.stopAll()`. Guard-nya ada di `main.dart` (startup dan lifecycle resume).
- **Hapus akun selalu reauth dulu, baru hapus data.** Akun email/kata sandi wajib memasukkan kata sandi (`EmailAuthProvider.credential`), akun Google lewat pemilih akun. Tidak boleh ada penghapusan Firestore sebelum verifikasi berhasil.
- Komentar di kode pakai Bahasa Indonesia.

## Alur data ke Firebase

### Struktur Firestore

```
users/{uid}                    name, email, birthDate, gender, bloodType, allergies,
                               consentVersion, termsVersion, consentAcceptedAt, updatedAt(serverTimestamp)
users/{uid}/medicines/{id}     id, medicineName, dose, scheduleTime, status, statusDate(yyyy-MM-dd),
                               enableNotification(int 0/1), createdAt(ISO),
                               scheduleType('daily'|'specific_days'|'interval'),
                               scheduleDays(List<int> 1..7), intervalDays(int),
                               startDate(yyyy-MM-dd?), endDate(yyyy-MM-dd?),
                               stock(int?), stockPerDose(int), refillThreshold(int?)
users/{uid}/history/{id}       id, medicineName, takenAt(ISO string), status('taken'|'missed')
```

`takenAt` disimpan sebagai string ISO, jadi query rentang tanggal cukup pakai perbandingan string dan index satu field saja, tanpa composite index.

### Security rules (`firestore.rules`)

- Semua akses hanya untuk pemilik data (`request.auth.uid == uid`), baik baca maupun tulis.
- Pendaftaran tidak mengirim email verifikasi. Setelah login, pengguna bisa langsung memakai aplikasi tanpa banner atau dialog verifikasi email.

### Alur utama

```mermaid
sequenceDiagram
    participant U as User
    participant App
    participant Auth as Firebase Auth
    participant FS as Firestore
    participant OS as Alarm OS

    U->>App: Register
    App->>Auth: createUser + displayName + sendEmailVerification
    App->>FS: set users/{uid} (nama, email, consent) merge
    U->>App: Login
    App->>Auth: signIn
    App->>FS: ProfileService.pullIntoCache (users/{uid} -> prefs)
    App->>OS: NotificationService.rescheduleAll (baca medicines)
    U->>App: Tambah/Edit obat
    App->>FS: set medicines/{id}
    App->>OS: schedule notif 30/15 menit + alarm jam-H
    OS-->>App: Alarm.ringing -> AlarmRingPage
    U->>App: Sudah Minum / Tunda / (diam 1 menit = missed)
    App->>FS: update status slot + add history/{id}
    App->>OS: jadwalkan ulang slot (besok) / snooze
    App->>App: notifyMedicineDataChanged()
```

- **Rollover harian dan deteksi missed** terjadi di `HomePage._rollOverOldStatuses`. Kalau `statusDate` bukan hari ini, slot `pending` yang jamnya sudah lewat dicatat `missed` ke history (pakai timestamp jadwal), lalu semua slot di-reset ke `pending`. Slot yang jamnya lebih awal dari `createdAt` tidak dihitung missed.
- **Data yang HANYA disimpan lokal di SharedPreferences** (tidak sinkron ke cloud): foto profil (path file), kontak darurat (JSON), pengaturan notifikasi, dan nada alarm.

## Status fitur vs PRD

### ✅ Sudah jadi (ada di kode)

| Modul | Fitur |
|---|---|
| Auth | Register (+consent, tanpa verifikasi email), login (email/sandi & Google Sign-In), lupa password, logout (bersihkan PII + cancel alarm + Google sign-out), hapus akun permanen (ketik `HAPUS` + kata sandi untuk akun email, pemilih akun untuk akun Google; reauth wajib sebelum data dihapus), AuthGate |
| Home | Sapaan dan tanggal, kepatuhan harian (progress circle, hanya obat aktif hari ini), strip streak, banner stok menipis/habis, jadwal terdekat + "Sudah Minum" (potong stok otomatis), deteksi missed & rollover hormati jadwal fleksibel/durasi, pull-to-refresh |
| Meds | Daftar (aktif + selesai), tambah/edit (multi-jadwal, jadwal fleksibel, durasi, pelacakan stok, sediaan, relasi makan), isi ulang stok, lencana meta, hapus |
| Alarm | Layar penuh (PopScope), snooze 5–60 menit, auto-missed 1 menit, pra-pengingat 30/15 menit (hormati jadwal fleksibel & durasi), potong stok otomatis + notif stok menipis/habis, reschedule otomatis, nada kustom |
| History | Mode mingguan/bulanan/tahunan, statistik kepatuhan, kartu streak & 5 lencana pencapaian, navigasi kalender |
| Profil | Foto (lokal), data diri (Firestore + cache), kontak darurat (telp/SMS), pengaturan notifikasi, pusat bantuan, legal |
| Splash | Animasi 4 detik, penanganan khusus kalau app dibuka dari alarm |

### ⏳ Belum jadi / gap

| Item | Keterangan |
|---|---|
| Analytics | Crashlytics sudah terpasang (hanya aktif di build release); Analytics belum, jadi metrik retensi/event PRD (BO-01) belum ada |
| Link web hapus akun | Halaman **live di https://jagadosis-cfc6e.web.app** (deploy 8 Des 2026, Google Form terpasang). Site terpisah `hapus-akun-jagadosis.web.app` belum dibuat (404), jadi pakai URL default. **Belum didaftarkan di Play Console**: deklarasi Keamanan data masih dijawab "Tidak", jadi pertanyaan URL hapus akun tidak muncul. File: `E:\web\hapus-akun-jagadosis\public\*` |
| Test | Unit & widget test untuk `MedicineModel`, `StreakCalculator`, `AlarmService`/`NotificationService`, `HomePage` schedule/rollover filter, `MedicineFormPage`, `AuthService`/UI Google Sign-In, halaman hapus akun, plus smoke test splash (total 52 test). Belum ada test untuk repository Firestore |
| Sinkron cloud untuk kontak darurat & foto | Masih lokal saja, jadi hilang kalau ganti perangkat |
| Field terstruktur untuk sediaan / relasi makan | Masih digabung di string `dose`. Rawan rusak kalau format string-nya berubah |
| Fitur premium PRD (laporan PDF, reminder keluarga, wearable) | Baru sebatas rencana (BF-02) |
| Milestone M8–M12 | QA, UAT, store submission, dan launch masih berjalan atau baru direncanakan |

### ⚠️ Temuan saat review

- ~~**Kontak darurat tidak dihapus waktu logout.**~~ ✅ Sudah diperbaiki 2026-12-02: `PreferenceHandler.logOut()` sekarang ikut menghapus `_keyEmergencyContacts`.
- Hapus obat tidak ikut menghapus history-nya. Ini kemungkinan memang disengaja supaya riwayat tetap ada.
- `enableNotification` disimpan sebagai int 0/1 (warisan SQLite), bukan bool.
- **Google Form hapus akun masih meminta login Google** (banner "Sign in to Google to save your progress"), jadi pengguna tanpa akun Google tidak bisa mengajukan lewat web. Matikan "Batasi 1 respons" dan "Kumpulkan alamat email" di Setelan → Respons.
- **Teks legal vs Data safety:** kebijakan privasi menyebut kontak darurat ikut dikumpulkan (padahal lokal di SharedPreferences), sedangkan pusat bantuan bilang data tidak diunggah ke server (padahal tersimpan di Firestore). Selaraskan sebelum deklarasi Keamanan data dikirim.
- **Built-in Kotlin aktif** (AGP 9.3.1, `android.newDsl=false`). Flutter 3.50.4 masih mendeteksi deklarasi KGP bersyarat lewat regex di `alarm`, `firebase_auth`, `firebase_core`, dan `firebase_crashlytics`. Pemeriksaan Gradle setelah evaluasi memastikan KGP tidak aktif di keempat plugin maupun `app`.

## Tinjauan visual

Nilai keseluruhan (Arif/Sari/Direktur): putaran 1 7,7/7,5/7,8; putaran 2 8,1/8,2/8,3; putaran 3 8,6/8,6/8,6; putaran 4 8,3/8,6/8,7 (rata-rata 8,53). Riwayat tetap terendah: 7,0 → 7,43 → 7,86 → 7,96 (+0,10). Putaran 5 belum dinilai.

Riwayat menghitung dosis terlewat dari status `missed`, jumlah bulanan dari catatan, bukan hari. Target berikutnya berupa lingkaran kosong. `test/visual_review_test.dart` memakai repositori tiruan, jam tetap dan preferensi sintetis. Untuk PNG 780 px, siapkan `build/Inter.ttf` dan `build/PlusJakartaSans.ttf`, lalu `rtk proxy flutter test --dart-define=REVIEW=putaran5 test/visual_review_test.dart`. Hasil lokal di `build/review/`, bukan untuk commit.

## Perintah umum

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
firebase deploy --only firestore:rules   # deploy rules
```

## File kunci yang dibaca dulu sesuai tugas

- Logika status dosis: `lib/models/medicine_model.dart`, `lib/screens/home/home_page.dart`
- Alarm: `lib/services/alarm_service.dart`, `lib/services/notification_service.dart`, `lib/screens/alarm/alarm_ring_page.dart`, `lib/main.dart`
- Data / Firebase: `lib/repositories/*`, `firestore.rules`
- Auth: `lib/services/auth_service.dart`, `lib/screens/auth/*`
- Halaman web hapus akun: `E:\web\hapus-akun-jagadosis\public\index.html`, `config.js` (form/email/tautan), `README.md` (SOP admin)

## Log perubahan

| Tanggal | Perubahan |
|---|---|
| 2026-12-02 | `CONTEXT.md` dibuat dari hasil review PRD, `pubspec.yaml`, `firestore.rules`, dan `lib/` |
| 2026-12-02 | Fix: kontak darurat dihapus saat logout (`preference_handler.dart`), sesuai FR-AUTH-04 / NFR-S04 |
| 2026-12-02 | Tambah `AGENTS.md`: aturan agent untuk baca dan update `CONTEXT.md` |
| 2026-12-02 | Tahap 1/4 fitur baru: tambah field & logika durasi/jadwal fleksibel/stok di `medicine_model.dart`, `streak_calculator.dart`, `history_repository.dart` (`getHistoriesSince`), + 13 unit test lulus |
| 2026-12-02 | Upgrade Android build ke Gradle 9.5.0, AGP 9.3.1, Kotlin 2.4.20 (`compilerOptions`), & Java 17 agar cocok dengan Flutter 3.50.1 (`gradle-wrapper.properties`, `settings.gradle.kts`, `app/build.gradle.kts`) |
| 2026-12-02 | Fix build Android Windows + Flutter 3.50.1: tambah `kotlin.incremental=false` (`android/gradle.properties`), paksa `compileSdk >= 36` untuk subproject plugin lama seperti `file_picker` (`android/build.gradle.kts`), dan pasang Android SDK 36 + NDK 28 di `E:\AndroidSDK`. `flutter build apk --debug` berhasil |
| 2026-12-02 | Tahap 2/4 fitur baru: penjadwalan alarm & pra-pengingat hormati durasi/jadwal fleksibel/slot selesai, tambah notifikasi stok menipis/habis, & sinkronisasi façade saat resume/konfirmasi (`alarm_service.dart`, `notification_service.dart`, `main.dart`, `alarm_ring_page.dart`, `home_page.dart`, `test/alarm_notification_schedule_test.dart`; 27 test lulus) |
| 2026-12-02 | Tahap 3/4 fitur baru: UI jadwal fleksibel, durasi pengobatan, & pelacakan stok di `medicine_form_page.dart`; lencana jadwal/durasi/stok, pemisahan obat aktif vs selesai, & dialog isi ulang stok di `medicine_page.dart`; + widget test `test/medicine_form_widget_test.dart` (29 test lulus) |
| 2026-12-02 | Tahap 4/4 fitur baru selesai: filter obat aktif hari ini & rollover/missed jadwal fleksibel, potong stok otomatis + notif stok menipis/habis, banner stok menipis, strip streak di `home_page.dart`, potong stok & info sisa stok di `alarm_ring_page.dart`, kartu streak & lencana pencapaian di `history_page.dart`, + `test/home_schedule_summary_test.dart` (32 test lulus) |
| 2026-12-02 | Tambah login & daftar dengan Google (`google_sign_in` v7): `AuthService.signInWithGoogle()` + `signOut()`, widget `GoogleSignInButton`, integrasi di `login_page.dart` & `register_page.dart` (+persetujuan kebijakan), + `test/google_auth_test.dart` (36 test lulus). Catatan: butuh aktifkan provider Google + tambah SHA-1 & ganti `google-services.json` di Firebase Console |
| 2026-12-03 | `login_page.dart`: ganti tombol outline "Daftar" jadi tautan teks "Belum punya akun? Daftar" agar seragam dengan tautan "Sudah punya akun? Masuk" di `register_page.dart` |
| 2026-12-03 | `register_page.dart`: rapatkan spasi vertikal (padding kartu, jarak antar-field, jarak judul) agar seluruh form muat satu layar tanpa scroll di HP 360×800 (terverifikasi di Redmi 9C); scroll hanya tersisa sebagai pengaman saat keyboard muncul/layar pendek |
| 2026-12-03 | Fitur hapus akun permanen: halaman `delete_account_page.dart` (peringatan, password/Google, ketik `HAPUS`), `account_deletion_service.dart` (re-auth → hapus medicines/history/profil → hapus akun Auth → bersihkan notifikasi & prefs), tombol "Hapus Akun" di `profile_page.dart`, `deleteAllForUser()` di repository, rules delete tanpa syarat verifikasi, + `test/delete_account_test.dart` (40 test lulus). **Perlu `firebase deploy --only firestore:rules`** |
| 2026-12-03 | Hapus akun disederhanakan (opsi B): kolom password dihapus, cukup ketik `HAPUS`; akun Google tetap lewat pemilih akun; bila sesi email terlalu lama, data sudah terhapus tapi akun Auth perlu dihapus ulang setelah login — `delete_account_page.dart`, `account_deletion_service.dart`, `auth_service.dart`, `test/delete_account_test.dart` |
| 2026-12-03 | Fix alur hapus akun: reauth wajib sebelum hapus data. Akun email memasukkan kata sandi (`AuthService.reauthenticateWithPassword` + `EmailAuthProvider.credential`), akun Google tetap pemilih akun; tombol baru aktif setelah `HAPUS` + password; password tidak disimpan/di-log; + 16 test (`auth_service.dart`, `account_deletion_service.dart`, `delete_account_page.dart`, `test/delete_account_test.dart`; 52 test lulus) |
| 2026-12-05 | Draf halaman web hapus akun untuk kebijakan Play Store: struktur, teks Indonesia, field Google Form, SOP admin, template email, dan panduan deploy Firebase Hosting di `E:\web\hapus-akun-jagadosis\README.md` (belum di-deploy) |
| 2026-12-09 | Halaman hapus akun live di Firebase Hosting **https://jagadosis-cfc6e.web.app** (deploy 8 Des): `public/index.html`, `styles.css`, `app.js`, `config.js`, `404.html`; Google Form `forms.gle/kEojzGDNCrQvd1qU9` terpasang. Catatan: `hapus-akun-jagadosis.web.app` masih 404, `supportEmail`/`privacyUrl`/`termsUrl` kosong, canonical masih menunjuk site yang belum ada |
| 2026-12-09 | Temuan Play Console: pertanyaan URL hapus akun tidak muncul karena "Keamanan data" dijawab **Tidak**. Perbaikan: jawab **Ya**, deklarasikan Nama/Alamat email/ID pengguna/Info pribadi lainnya/Info kesehatan (dikumpulkan, tidak dibagikan, terenkripsi), lalu isi `https://jagadosis-cfc6e.web.app` dan centang "Di aplikasi" + "Tautan web" |
| 2026-12-09 | Crashlytics aktif: `firebase_crashlytics` 5.4.1 (6.x butuh Firebase Core 5), plugin Gradle 3.0.8, handler `FlutterError.onError` + `PlatformDispatcher.onError` di `main.dart`; pengiriman dimatikan di build debug. `flutter analyze` bersih, 52 test lulus, build APK debug & release sukses. Versi dinaikkan ke `1.0.2+8`; rilis baru diperlukan agar aktif di Play |
| 2026-12-09 | Rapikan info analyzer `curly_braces_in_flow_control_structures` di `alarm_sound_page.dart` |
| 2026-12-17 | Tambah `.vscode/settings.json` agar `[dart]` memakai formatter `Dart-Code.dart-code` (global settings memakai Prettier). Flutter SDK dipulihkan di `C:\flutter` (Flutter 3.50.3 / Dart 3.14.3); `dart format lib test` bersih (19 file dirapikan) |
| 2026-12-17 | Sederhanakan kondisi `_getGreeting()` di `home_page.dart`: `hour > 14 && hour < 18` → `hour < 18` (perilaku sama) |
| 2026-12-26 | Hapus kewajiban verifikasi email untuk pengguna login: hapus `utils/email_verification_guard.dart`, banner & guard di `home_page.dart`/`medicine_page.dart`/`profile_page.dart`, method verifikasi di `auth_service.dart`, longgarkan `firestore.rules` (sudah di-deploy ke `jagadosis-cfc6e`), sederhanakan pesan daftar (`register_page.dart`) & error simpan obat (`medicine_form_page.dart`), PRD disinkronkan; `flutter analyze` bersih, 52 test lulus |
| 2027-01-01 | Rancangan 1 putaran 1: 11 halaman dan navigasi di `lib/screens`, uji 320/360/390/430 di `test/visual_review_test.dart` serta `test/medicine_form_widget_test.dart`. 101 tes lulus. |
| 2027-01-01 | Putaran 2: perbaiki kontras, ringkasan dosis, jam 24 jam, pilihan jadwal, email baca-saja, kontak, bantuan dan label di `lib/screens`. Uji regresi di `test/`, 19 PNG lokal. |
| 2027-01-01 | Putaran 3: kalender dan target Riwayat, aturan pakai, keadaan kosong, profil, autentikasi dan bantuan di `lib/screens`. 102 tes lulus, analisis bersih, 19 PNG sintetis lokal. |
| 2027-01-01 | Putaran 4: perjelas pencapaian, rentang minggu, kalender, formulir dan tampilan kosong di `lib/screens`. Regresi 0/1/5 target dan minggu lintas tahun di `test/visual_review_test.dart`. 105 tes lulus, 19 PNG lokal. |
| 2027-01-02 | Putaran 5: ringkas Pencapaian nol, perjelas rincian Riwayat, stok dan formulir di `lib/screens`. Uji status campuran, kontras dan posisi Dosis/Satuan di `test/visual_review_test.dart`. 106 tes lulus, 19 PNG lokal. |
| 2027-01-02 | Migrasi Built-in Kotlin di `android/gradle.properties`, `android/settings.gradle.kts`, `android/app/build.gradle.kts`. APK debug dan AAB release berhasil, analisis bersih, 106 tes lulus. |
| 2027-01-02 | Daftar email dan Google tanpa centang. Pemberitahuan dan tautan kebijakan tetap tampil, persetujuan dicatat saat akun dibuat (`register_page.dart`, `google_auth_test.dart`, `visual_review_test.dart`). |
| 2027-01-02 | Form daftar satu layar dengan label di dalam kolom. Tinggi efektif di bawah 720 dp memakai tata letak ringkas tanpa logo. Halaman bisa digeser jika konten melebihi ruang, misalnya saat keyboard terbuka (`register_page.dart`, `visual_review_test.dart`). |
| 2027-01-02 | Hentikan pengiriman email verifikasi saat pendaftaran di `lib/services/auth_service.dart`. Verifikasi ulang untuk hapus akun tetap wajib. |
