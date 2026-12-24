#!/bin/sh
# Builds edgepad, installs it and its settings window to ~/.local and installs the device rule, which asks
# for your password. Skip the rule, for an update, with: ./install.sh update
set -eu
cd "$(dirname "$0")"
PATH="$HOME/.blood/bin:$PATH" blood build edgepad.main -o build/edgepad
data="${XDG_DATA_HOME:-$HOME/.local/share}"
install -D -m 755 build/edgepad "$HOME/.local/bin/edgepad"
install -D -m 644 -t "$data/edgepad/settings" settings/Settings.qml settings/shell.qml
install -D -m 644 -t "$data/applications" install/edgepad.desktop
install -D -m 644 -t "$data/icons/hicolor/scalable/apps" install/edgepad.svg
[ "${1:-}" = update ] || sudo sh install/system.sh
"$HOME/.local/bin/edgepad" check
"$HOME/.local/bin/edgepad" restart
