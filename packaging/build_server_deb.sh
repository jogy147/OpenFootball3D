#!/bin/bash
# Builds the relay server as a Debian package (Debian 12 and newer, any architecture).
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."
version="${1:-1.0.0}"
root="$(mktemp -d)"; trap 'rm -rf "$root"' EXIT
chmod 0755 "$root"
install -D -m 0755 server/vermittlung.py "$root/usr/lib/openfootball3d-server/vermittlung.py"
install -D -m 0755 server/pruefen.py "$root/usr/bin/openfootball3d-server-pruefen"
install -D -m 0644 server/ANLEITUNG.md "$root/usr/share/doc/openfootball3d-server/ANLEITUNG.md"
install -D -m 0644 packaging/copyright "$root/usr/share/doc/openfootball3d-server/copyright"
install -d "$root/lib/systemd/system" "$root/etc/default" "$root/DEBIAN"
cat > "$root/etc/default/openfootball3d-server" <<'F'
# UDP-Port des Vermittlungsservers. Nach einer Änderung:
#   sudo systemctl restart openfootball3d-server
PORT=24560
F
cat > "$root/lib/systemd/system/openfootball3d-server.service" <<'F'
[Unit]
Description=OpenFootball3D Vermittlungsserver
After=network-online.target
Wants=network-online.target

[Service]
Environment=PORT=24560
EnvironmentFile=-/etc/default/openfootball3d-server
ExecStart=/usr/bin/python3 /usr/lib/openfootball3d-server/vermittlung.py ${PORT}
Restart=on-failure
RestartSec=3
DynamicUser=yes
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX
MemoryMax=128M

[Install]
WantedBy=multi-user.target
F
cat > "$root/DEBIAN/control" <<F
Package: openfootball3d-server
Version: $version
Section: games
Priority: optional
Architecture: all
Depends: python3 (>= 3.9)
Maintainer: OpenFootball3D Project <noreply@github.com>
Homepage: https://github.com/jogy147/OpenFootball3D
Description: Vermittlungsserver für OpenFootball3D
 Bringt zwei Spieler übers Internet mit einem sechsstelligen Code zusammen.
 Läuft als Dienst ohne besondere Rechte und braucht nur UDP-Port 24560.
F
echo /etc/default/openfootball3d-server > "$root/DEBIAN/conffiles"
cat > "$root/DEBIAN/postinst" <<'F'
#!/bin/sh
set -e
if [ "$1" = configure ] && [ -d /run/systemd/system ]; then
	# Earlier installation by script uses the same port
	if [ -e /etc/systemd/system/openfootball3d-vermittlung.service ]; then
		systemctl disable --now openfootball3d-vermittlung.service || true
	fi
	systemctl daemon-reload
	systemctl enable openfootball3d-server.service
	systemctl restart openfootball3d-server.service || true
	echo "Der Vermittlungsserver läuft. Prüfen:  openfootball3d-server-pruefen 127.0.0.1"
fi
F
cat > "$root/DEBIAN/prerm" <<'F'
#!/bin/sh
set -e
if [ "$1" = remove ] && [ -d /run/systemd/system ]; then
	systemctl disable --now openfootball3d-server.service || true
fi
F
cat > "$root/DEBIAN/postrm" <<'F'
#!/bin/sh
set -e
if [ -d /run/systemd/system ]; then
	systemctl daemon-reload || true
fi
F
chmod 0755 "$root/DEBIAN/postinst" "$root/DEBIAN/prerm" "$root/DEBIAN/postrm"
mkdir -p dist
dpkg-deb -Zxz --root-owner-group --build "$root" "dist/openfootball3d-server_${version}_all.deb"
