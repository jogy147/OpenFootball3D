#!/usr/bin/env python3
"""Vermittlungsserver für OpenFootball3D (nur Python 3, keine weiteren Pakete).

Der Gastgeber meldet einen Code an, der Gast nennt ihn. Danach reicht der Server die
Spielpakete zwischen genau diesen beiden weiter. Beide bauen nur ausgehende Verbindungen
auf, deshalb muss kein Spieler etwas am Router einstellen.

Start:  python3 vermittlung.py [Port]      (Standard: UDP 24560)
"""
import asyncio
import re
import signal
import sys
import time

MAGIC = b"OF3D1 "
CODE = re.compile(r"^[A-Z2-9]{6}$")
TOKEN = re.compile(r"^[0-9a-f]{16,64}$")
IDLE_SECONDS = 30          # Raum ohne Lebenszeichen des Gastgebers
GUEST_IDLE_SECONDS = 15
MAX_ROOMS = 300
BYTES_PER_SECOND = 200_000 # Obergrenze je Raum
REQUESTS_PER_MINUTE = 40   # Anfragen je Adresse, gegen das Durchprobieren von Codes


class Room:
    def __init__(self, token):
        self.token = token
        self.host = None
        self.guest = None
        self.host_seen = self.guest_seen = time.monotonic()
        self.budget = BYTES_PER_SECOND
        self.budget_time = time.monotonic()

    def allows(self, size, now):
        self.budget = min(BYTES_PER_SECOND, self.budget + (now - self.budget_time) * BYTES_PER_SECOND)
        self.budget_time = now
        if self.budget < size:
            return False
        self.budget -= size
        return True


class Relay(asyncio.DatagramProtocol):
    def __init__(self):
        self.rooms = {}      # Code -> Room
        self.members = {}    # Adresse -> (Room, ist_gastgeber)
        self.requests = {}   # IP -> [Anzahl, Beginn der Minute]

    def connection_made(self, transport):
        self.transport = transport

    def error_received(self, exc):
        pass                 # Ein Spieler ist weg; der Raum läuft von selbst ab

    def datagram_received(self, data, addr):
        now = time.monotonic()
        if data.startswith(MAGIC):
            self.control(data[len(MAGIC):], addr, now)
            return
        member = self.members.get(addr)
        if member is None:
            return
        room, is_host = member
        if is_host:
            room.host_seen = now
            target = room.guest
        else:
            room.guest_seen = now
            target = room.host
        if target is not None and room.allows(len(data), now):
            self.transport.sendto(data, target)

    def control(self, data, addr, now):
        try:
            words = data[:160].decode("ascii").split()
        except UnicodeDecodeError:
            return
        if len(words) < 2 or not CODE.match(words[1]):
            return
        kind, code = words[0], words[1]
        token = words[2] if len(words) > 2 and TOKEN.match(words[2]) else ""
        room = self.rooms.get(code)
        if kind == "BIND":                    # vom Spielkanal des Gastgebers, alle paar Sekunden
            if room is not None and token and room.token == token:
                room.host_seen = now
                if room.host != addr:
                    self.members.pop(room.host, None)
                    room.host = addr
                    self.members[addr] = (room, True)
            return
        if not self.may_ask(addr[0], now):
            return
        if kind == "HOST" and token:
            if room is None and len(self.rooms) < MAX_ROOMS:
                room = self.rooms[code] = Room(token)
                print(f"Raum eröffnet ({len(self.rooms)} offen)", flush=True)
            self.answer(addr, "OK" if room is not None and room.token == token else "TAKEN", code)
        elif kind == "JOIN":
            self.answer(addr, "NOROOM" if room is None or room.host is None else ("FULL" if room.guest else "OK"), code)
        elif kind == "GUEST":                 # vom Spielkanal des Gastes
            if room is not None and room.host is not None and addr != room.host and room.guest in (None, addr):
                room.guest = addr
                room.guest_seen = now
                self.members[addr] = (room, False)
        elif kind == "CLOSE" and room is not None and token and room.token == token:
            self.remove(code)

    def answer(self, addr, word, code):
        self.transport.sendto(MAGIC + f"{word} {code}".encode(), addr)

    def may_ask(self, ip, now):
        count, since = self.requests.get(ip, (0, now))
        if now - since > 60:
            count, since = 0, now
        self.requests[ip] = (count + 1, since)
        return count < REQUESTS_PER_MINUTE

    def remove(self, code):
        room = self.rooms.pop(code)
        self.members.pop(room.host, None)
        self.members.pop(room.guest, None)

    def clean(self):
        now = time.monotonic()
        for code, room in list(self.rooms.items()):
            if now - room.host_seen > IDLE_SECONDS:
                self.remove(code)
            elif room.guest and now - room.guest_seen > GUEST_IDLE_SECONDS:
                self.members.pop(room.guest, None)
                room.guest = None
        for ip, (_, since) in list(self.requests.items()):
            if now - since > 120:
                del self.requests[ip]


async def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 24560
    loop = asyncio.get_running_loop()
    transport, relay = await loop.create_datagram_endpoint(Relay, local_addr=("0.0.0.0", port))
    print(f"Vermittlungsserver läuft auf UDP-Port {port}", flush=True)
    stop = asyncio.Event()
    for name in ("SIGINT", "SIGTERM"):
        loop.add_signal_handler(getattr(signal, name), stop.set)
    while not stop.is_set():
        try:
            await asyncio.wait_for(stop.wait(), 3)
        except asyncio.TimeoutError:
            relay.clean()
    transport.close()


if __name__ == "__main__":
    asyncio.run(main())
