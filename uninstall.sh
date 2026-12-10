#!/bin/zsh
# Quits CustomBar and removes the app and its saved settings.
pkill -x CustomBar
rm -rf "$HOME/Applications/CustomBar.app"
defaults delete io.github.daniyalimam5.custombar 2>/dev/null
echo "CustomBar is removed."
