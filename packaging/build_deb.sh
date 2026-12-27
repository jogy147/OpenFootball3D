#!/usr/bin/env bash
# ==============================================================================
# OpenFootball3D - Reproducible Debian Package (.deb) Builder (amd64)
# Target OS: Kubuntu 24.04 / 26.04 LTS & Debian/Ubuntu derivatives (x86_64)
# Engine: Godot Engine (tested with 4.7.2, Compatibility / OpenGL 3 Renderer)
# ==============================================================================
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_NAME="openfootball3d"
# Without an argument the version comes from project.godot
PKG_VERSION="${1:-$(sed -n 's/^config\/version="\([^"]*\)"/\1/p' "${PROJECT_ROOT}/project.godot")-1}"
ARCH="amd64"
DEB_FILENAME="${PKG_NAME}_${PKG_VERSION}_${ARCH}.deb"

GODOT_BIN="${GODOT_BIN:-$HOME/.local/bin/godot4}"
BUILD_DIR="${PROJECT_ROOT}/build/linux"
STAGE_DIR="${PROJECT_ROOT}/build/deb_stage/${PKG_NAME}_${PKG_VERSION}_${ARCH}"
DIST_DIR="${PROJECT_ROOT}/dist"

echo "=== [1/6] Checking Godot Engine & Export Templates ==="
if [ ! -x "$GODOT_BIN" ]; then
    echo "ERROR: Godot binary not found at $GODOT_BIN" >&2
    exit 1
fi
GODOT_VERSION="$("$GODOT_BIN" --version | cut -d. -f1-3 | sed 's/\.stable$//')"
echo "Godot ${GODOT_VERSION}"

TPL_FILE="$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.stable/linux_release.x86_64"
if [ ! -f "$TPL_FILE" ]; then
    echo "ERROR: Linux release export template missing at $TPL_FILE" >&2
    exit 1
fi

echo "=== [2/6] Exporting Standalone Release Build (Embedded PCK, GL Compatibility) ==="
rm -rf "$BUILD_DIR" "$STAGE_DIR"
mkdir -p "$BUILD_DIR" "$DIST_DIR"

"$GODOT_BIN" --headless --path "$PROJECT_ROOT" --export-release "Linux/X11" "${BUILD_DIR}/openfootball3d.x86_64"

if [ ! -f "${BUILD_DIR}/openfootball3d.x86_64" ]; then
    echo "ERROR: Export failed, binary not created." >&2
    exit 1
fi
chmod 0755 "${BUILD_DIR}/openfootball3d.x86_64"

echo "=== [3/6] Staging Debian Package Filesystem Hierarchy ==="
mkdir -p \
    "${STAGE_DIR}/DEBIAN" \
    "${STAGE_DIR}/usr/bin" \
    "${STAGE_DIR}/usr/lib/${PKG_NAME}" \
    "${STAGE_DIR}/usr/share/applications" \
    "${STAGE_DIR}/usr/share/icons/hicolor/scalable/apps" \
    "${STAGE_DIR}/usr/share/icons/hicolor/128x128/apps" \
    "${STAGE_DIR}/usr/share/pixmaps" \
    "${STAGE_DIR}/usr/share/doc/${PKG_NAME}"

# Copy Release Binary (with embedded PCK)
install -m 0755 "${BUILD_DIR}/openfootball3d.x86_64" "${STAGE_DIR}/usr/lib/${PKG_NAME}/openfootball3d.x86_64"

# Copy Launcher Wrapper Script
install -m 0755 "${PROJECT_ROOT}/packaging/openfootball3d-launcher.sh" "${STAGE_DIR}/usr/bin/${PKG_NAME}"

# Copy Desktop Entry (KDE / FreeDesktop compliant)
install -m 0644 "${PROJECT_ROOT}/packaging/openfootball3d.desktop" "${STAGE_DIR}/usr/share/applications/${PKG_NAME}.desktop"

# Copy Icons (SVG + 128x128 PNG)
install -m 0644 "${PROJECT_ROOT}/icon.svg" "${STAGE_DIR}/usr/share/icons/hicolor/scalable/apps/${PKG_NAME}.svg"
if command -v rsvg-convert >/dev/null 2>&1; then
    rsvg-convert -w 128 -h 128 "${PROJECT_ROOT}/icon.svg" -o "${STAGE_DIR}/usr/share/icons/hicolor/128x128/apps/${PKG_NAME}.png"
    chmod 0644 "${STAGE_DIR}/usr/share/icons/hicolor/128x128/apps/${PKG_NAME}.png"
    install -m 0644 "${STAGE_DIR}/usr/share/icons/hicolor/128x128/apps/${PKG_NAME}.png" "${STAGE_DIR}/usr/share/pixmaps/${PKG_NAME}.png"
fi

# Copy Copyright, Changelog & Documentation
install -m 0644 "${PROJECT_ROOT}/packaging/copyright" "${STAGE_DIR}/usr/share/doc/${PKG_NAME}/copyright"
gzip -9 -n -c "${PROJECT_ROOT}/packaging/changelog.Debian" > "${STAGE_DIR}/usr/share/doc/${PKG_NAME}/changelog.Debian.gz"
chmod 0644 "${STAGE_DIR}/usr/share/doc/${PKG_NAME}/changelog.Debian.gz"
install -m 0644 "${PROJECT_ROOT}/README.md" "${STAGE_DIR}/usr/share/doc/${PKG_NAME}/README.md"
install -m 0644 "${PROJECT_ROOT}/PROGRESS.md" "${STAGE_DIR}/usr/share/doc/${PKG_NAME}/PROGRESS.md"

echo "=== [4/6] Generating Debian Control & Checksum Metadata ==="
INSTALLED_SIZE=$(du -sk "${STAGE_DIR}/usr" | cut -f1)

cat > "${STAGE_DIR}/DEBIAN/control" <<EOF
Package: ${PKG_NAME}
Version: ${PKG_VERSION}
Section: games
Priority: optional
Architecture: ${ARCH}
Installed-Size: ${INSTALLED_SIZE}
Depends: libc6 (>= 2.34), libgl1, libx11-6, libxcursor1, libxi6, libxinerama1, libxrandr2, libxrender1, libasound2t64 | libasound2, libpulse0, libfreetype6, zlib1g
Recommends: mesa-utils
Maintainer: OpenFootball3D Project <noreply@github.com>
Homepage: https://github.com/jogy147/OpenFootball3D
Description: Autonomous 3D Football Simulation with Career Mode
 OpenFootball3D (Version ${PKG_VERSION%-*}) is a standalone 3D football (soccer) game
 featuring 11v11 matches, set-piece state machines (throw-in, corner,
 goal kick, kick-off), player switching, and an integrated Career Mode
 with league standings, transfers, lineup editing, and savegames.
 .
 Built with Godot Engine ${GODOT_VERSION} using the OpenGL 3 Compatibility Renderer
 for smooth performance on integrated Intel and AMD laptop GPUs under
 Kubuntu 24.04 / 26.04 (amd64).
EOF

# Generate md5sums for package verification
(
    cd "${STAGE_DIR}"
    find usr -type f -exec md5sum {} + > DEBIAN/md5sums
)

# Normalize permissions (directories 0755, control files 0644)
find "${STAGE_DIR}" -type d -exec chmod 0755 {} +
chmod 0644 "${STAGE_DIR}/DEBIAN/control" "${STAGE_DIR}/DEBIAN/md5sums"

echo "=== [5/6] Building .deb Package with root-owner-group ==="
DEB_PATH="${DIST_DIR}/${DEB_FILENAME}"
dpkg-deb --root-owner-group --build -Zxz "${STAGE_DIR}" "${DEB_PATH}"

echo "=== [6/6] Computing SHA256 Checksum ==="
(
    cd "${DIST_DIR}"
    sha256sum "${DEB_FILENAME}" > "${DEB_FILENAME}.sha256"
    cat "${DEB_FILENAME}.sha256"
)

ls -lh "${DEB_PATH}" "${DEB_PATH}.sha256"
echo "=== Package successfully created at: ${DEB_PATH} ==="
