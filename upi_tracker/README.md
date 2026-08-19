# UPI Tracker

Automatically track daily UPI spending from bank SMS and payment app notifications on Android.

**Current version:** 1.2.2+9

## Documentation

Full project documentation (architecture, build story, parsing, dedupe, permissions, troubleshooting):

- **PDF:** [docs/UPI_Tracker_Documentation.pdf](docs/UPI_Tracker_Documentation.pdf)
- **HTML:** [docs/UPI_Tracker_Documentation.html](docs/UPI_Tracker_Documentation.html)

Regenerate PDF after editing HTML:

```bash
./docs/generate_pdf.sh
```

## Releases

Download APK from [GitHub Releases](https://github.com/Kunalp02/Git_Simplified/releases) (`upi-tracker-v*` tags).

## Quick start (developers)

```bash
flutter pub get
flutter run
flutter test
flutter build apk --release
```

## Permissions (device)

1. Notification access (GPay, PhonePe, Paytm) — recommended
2. SMS permission (bank debit SMS)
3. Battery unrestricted (optional, for background SMS on some phones)

After install: open **Settings** → **Sync now** once.
