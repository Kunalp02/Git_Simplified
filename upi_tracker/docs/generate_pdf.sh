#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HTML="$SCRIPT_DIR/UPI_Tracker_Documentation.html"
PDF="$SCRIPT_DIR/UPI_Tracker_Documentation.pdf"

if command -v google-chrome >/dev/null 2>&1; then
  CHROME=google-chrome
elif command -v chromium >/dev/null 2>&1; then
  CHROME=chromium
elif command -v chromium-browser >/dev/null 2>&1; then
  CHROME=chromium-browser
else
  echo "Chrome/Chromium not found. Open $HTML in a browser and print to PDF."
  exit 1
fi

"$CHROME" --headless=new --disable-gpu --no-sandbox --disable-software-rasterizer \
  --no-pdf-header-footer --virtual-time-budget=10000 \
  --print-to-pdf="$PDF" "file://$HTML"

echo "Generated: $PDF"
