#!/bin/bash
# Richtet den Vermittlungsserver als Dienst ein (Debian/Ubuntu mit systemd).
# Aufruf auf dem Server:  sudo bash installieren.sh
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "Bitte mit sudo starten:  sudo bash installieren.sh"; exit 1; }
command -v python3 >/dev/null || { echo "python3 fehlt:  sudo apt install python3"; exit 1; }
ordner="$(dirname "$(readlink -f "$0")")"
install -D -m 0755 "$ordner/vermittlung.py" /usr/local/lib/openfootball3d/vermittlung.py
cat > /etc/systemd/system/openfootball3d-vermittlung.service <<'U'
[Unit]
Description=OpenFootball3D Vermittlungsserver
After=network-online.target
Wants=network-online.target

[Service]
ExecStart=/usr/bin/python3 /usr/local/lib/openfootball3d/vermittlung.py 24560
Restart=on-failure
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
U
systemctl daemon-reload
systemctl enable openfootball3d-vermittlung.service
systemctl restart openfootball3d-vermittlung.service
sleep 1
systemctl --no-pager --lines=3 status openfootball3d-vermittlung.service
echo "Fertig. Jetzt noch UDP-Port 24560 am Router auf diesen Rechner freigeben."
