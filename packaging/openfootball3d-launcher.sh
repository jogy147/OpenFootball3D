#!/bin/sh
# OpenFootball3D Launcher for Debian/Ubuntu/Kubuntu (amd64)
# Ensures user data and savegames are stored in ~/.local/share/OpenFootball3D
set -e

USER_DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/OpenFootball3D"
mkdir -p "$USER_DATA_DIR"

exec /usr/lib/openfootball3d/openfootball3d.x86_64 --rendering-driver opengl3 "$@"
