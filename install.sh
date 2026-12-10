#!/bin/zsh
# Builds Touch Bar Ticker, puts it in ~/Applications and opens it. Needs no admin password.
set -euo pipefail
cd "$(dirname "$0")"

if [[ "$(sw_vers -productVersion | cut -d. -f1)" -lt 13 ]]; then
  echo "This app needs macOS 13 or later."; exit 1
fi
if ! xcode-select -p >/dev/null 2>&1; then
  echo "Apple's Command Line Tools are missing. Run this, finish the installer, then try again:"
  echo "  xcode-select --install"
  exit 1
fi

./build.sh
pkill -x TouchBarTicker || true
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/Touch Bar Ticker.app"
cp -R "build/Touch Bar Ticker.app" "$HOME/Applications/"
open "$HOME/Applications/Touch Bar Ticker.app"
echo "Installed in ~/Applications. Enter your name in the window that opens."
