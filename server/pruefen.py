#!/usr/bin/env python3
"""Prüft, ob ein Vermittlungsserver für OpenFootball3D erreichbar ist.

Aufruf:  python3 pruefen.py 192.168.178.63          (im Heimnetz)
         python3 pruefen.py meine-adresse.myfritz.net  (von außen, z. B. über den Handy-Hotspot)
"""
import random
import secrets
import socket
import sys
import time

MAGIC = b"OF3D1 "


def ask(sock, text, target):
    for _ in range(4):
        sock.sendto(MAGIC + text.encode(), target)
        try:
            words = sock.recv(200).decode("ascii", "replace").split()
            return words[1] if len(words) == 3 else "?"
        except (socket.timeout, ConnectionError):
            pass
    return ""


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    name, _, port = sys.argv[1].partition(":")
    port = int(port or 24560)
    try:
        address = socket.gethostbyname(name)
    except OSError:
        sys.exit(f"FEHLER: Der Name {name} wurde nicht gefunden.")
    target = (address, port)
    print(f"Prüfe {name} ({address}), UDP-Port {port} ...")
    code = "".join(random.choice("ABCDEFGHJKLMNPQRSTUVWXYZ23456789") for _ in range(6))
    token = secrets.token_hex(16)
    host, guest = (socket.socket(socket.AF_INET, socket.SOCK_DGRAM) for _ in range(2))
    host.settimeout(1.0)
    guest.settimeout(1.0)
    if ask(host, f"HOST {code} {token}", target) != "OK":
        sys.exit("FEHLER: Keine Antwort. Läuft der Dienst? Ist UDP-Port %d freigegeben?" % port)
    print("  Raum eröffnen:   gut")
    host.sendto(MAGIC + f"BIND {code} {token}".encode(), target)
    time.sleep(0.3)
    if ask(guest, f"JOIN {code}", target) != "OK":
        sys.exit("FEHLER: Der zweite Spieler kommt nicht in den Raum.")
    print("  Raum betreten:   gut")
    guest.sendto(MAGIC + f"GUEST {code}".encode(), target)
    time.sleep(0.3)
    times = []
    for i in range(20):
        start = time.monotonic()
        guest.sendto(b"hin%d" % i, target)
        try:
            host.sendto(host.recv(200), target)
            guest.recv(200)
            times.append((time.monotonic() - start) * 500)
        except (socket.timeout, ConnectionError):
            pass
    host.sendto(MAGIC + f"CLOSE {code} {token}".encode(), target)
    if not times:
        sys.exit("FEHLER: Spielpakete kommen nicht durch.")
    print(f"  Spielpakete:     {len(times)} von 20, im Mittel {sum(times) / len(times):.0f} ms je Weg")
    print("ALLES GUT. Diese Adresse kannst du im Spiel eintragen.")


if __name__ == "__main__":
    main()
