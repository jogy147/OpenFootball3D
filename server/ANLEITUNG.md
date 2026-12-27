# Vermittlungsserver für OpenFootball3D auf Debian 12

Er bringt zwei Spieler übers Internet zusammen. Nur dieser eine Rechner braucht eine Freigabe
am Router, die Spieler selbst müssen nichts einstellen. Er braucht nur Python 3 und kaum Leistung.

## 1. Auf den Server kopieren

Auf dem Laptop (BENUTZER und Adresse anpassen):

    scp openfootball3d-server_1.0.0_all.deb BENUTZER@192.168.178.63:/tmp/

## 2. Installieren

Auf dem Server:

    sudo apt install /tmp/openfootball3d-server_1.0.0_all.deb

Der Dienst startet sofort und auch nach jedem Neustart. Er läuft ohne Rechte in einem abgeschotteten Bereich.

    systemctl status openfootball3d-server       # läuft er?
    journalctl -u openfootball3d-server -f       # mitlesen

Ein anderer Port lässt sich in `/etc/default/openfootball3d-server` eintragen, danach
`sudo systemctl restart openfootball3d-server`. Im Spiel steht die Adresse dann mit Port: `name:12345`.
Falls eine Firewall (ufw) aktiv ist:  `sudo ufw allow 24560/udp`

Ohne Paket geht es auch: Ordner `server` kopieren und dort `sudo bash installieren.sh` starten.

## 3. Im Heimnetz prüfen

Auf dem Server:  `openfootball3d-server-pruefen 127.0.0.1`

Auf dem Laptop:  `python3 pruefen.py 192.168.178.63`

Beide Male muss „ALLES GUT“ erscheinen.

## 4. Router freigeben (Beispiel FRITZ!Box)

- Internet → Freigaben → Portfreigaben → Gerät für Freigaben hinzufügen
- Gerät: der Debian-Rechner, Neue Freigabe → Portfreigabe → Andere Anwendung
- Protokoll **UDP**, Port an Gerät **24560** bis **24560**, Port extern gewünscht **24560**

Damit die Adresse gleich bleibt: Internet → MyFRITZ!-Konto (oder ein DynDNS-Dienst). Der Name sieht so aus:
`xxxxxxxx.myfritz.net`

## 5. Von außen prüfen

Den Laptop kurz mit dem Handy-Hotspot verbinden:

    python3 pruefen.py xxxxxxxx.myfritz.net

Kommt hier keine Antwort, obwohl Schritt 3 klappt, hat der Internetanschluss vermutlich keine eigene
IPv4-Adresse (DS-Lite, oft bei Kabel und Glasfaser). In der FRITZ!Box steht das unter
Internet → Online-Monitor. Dann hilft eine echte IPv4-Adresse vom Anbieter oder ein kleiner gemieteter Server;
die Schritte 1 und 2 sind dort gleich.

## 6. Im Spiel eintragen

Hauptmenü → Zu zweit übers Netz → Feld für den Vermittlungsserver: den Namen aus Schritt 4 eintragen.
Beide Spieler brauchen denselben Eintrag. Er bleibt gespeichert.

## Entfernen

    sudo apt purge openfootball3d-server
