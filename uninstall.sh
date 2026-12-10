#!/bin/zsh
# Quits Touch Bar Ticker and removes the app and its saved settings.
pkill -x TouchBarTicker
rm -rf "$HOME/Applications/Touch Bar Ticker.app"
defaults delete io.github.daniyalimam5.touchbar-ticker 2>/dev/null
echo "Touch Bar Ticker is removed."
