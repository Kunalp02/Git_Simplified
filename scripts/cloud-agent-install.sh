#!/usr/bin/env bash
set -euo pipefail

export FLUTTER_HOME="${FLUTTER_HOME:-/opt/flutter}"
export ANDROID_HOME="${ANDROID_HOME:-/opt/android-sdk}"
export PATH="${FLUTTER_HOME}/bin:${ANDROID_HOME}/cmdline-tools/latest/bin:${ANDROID_HOME}/platform-tools:${PATH}"

if [[ ! -d "${FLUTTER_HOME}/bin" ]]; then
  echo "Flutter SDK not found at ${FLUTTER_HOME}. Using user install fallback."
  export FLUTTER_HOME="${HOME}/flutter-sdk/flutter"
  export ANDROID_HOME="${HOME}/android-sdk"
  export PATH="${FLUTTER_HOME}/bin:${ANDROID_HOME}/cmdline-tools/latest/bin:${ANDROID_HOME}/platform-tools:${PATH}"
fi

cd upi_tracker
flutter pub get
