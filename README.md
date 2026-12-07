# 💪 PushX - AI-Powered Workout Counter

<div align="center">

![Flutter](https://img.shields.io/badge/Flutter-3.9.2-02569B?style=for-the-badge&logo=flutter)
![Supabase](https://img.shields.io/badge/Supabase-3ECF8E?style=for-the-badge&logo=supabase&logoColor=white)
![MediaPipe](https://img.shields.io/badge/MediaPipe-0097A7?style=for-the-badge&logo=google&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)

**Smart Push-Up and Pull-Up Counter with Real-Time Pose Detection**

[Features](#-features) • [Demo](#-demo) • [Architecture](#-architecture) • [Installation](#-installation) • [Usage](#-usage)

</div>

---

## 📱 Demo Video

<div align="center">

[![Watch Demo](https://img.youtube.com/vi/TAFmGElkfOU/maxresdefault.jpg)](https://youtube.com/shorts/TAFmGElkfOU)

*Demo simulasi PushX dengan AI real-time pose detection*

**[▶️ Watch on YouTube Shorts](https://youtube.com/shorts/TAFmGElkfOU)**

</div>

---

## ✨ Features

### 🎯 Core Features
- **Real-Time Pose Detection**: Google MediaPipe Pose Landmarker (model *full*) mendeteksi 33 titik tubuh plus koordinat 3D langsung di perangkat
- **Smart Counting Algorithm**: Push-up, pull-up, sit-up, dan squat memakai pelacakan fase pose yang distabilkan; plank menghitung durasi hanya saat postur terdeteksi
- **Pose Calibration**: Mengukur posisi lengan lurus dan tekuk untuk menyesuaikan ambang deteksi dengan gerakan pengguna
- **Workout Preparation**: Setiap gerakan menampilkan instruksi sebelum kamera dibuka dan hitung mundur 10 detik sebelum tracking dimulai
- **Portrait Camera Framing**: Squat dan pull-up menggunakan orientasi portrait dengan rasio preview dan overlay pose yang disesuaikan
- **Voice Feedback**: Text-to-Speech untuk feedback counting secara audio
- **Session Tracking**: Mencatat durasi dan jumlah push-up atau pull-up secara terpisah
- **Additional Workout Tracking**: Deteksi repetisi sit-up dan squat dari kamera (dengan kalibrasi posisi) serta tracking durasi plank berdasarkan pose

### 📊 Analytics & Tracking
- **History Dashboard**: Grafik statistik mingguan dengan FL Chart
- **Challenge Leaderboard**: Ranking berdasarkan periode (Daily/Weekly/Monthly/All Time)
- **Progress Monitoring**: Tracking total push-ups dan pull-ups dengan visualisasi interaktif
- **Personal Progress**: Catat berat, tinggi, target penurunan berat, riwayat berat, dan aktivitas latihan harian/mingguan

### 🔐 Authentication & Security
- **Supabase Auth**: Login/Register dengan email & password
- **Forgot Password**: Reset password melalui email
- **Row Level Security**: Data profil dan workout dilindungi kebijakan RLS

### 🎨 UI/UX
- **Dark/Light Theme**: Toggle theme dengan smooth transition
- **Responsive Design**: Adaptif untuk berbagai ukuran layar
- **Modern UI**: Material Design 3 dengan custom color palette
- **Smooth Animations**: Transisi dan animasi yang halus

---

## 🏗️ Architecture

### **Clean Architecture Pattern**

```
lib/
├── main.dart                 # Entry point & app initialization
├── auth_gate.dart           # Authentication routing
├── supabase_config.dart     # Supabase project configuration
│
├── screens/                 # 📱 UI Layer
│   ├── home_screen.dart         # Dashboard utama
│   ├── login_screen.dart        # Login & register
│   ├── pushup_screen.dart       # Workout catalog & instructions
│   ├── workout_session_screen.dart  # Camera session for all 5 exercises
│   ├── workout_summary_screen.dart  # Summary, save status & retry
│   ├── history_screen.dart      # Statistik & grafik
│   └── challenge_screen.dart    # Leaderboard
│
├── services/                # 🔧 Business Logic Layer
│   ├── app_database.dart         # Supabase Auth & database access
│   ├── voice_coach.dart          # Spoken corrections (flutter_tts)
│   └── pose/
│       ├── pose_estimator.dart   # MediaPipe Pose Landmarker wrapper
│       ├── exercise_tracker.dart # Rules, rep counting, posture cues
│       ├── body_pose.dart        # Library-independent pose model
│       ├── camera_geometry.dart  # Rotation, mirroring, YUV → RGB
│       └── one_euro_filter.dart  # Angle smoothing
│
├── utils/                   # 🛠️ Utility Layer
│   ├── pose_painter.dart        # Canvas untuk skeleton overlay
│   ├── app_colors.dart          # Color palette & theming
│   └── theme_provider.dart      # Theme state management
│
└── assets/                  # 📦 Assets
    ├── logopushup.jpg          # App logo
    └── models/pose_landmarker_full.task  # MediaPipe pose model
```

### **Data Flow**

```
┌─────────────────────────────────────────────────────────────┐
│                        User Interface                        │
│  (Home, Login, PushUp, History, Challenge Screens)         │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│                    Business Logic                            │
│  • MediaPipePoseEstimator → ExerciseTracker → VoiceCoach    │
│  • ThemeProvider (State Management)                          │
│  • Supabase Auth & Postgres Services                        │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────┐
│                     Data Layer                               │
│  • Supabase Auth                                             │
│  • Supabase Postgres (profiles, sessions, progress)         │
│  • MediaPipe Pose Landmarker model (on device)              │
└─────────────────────────────────────────────────────────────┘
```

---

## 🧠 Rep Detection Algorithm

### **Joint-Angle Cycle Detection** (`ExerciseTracker`)

```dart
// Primary joint per exercise: elbow (push-up, pull-up), hip (sit-up),
// knee (squat). Angles come from MediaPipe's 3D world landmarks, so they do
// not depend on camera angle, and are smoothed with a One Euro filter.
// A rep = stable start position -> past the bottom threshold -> back to start.
// Transitions are confirmed across multiple frames. Gaps of more than
// 600 ms in tracking reset the cycle.
// Pull-up adapts to the hanging angle by default and gives swing feedback.
// Optional calibration derives both thresholds from the user's captured range.
```

### **Posture Checks & Voice**
- Push-up / plank: body line shoulder–hip–ankle (sagging vs. piked hips)
- Pull-up: hip swing relative to the shoulders
- Sit-up: knees kept bent · Squat: chest up (torso lean)
- Faults must persist 350 ms to be confirmed (with hysteresis) before the
  same text is shown and spoken; voice has per-cue cooldowns and can be muted

### **Performance**
- ✅ **Live-stream mode**: MediaPipe drops stale frames instead of lagging
- ✅ **Deferred conversion**: YUV → RGB only for frames the model processes
- ✅ **Sticky side selection**: uses the body side facing the camera

---

## 🗄️ Database Schema

### **Supabase Tables**

Run [`supabase/schema.sql`](./supabase/schema.sql) in the Supabase SQL Editor.
It creates `profiles`, `workout_sessions`, `body_metrics`, and `weight_logs`,
including RLS policies and the leaderboard functions. Profiles are visible to
authenticated users for leaderboard display; sessions and body metrics are
restricted to their owner.
The profile setup includes unique usernames, fitness-goal preferences, and a
private `avatars` Storage bucket. Signed-in users can view avatars, while each
user can only upload or change files in their own folder. If the database was
set up earlier, run the updated script again to add these profile fields and
Storage policies.

Firebase accounts do not transfer their passwords to Supabase. Users must
register and confirm a Supabase account with the same email before their
Firebase workout data can be matched and imported. To migrate existing data,
install `tools/requirements-migrate.txt`, set `FIREBASE_SERVICE_ACCOUNT`
(local service-account JSON path), `FIREBASE_PROJECT_ID`, `SUPABASE_URL`, and
`SUPABASE_SERVICE_ROLE_KEY` as local environment variables, then run
`python tools/migrate_firebase_data.py` for a dry run. Add `--apply` to import.
Never commit or share the Firebase service-account file or Supabase
`service_role` key; neither is used by the mobile app.

---

## 🚀 Installation

### **Prerequisites**
- Flutter SDK ^3.9.2
- Dart SDK ^3.0.0
- Android Studio / VS Code
- Supabase project with email/password authentication enabled
- Android device with API 28+ (MediaPipe Tasks requirement)
- Internet on the first build (the MediaPipe build hook downloads its runtime)

### **Setup Steps**

1. **Clone Repository**
```bash
git clone https://github.com/haafiidzzz/Workout-Tracker-APP.git
cd Workout-Tracker-APP
```

2. **Install Dependencies**
```bash
flutter pub get
```

3. **Create the Supabase tables**
- Open Supabase Dashboard → **SQL Editor**
- Paste and run the contents of [`supabase/schema.sql`](./supabase/schema.sql)
- Confirm email/password sign-in is enabled under **Authentication → Providers**
- Add `com.example.pushup://reset-password` under **Authentication → URL Configuration → Redirect URLs**

4. **Run Application**
```bash
flutter run
```

5. **Build APK**
```bash
flutter build apk --release
```

---

## 📦 Dependencies

### **Core**
```yaml
dependencies:
  flutter:
    sdk: flutter

  supabase_flutter: ^2.18.3

  # ML & Camera
  camera: ^0.12.2
  google_mlkit_pose_detection: ^1.0.3
  permission_handler: ^13.0.2

  # Features
  flutter_tts: ^4.2.5              # Text-to-speech
  fl_chart: ^1.3.1                 # Charts
  provider: ^6.1.1                 # State management
  shared_preferences: ^2.5.6       # Local storage
```

---

## 💻 Usage

### **1. Authentication**
```dart
// Auth and database are initialized from SupabaseConfig in main.dart.
```

### **2. Start Push-Up Session**
1. Tap **"Start Push-Up"** di Home Screen
2. Baca instruksi positioning
3. Tap **"Start Camera"**
4. Posisikan body di frame (landscape mode)
5. Mulai push-up → otomatis counting
6. Tap **"Finish"** untuk save session

### **3. View Statistics**
- **History Tab**: Grafik progress 7 hari terakhir
- **Challenge Tab**: Ranking berdasarkan periode
- Filter: Daily / Weekly / Monthly / All Time

---

## 🎨 Theme Customization

```dart
// Toggle Theme
Provider.of<ThemeProvider>(context, listen: false).toggleTheme();

// Custom Colors
class AppColors {
  static const green = Color(0xFF4CAF50);
  static const orange = Color(0xFFFF9800);

  static Color background(BuildContext context) {
    return isDark(context) ? Color(0xFF121212) : Colors.white;
  }
}
```

---

## 🐛 Troubleshooting

### **Camera Permission Denied**
```bash
# Add to AndroidManifest.xml
<uses-permission android:name="android.permission.CAMERA"/>
<uses-permission android:name="android.permission.INTERNET"/>
```

### **Pose model / MediaPipe runtime not found**
```bash
# The model ships in assets/models/; the native runtime is fetched by the
# mediapipe_vision build hook (needs network on the first build).
flutter clean
flutter pub get
flutter build apk
```

### **Supabase table or permission errors**
- Run `supabase/schema.sql` in the Supabase SQL Editor.
- Verify the user is signed in and RLS is enabled on all four tables.
- Do not place a Supabase `service_role` key in the application.

---

## 📊 Performance Metrics

| Metric | Value |
|--------|-------|
| **Detection Latency** | ~100ms (10 FPS) |
| **Accuracy Rate** | ~95% (optimal lighting) |
| **APK Size** | ~50 MB (release) |
| **Min Android Version** | 5.0 (API 21) |
| **Battery Usage** | Moderate (camera + ML) |

---

## 🤝 Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit changes (`git commit -m 'Add AmazingFeature'`)
4. Push to branch (`git push origin feature/AmazingFeature`)
5. Open Pull Request

---

## 📝 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---

## 🙏 Acknowledgments

- [Flutter](https://flutter.dev/) - UI Framework
- [Supabase](https://supabase.com/) - Database & Authentication
- [Google MediaPipe](https://developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker) - Pose Landmarker
- [FL Chart](https://pub.dev/packages/fl_chart) - Charts Library

---

<div align="center">

**Made with ❤️ using Flutter**

⭐ Star this repo if you find it helpful!

</div>
