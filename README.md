# 📱 PsyFi App — Flutter Frontend

> Cross-platform Flutter application for PsyFi — an AI-powered CBT therapy companion supporting text chat, real-time voice sessions, and live video therapy with facial emotion detection.

**Final Year Project — FAST-NU Karachi, 2024–25**
**Team:** Aazar Arnold Khokhar · Rao Abdul Hadi · Rohit Kumar
**Supervisor:** Dr. Nouman Durrani

---

## ✨ Features

- 💬 **Text Chat** — CBT-guided conversation with adaptive empathy and session history
- 🎙️ **Voice Session** — Real-time voice recording → transcription → AI response → audio playback
- 📹 **Video Session** — Live camera feed with facial emotion detection every 4 seconds
- 📊 **Mood Tracker** — Auto-logged per session with daily manual entry and trend analysis
- 📈 **Progress Reports** — Weekly AI-generated summaries of emotional patterns
- 🆘 **Crisis Resources** — Instant access to helplines (Pakistan, UK, US, International)
- 🌙 **Dark Mode** — Persistent theme preference via SharedPreferences
- 🔐 **Firebase Auth** — Email/password authentication with secure session management

---

## 🛠️ Tech Stack

| Component | Technology |
|-----------|-----------|
| Framework | Flutter 3.x |
| State Management | Provider |
| Backend Communication | HTTP (Dio) + WebSocket |
| Authentication | Firebase Auth |
| Database | Cloud Firestore |
| Push Notifications | Firebase Messaging |
| Audio Recording | record package |
| Audio Playback | just_audio |
| Camera | camera package |
| Local Storage | SharedPreferences + flutter_secure_storage |
| Charts | fl_chart |

---

## ⚙️ Setup & Installation

### Prerequisites
- Flutter SDK 3.x
- Dart 3.x
- Firebase project (same as backend)
- PsyFi backend running locally or on a server

### 1. Clone the repository
```bash
git clone https://github.com/YOUR_USERNAME/psyfi-app.git
cd psyfi-app
```

### 2. Install dependencies
```bash
flutter pub get
```

### 3. Configure Firebase
- Download `google-services.json` (Android) from Firebase Console
- Place it in `android/app/`
- Run FlutterFire CLI to generate `firebase_options.dart`:
```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

### 4. Set backend URL
In `lib/services/api_service.dart`, update the default URL to your backend:
```dart
static String baseUrl = 'http://YOUR_LAPTOP_IP:8000';
static String wsBaseUrl = 'ws://YOUR_LAPTOP_IP:8000';
```

Or update it at runtime from the Profile screen → Backend URL.

### 5. Run the app

**Android/iOS (recommended):**
```bash
flutter run
```

**Chrome (web):**
```bash
flutter run -d chrome --web-browser-flag "--disable-web-security" --web-browser-flag "--user-data-dir=/tmp/chrome-dev"
```

---

## 📁 Project Structure

```
lib/
├── main.dart                    # App entry point, providers setup
├── firebase_options.dart        # Firebase config (generate with FlutterFire CLI)
│
├── providers/
│   ├── auth_provider.dart       # Firebase authentication state
│   ├── chat_provider.dart       # Chat session management
│   ├── mood_provider.dart       # Mood tracking state
│   └── theme_provider.dart      # Dark/light mode persistence
│
├── screens/
│   ├── splash_screen.dart       # Loading + auth check
│   ├── home_screen.dart         # Main navigation shell
│   ├── chat_screen.dart         # Text CBT chat
│   ├── video_voice_screen.dart  # Voice + video session
│   ├── mood_screen.dart         # Mood logging + history
│   ├── progress_screen.dart     # Weekly reports + charts
│   ├── profile_screen.dart      # Settings + preferences
│   └── auth/
│       ├── login_screen.dart
│       └── register_screen.dart
│
├── services/
│   └── api_service.dart         # HTTP + WebSocket communication
│
└── utils/
    └── theme.dart               # Light/dark theme definitions
```

---

## 📡 Backend Communication

The app communicates with the PsyFi backend via:

**HTTP REST** — for text chat, mood logging, progress reports, history
```
POST http://backend/chat
GET  http://backend/mood/{user_id}
POST http://backend/progress/{user_id}/generate
```

**WebSocket Binary** — for real-time voice/video sessions
```
ws://backend/ws/voice   ← binary PCM audio + JSON responses
ws://backend/video      ← binary audio + JSON camera frames
```

---

## 📸 Screenshots

> *(Add screenshots of Home, Chat, Voice, Video, Mood, Progress screens here)*

---

## 🔧 Build APK

```bash
flutter build apk --debug
# Output: build/app/outputs/flutter-apk/app-debug.apk
```

For release:
```bash
flutter build apk --release
```

---

## ⚠️ Known Limitations

- Voice/video sessions require the PsyFi backend running on the same network
- Web platform has limited audio/camera support due to browser security policies
- Dark mode applies to app UI only — video session screen uses fixed gradient

---

## ⚠️ Disclaimer

PsyFi is a research project and self-help tool. It is **not a substitute for professional mental health care**. If you are in crisis, please call emergency services or contact a mental health professional immediately.

---

## 📄 License

MIT License — see [LICENSE](LICENSE) for details.