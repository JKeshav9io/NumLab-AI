# NumLab AI — Flutter Mobile & Web Application

NumLab AI is a high-performance numerical computing, interactive graphing, and AI pedagogical companion built with Flutter and Dart.

---

## 🏛 Architecture Overview

The frontend follows strict **Clean Architecture** powered exclusively by **Pure BLoC (Business Logic Component)** — strictly event-driven (`Bloc<Event, State>`), with no Cubits, Riverpod, or third-party state managers:

```text
lib/
├── app.dart                    # MaterialApp & theme configuration
├── main.dart                   # DI bootstrap & entry point
├── injection_container.dart    # GetIt service locator setup
├── core/
│   ├── constants/              # API endpoints & environment constants
│   ├── error/                  # Domain Failures & Exception mappers
│   ├── network/                # Dio client & interceptors (logging, auth queue)
│   ├── router/                 # Declarative GoRouter routing
│   ├── storage/                # FlutterSecureStorage persistence wrapper
│   └── theme/                  # Design tokens (colors, typography, spacing, themes)
├── features/
│   ├── auth/                   # Authentication (Login, Register, Token Refresh)
│   ├── solvers/                # 27 Numerical Solvers & Interactive Charts
│   ├── explanations/           # AI Pedagogical Explanations
│   ├── history/                # Run history & saved computations
│   ├── reports/                # PDF Report generation & viewing
│   └── profile/                # User profile & preferences
└── shared/
    └── widgets/                # Reusable UI widgets & components
```

---

## 🚀 Getting Started

### Prerequisites
- Flutter SDK `^3.35.3` / Dart SDK `^3.9.2`
- Android Studio / Xcode / VS Code

### Run the App
```bash
# Get dependencies
flutter pub get --enforce-lockfile

# Run analysis
flutter analyze

# Run unit & widget tests
flutter test

# Run on desktop / web / mobile
flutter run
```

### Backend Connectivity & Ports

The backend uses port `3000` in the local example. The Flutter web development
server uses a different port, for example `flutter run -d chrome --web-port=8080`.

| Target | Development API URL |
|---|---|
| Android emulator | `http://10.0.2.2:3000/api/v1` (default) |
| Web, desktop, iOS simulator | `http://localhost:3000/api/v1` (default) |
| Android phone on Wi-Fi | `http://<PC-LAN-IP>:3000/api/v1` |
| Android phone with USB forwarding | `http://127.0.0.1:3000/api/v1` |

Run `flutter devices` to find the device ID. For Wi-Fi, replace `<PC-LAN-IP>`
with the computer's current LAN IPv4 address (`ipconfig` on Windows). Keep both
devices on a network that permits them to reach each other. Wireless debugging
does not forward API traffic.

```bash
flutter run -d DEVICE_ID --dart-define=API_BASE_URL=http://PC_LAN_IP:3000/api/v1
```

To use USB instead, enable USB debugging, authorize the computer, and use the
target serial from `adb devices` for the forwarding command:

```bash
adb -s PHONE_SERIAL reverse tcp:3000 tcp:3000
flutter run -d DEVICE_ID --dart-define=API_BASE_URL=http://127.0.0.1:3000/api/v1
adb -s PHONE_SERIAL reverse --remove tcp:3000 # after testing
```

Alternatively, put the endpoint in a local `.env` and pass
`--dart-define-from-file=.env` explicitly. These values are compiled into the app.
Keep credentials out of them and fully stop and relaunch after changing values.
Debug/profile settings resolve in this order: `API_BASE_URL`, `API_HOST`,
`HOST_IP`, then platform defaults. On Android, setting either physical-device
flag (`IS_PHYSICAL_DEVICE=true` or `PHYSICAL_DEVICE=true`) requires an explicit
endpoint or host.

### Release builds

Set `API_BASE_URL` explicitly to the deployed HTTPS API endpoint ending in
`/api/v1`, without credentials, a query, or a fragment. Android release
disables cleartext traffic.

Gradle reads the upload signing configuration from the ignored
`android/key.properties` fields `storeFile`, `storePassword`, `keyAlias`,
and `keyPassword`, or their `NUMLAB_ANDROID_STORE_FILE`,
`NUMLAB_ANDROID_STORE_PASSWORD`, `NUMLAB_ANDROID_KEY_ALIAS`, and
`NUMLAB_ANDROID_KEY_PASSWORD` environment equivalents. Relative keystore
paths resolve from `android/`. Keep the keystore and credentials out of Git.

Follow the [release and artifact guide](../docs/engineering/RELEASE.md)
for the verified release build and Android signing requirements.

### Local connectivity checks

1. Confirm the backend is listening on port 3000. Its development default
   is `0.0.0.0`, which allows LAN access when routing and firewall rules permit it.
2. For Wi-Fi, open `http://<PC-LAN-IP>:3000/live` from the phone. Recheck the
   address if DHCP has changed it. If the request times out, check guest-network
   isolation, VPN routing and whether the firewall permits the development connection.
3. Check `/ready` (or `/health`) for database readiness. A 503 from that route
   indicates the request reached the backend. An unauthenticated request to
   `/api/v1/users/me` should return 401.
4. For web development served from a LAN address, allow the web origin in
   [the backend CORS settings](../numlab-backend/README.md#api-overview).
