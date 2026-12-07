# volty (Flutter)

Frontend web dan Android. Kontrak API: `../../PRD.md` bagian 5, desain: `../../DESIGN.md`.

```
flutter run -d web-server --web-port 3000     # port 3000 sudah ada di CORS_ORIGINS
flutter test
```

Alamat API default `http://localhost:8000`. Ganti saat build:

```
flutter build web --dart-define=API_URL=https://api.contoh.com
flutter run -d <emulator> --dart-define=API_URL=http://10.0.2.2:8000
```

APK release hanya bisa memakai API `https` (cleartext hanya diizinkan di build debug).
