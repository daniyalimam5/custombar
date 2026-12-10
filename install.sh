#!/bin/zsh
# Builds CustomBar, puts it in ~/Applications and opens it. Needs no admin password.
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
pkill -x CustomBar || true
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/CustomBar.app"
mv "build/CustomBar.app" "$HOME/Applications/"   # moved, so there is only ever one copy
rm -rf build
open "$HOME/Applications/CustomBar.app"
echo "Installed in ~/Applications. Look at your Touch Bar, then make it yours in the window that opens."
