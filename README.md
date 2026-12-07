# Workout X

**Workout X** adalah aplikasi workout berbasis Flutter untuk latihan tanpa alat. Aplikasi ini memakai kamera dan MediaPipe untuk melacak pose serta menghitung repetisi atau durasi latihan, lalu menyimpan sesi dan progres ke Supabase.

<div align="center">

![Flutter](https://img.shields.io/badge/Flutter-3.9.2-02569B?style=for-the-badge&logo=flutter)
![Supabase](https://img.shields.io/badge/Supabase-3ECF8E?style=for-the-badge&logo=supabase&logoColor=white)
![MediaPipe](https://img.shields.io/badge/MediaPipe-Pose%20Landmarker-0097A7?style=for-the-badge&logo=google&logoColor=white)

[Fitur](#fitur) · [Teknologi](#teknologi) · [Persiapan](#persiapan) · [Menjalankan-aplikasi](#menjalankan-aplikasi) · [Database](#database-supabase)

</div>

## Fitur

- **Workout dengan kamera:** pelacakan pose di perangkat untuk Push-Up, Knee Push-Up, Pull-Up, Sit Up, Squat, Plank, Jumping Jack, Glute Bridge, Split Squat, dan Standing Knee Raise.
- **Hitung repetisi dan durasi:** gerakan repetisi dihitung berdasarkan fase gerakan; Plank mencatat waktu tahan. Sesi memiliki instruksi, kalibrasi gerakan bila tersedia, hitung mundur, ringkasan, dan penyimpanan ke riwayat.
- **Pull-Up untuk pemula:** kamera portrait dan ambang gerakan yang menyesuaikan posisi gantung membantu menghitung tarikan yang lebih pendek. Ayunan tubuh tetap ditampilkan sebagai masukan postur.
- **Umpan balik latihan:** overlay pose, panduan postur, dan voice coach yang dapat dibisukan.
- **Program dan katalog latihan:** pilih program Full Body Burn, Core Strength, atau Upper Body Power; cari dan saring gerakan berdasarkan fokus.
- **Beranda dan target:** pantau target push-up harian dan ringkasan workout.
- **Progress:** riwayat sesi, grafik aktivitas, progres berat badan, target kebugaran, dan kalkulator BMI dewasa.
- **Challenge:** bergabung dengan challenge push-up, plank, atau squat dan melihat leaderboard peserta.
- **Akun:** registrasi dan login email/password, pemulihan kata sandi, profil dengan username dan avatar, serta penghapusan akun.
- **Pengingat dan notifikasi:** pengingat workout harian terjadwal dan inbox notifikasi di aplikasi.
- **Tema:** pilihan tampilan gelap dan terang.

## Teknologi

- Flutter dan Dart (`sdk: ^3.9.2`)
- Supabase Auth, PostgreSQL, Storage, Row Level Security, dan Realtime
- MediaPipe Pose Landmarker untuk pemrosesan pose di perangkat
- Camera, Flutter Local Notifications, Flutter TTS, Provider, dan FL Chart

## Persiapan

- Flutter SDK yang mendukung Dart 3.9.2 atau lebih baru
- Android Studio atau VS Code dengan Flutter plugin
- Proyek Supabase dengan autentikasi email/password aktif
- Perangkat Android dengan kamera; runtime MediaPipe diunduh saat build pertama sehingga koneksi internet diperlukan

## Menjalankan aplikasi

1. Clone repository dan masuk ke folder proyek:

   ```bash
   git clone https://github.com/haafiidzzz/Workout-Tracker-APP.git
   cd Workout-Tracker-APP
   ```

2. Pasang dependency Flutter:

   ```bash
   flutter pub get
   ```

3. Siapkan database Supabase mengikuti bagian [Database Supabase](#database-supabase).

4. Jalankan aplikasi pada perangkat atau emulator:

   ```bash
   flutter run
   ```

5. Untuk membuat APK release:

   ```bash
   flutter build apk --release
   ```

## Database Supabase

Di Supabase Dashboard, buka **SQL Editor** dan jalankan [`supabase/schema.sql`](supabase/schema.sql). Skema ini menyiapkan profil, sesi workout, metrik tubuh, log berat badan, challenge, kebijakan RLS, bucket avatar privat, serta fungsi database yang digunakan aplikasi.

Aktifkan **email/password** pada **Authentication → Providers**. Tambahkan URI redirect reset kata sandi `com.example.pushup://reset-password` ke **Authentication → URL Configuration → Redirect URLs**.

Jika proyek database sudah menggunakan skema sebelumnya, jalankan migrasi SQL di [`supabase/migrations`](supabase/migrations) sesuai urutan timestamp. Jangan masukkan Supabase `service_role` key ke aplikasi atau commit key tersebut ke repository.

### Migrasi data Firebase lama (opsional)

Akun Firebase tidak memindahkan password ke Supabase. Pengguna perlu mendaftar dan mengonfirmasi akun Supabase dengan email yang sama sebelum data workout lama dapat dicocokkan. Untuk migrasi, pasang dependency dari `tools/requirements-migrate.txt`, atur `FIREBASE_SERVICE_ACCOUNT`, `FIREBASE_PROJECT_ID`, `SUPABASE_URL`, dan `SUPABASE_SERVICE_ROLE_KEY` sebagai environment variable lokal, kemudian jalankan dry run:

```bash
python tools/migrate_firebase_data.py
```

Tambahkan `--apply` untuk mengimpor data. Simpan file service account dan `service_role` key secara privat; jangan commit keduanya.

## Struktur proyek

```text
lib/
├── main.dart                     # Inisialisasi aplikasi
├── auth_gate.dart                # Alur autentikasi dan onboarding
├── screens/                      # Home, workout, progress, profile, dan layar akun
├── services/
│   ├── app_database.dart         # Akses Supabase dan data workout
│   ├── challenge_service.dart    # Definisi challenge
│   ├── workout_reminder_service.dart
│   └── pose/                     # Estimator, tracker, geometri kamera, dan filter
├── utils/                        # Tema, rencana latihan, ringkasan, dan pose overlay
└── supabase_config.dart          # Konfigurasi koneksi Supabase

assets/
├── models/                       # Model Pose Landmarker
└── exapp/media/                  # Media katalog workout

supabase/
├── schema.sql
└── migrations/
```

## Demo

[▶️ Tonton demo Workout X](https://github.com/haafiidzzz/Workout-APP-Mopbprog/blob/main/workout.mp4)

## Laporan Akhir

[📄 Lihat Laporan Akhir Workout X (PDF)](https://github.com/haafiidzzz/Workout-APP-Mopbprog/blob/main/WorkoutX_Laporan%2520Akhir_MobProg.pdf)

## Lisensi

Proyek ini menggunakan lisensi MIT. Lihat [`LICENSE`](LICENSE).
