# UPI Tracker

Flutter Android app to track daily UPI spending by reading payment SMS from your phone.

## Features

- Auto-import UPI debit transactions from SMS inbox
- Today / week / month spending dashboard
- Daily and monthly budgets with alerts at 80% and 100%
- Transaction list with search and delete
- Monthly category breakdown
- Manual entry for cash or missed payments

## Install on your phone (no local dev setup needed)

Cloud Agents can build the APK in the remote environment. After a successful build:

```bash
cd upi_tracker
flutter build apk --release
```

The APK is at `upi_tracker/build/app/outputs/flutter-apk/app-release.apk`.

Transfer it to your Android phone and install (enable "Install unknown apps" if prompted).

## First launch

1. Open **Settings** → **Sync SMS now** and grant SMS permission.
2. Tap **Sync SMS** on the dashboard to import recent payment messages.
3. Set your daily and monthly budgets in **Settings**.

## Cloud Agent environment

This repo includes `.cursor/environment.json` with Flutter and Android SDK in the Docker image so future agents can build without reinstalling tools.

## Privacy

- Data stays on your device (SQLite).
- Only payment-related SMS text is parsed; credits and OTP-style messages are skipped.
- No cloud account required for the MVP.

## Stack

- Flutter 3.27
- sqflite, telephony, permission_handler, provider
