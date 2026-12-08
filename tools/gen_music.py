#!/usr/bin/env python3
"""Genera la música del juego: loops chiptune (bajo, arpegio, melodía y batería).

Uso:  python3 tools/gen_music.py
Escribe godot/assets/music/<pista>.wav (mono, 16 bits, 22050 Hz) con un bloque `smpl`
que marca el bucle: Godot lo detecta al importar y la pista se repite sin cortes.
Cada pista es una "partitura" pequeña en TRACKS: tempo, escala, acordes y estilo.
"""
import math
import os
import random
import struct

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "godot", "assets", "music")

NOTE = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
SCALES = {"major": [0, 2, 4, 5, 7, 9, 11], "minor": [0, 2, 3, 5, 7, 8, 10], "dorian": [0, 2, 3, 5, 7, 9, 10]}


def midi_hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def osc(kind, p):
    p %= 1.0
    if kind == "square":
        return 1.0 if p < 0.5 else -1.0
    if kind == "pulse":
        return 1.0 if p < 0.25 else -1.0
    if kind == "tri":
        return 4 * abs(p - 0.5) - 1
    if kind == "sine":
        return math.sin(2 * math.pi * p)
    if kind == "saw":
        return 2 * p - 1
    raise ValueError(kind)


class Track:
    def __init__(self, seconds):
        self.n = int(seconds * RATE)
        self.buf = [0.0] * (self.n + RATE * 2)   # cola de las notas que pasan del final

    def note(self, start, dur, hz, kind, vol, attack=0.005, decay=None, vib=0.0, slide=0.0):
        s0 = int(start * RATE)
        n = int(dur * RATE)
        decay = dur if decay is None else decay
        ph = 0.0
        for i in range(n):
            t = i / RATE
            f = hz * (1 + slide * t / dur) * (1 + vib * math.sin(2 * math.pi * 5.5 * t) * min(1, t / 0.15))
            ph += f / RATE
            env = min(1.0, t / attack) * max(0.0, 1 - t / decay) ** 1.5
            # pequeña salida para no chasquear al cortar
            if n - i < 60:
                env *= (n - i) / 60
            self.buf[s0 + i] += osc(kind, ph) * env * vol

    def noise(self, start, dur, vol, lp=0.6, decay_pow=3.0, seed=0):
        rnd = random.Random(seed)
        s0 = int(start * RATE)
        n = int(dur * RATE)
        y = 0.0
        for i in range(n):
            y += lp * (rnd.uniform(-1, 1) - y)
            self.buf[s0 + i] += y * vol * (1 - i / n) ** decay_pow

    def kick(self, start, vol=0.7):
        s0 = int(start * RATE)
        ph = 0.0
        n = int(0.16 * RATE)
        for i in range(n):
            t = i / RATE
            ph += (120 * (1 - t / 0.16) + 45) / RATE
            self.buf[s0 + i] += math.sin(2 * math.pi * ph) * vol * (1 - t / 0.16) ** 2

    def render(self):
        # El bucle: lo que sobra tras el final suena encima del principio
        out = self.buf[:self.n]
        for i in range(self.n, len(self.buf)):
            out[i - self.n] += self.buf[i]
        return out


def chord_tones(root_deg, scale, base):
    """Tríada sobre el grado `root_deg` de la escala (en semitonos desde `base`)."""
    def deg(d):
        return base + scale[d % 7] + 12 * (d // 7)
    return [deg(root_deg), deg(root_deg + 2), deg(root_deg + 4)]


def compose(name, key, mode, bpm, prog, style, bars_per_chord=1, seed=1, lead="square", arp="pulse",
            bass="tri", swing=0.0, drums="basic", vol=1.0):
    rnd = random.Random(seed)
    scale = SCALES[mode]
    base = 48 + NOTE[key]          # do3 + tónica
    beat = 60.0 / bpm
    bar = beat * 4
    bars = len(prog) * bars_per_chord
    tr = Track(bars * bar)

    def t16(b, s):   # tiempo de la semicorchea s del compás b (con swing en las impares)
        return b * bar + (s + (swing if s % 2 else 0.0)) * beat / 4

    # Motivo de la melodía: 2 compases de grados, que se repite variando
    motif = []
    for s in range(0, 32, 2):
        if rnd.random() < style.get("rest", 0.3):
            motif.append(None)
        else:
            motif.append(rnd.choice([0, 1, 2, 2, 3, 4, 4, 5, 6, 7]))

    for b in range(bars):
        ci = prog[b // bars_per_chord]
        ch = chord_tones(ci, scale, base)
        # Bajo
        bp = style.get("bass", [0, 8])
        for s in bp:
            tr.note(t16(b, s), beat * 0.9, midi_hz(ch[0] - 12), bass, 0.32 * vol, decay=beat * 1.2)
        if style.get("bass_fifth"):
            tr.note(t16(b, 12), beat * 0.45, midi_hz(ch[2] - 12), bass, 0.22 * vol)
        # Arpegio
        if style.get("arp", True):
            step = style.get("arp_step", 2)
            seq = ch + [ch[1] + 12] if style.get("arp_up4") else ch + [ch[1]]
            for k, s in enumerate(range(0, 16, step)):
                tr.note(t16(b, s), beat * step / 4 * 0.8, midi_hz(seq[k % len(seq)] + 12), arp, 0.07 * vol,
                        decay=beat * step / 4)
        # Pad (acorde sostenido suave)
        if style.get("pad"):
            for m in ch:
                tr.note(b * bar, bar * 0.98, midi_hz(m + 12), "sine", 0.05 * vol, attack=0.2, decay=bar * 1.3)
        # Melodía: motivo; en la segunda mitad, una tercera más arriba algunas notas
        if style.get("melody", True) and (b % 4 != 3 or style.get("busy")):
            half = (b // 2) % 2
            second = b >= bars // 2
            for k in range(8):
                d = motif[half * 8 + k]
                if d is None:
                    continue
                d = d + ci % 3 if second and k % 3 == 0 else d
                m = base + 12 + scale[d % 7] + 12 * (d // 7)
                tr.note(t16(b, k * 2), beat * 0.5 * 0.9, midi_hz(m + style.get("lead_oct", 0)), lead,
                        0.13 * vol, decay=beat * 0.6, vib=0.006)
        # Batería
        if drums == "basic":
            for s in (0, 8):
                tr.kick(t16(b, s), 0.5 * vol)
            for s in (4, 12):
                tr.noise(t16(b, s), 0.12, 0.25 * vol, lp=0.7, seed=b * 16 + s)
            for s in range(2, 16, 4):
                tr.noise(t16(b, s), 0.03, 0.07 * vol, lp=0.95, seed=s)
        elif drums == "drive":   # jefe: bombo en negras, caja fuerte, charles en corcheas
            for s in (0, 4, 8, 12):
                tr.kick(t16(b, s), 0.55 * vol)
            for s in (4, 12):
                tr.noise(t16(b, s), 0.14, 0.32 * vol, lp=0.75, seed=s + b)
            for s in range(0, 16, 2):
                tr.noise(t16(b, s), 0.025, 0.08 * vol, lp=0.97, seed=s * 3)
        elif drums == "tick":   # fábrica: tic-tac de reloj
            for s in range(0, 16, 4):
                tr.note(t16(b, s), 0.03, 2400 if s % 8 == 0 else 1800, "square", 0.05 * vol, decay=0.03)
            tr.kick(t16(b, 0), 0.45 * vol)
            tr.noise(t16(b, 10), 0.1, 0.2 * vol, lp=0.6, seed=b)
        elif drums == "soft":   # cueva / menú: solo un pulso suave
            tr.kick(t16(b, 0), 0.3 * vol)
            if b % 2:
                tr.noise(t16(b, 8), 0.08, 0.1 * vol, lp=0.4, seed=b)
    return tr.render()


def save(name, sig, peak=0.7):
    m = max(abs(s) for s in sig)
    g = peak / m
    os.makedirs(OUT, exist_ok=True)
    frames = b"".join(struct.pack("<h", int(max(-1, min(1, s * g)) * 32767)) for s in sig)
    n = len(sig)
    fmt = struct.pack("<HHIIHH", 1, 1, RATE, RATE * 2, 2, 16)
    # smpl: un bucle hacia delante de 0 a n-1
    smpl = struct.pack("<IIIIIIIII", 0, 0, int(1e9 / RATE), 60, 0, 0, 0, 1, 0)
    smpl += struct.pack("<IIIIII", 0, 0, 0, n - 1, 0, 0)
    chunks = b"fmt " + struct.pack("<I", len(fmt)) + fmt
    chunks += b"smpl" + struct.pack("<I", len(smpl)) + smpl
    chunks += b"data" + struct.pack("<I", len(frames)) + frames
    with open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks)
    print("%-8s %.1f s  %d KB" % (name, n / RATE, (len(frames) + 1023) // 1024))


# Grados de los acordes (0 = tónica). Cada pista: 8 acordes x 2 compases o 16 x 1.
TRACKS = {
    # Menú y Taller: tranquilo, cálido
    "menu": dict(key="F", mode="major", bpm=92, prog=[0, 5, 3, 4, 0, 5, 1, 4], bars_per_chord=2, seed=3,
                 style={"bass": [0], "pad": True, "arp_step": 4, "rest": 0.45}, drums="soft", lead="tri"),
    # Mundo 1 · bosque: alegre, saltarín
    "bosque": dict(key="G", mode="major", bpm=128, prog=[0, 4, 5, 3, 0, 4, 3, 4], bars_per_chord=2, seed=11,
                   style={"bass": [0, 6, 8], "bass_fifth": True, "arp_step": 2, "rest": 0.25}, drums="basic"),
    # Mundo 2 · puerto: balanceo (swing) y modo dórico
    "puerto": dict(key="D", mode="dorian", bpm=108, prog=[0, 3, 0, 4, 5, 3, 6, 4], bars_per_chord=2, seed=21,
                   style={"bass": [0, 10], "arp_step": 2, "rest": 0.3, "pad": True}, swing=0.35, drums="basic",
                   lead="tri"),
    # Mundo 3 · fábrica: mecánico, tic-tac, arpegio rápido
    "fabrica": dict(key="A", mode="minor", bpm=120, prog=[0, 0, 5, 5, 3, 3, 4, 4], bars_per_chord=2, seed=31,
                    style={"bass": [0, 4, 8, 12], "arp_step": 1, "arp_up4": True, "rest": 0.35}, drums="tick",
                    lead="pulse"),
    # Vista cenital (cuevas, bodegas, laberintos): oscura y lenta
    "cueva": dict(key="E", mode="minor", bpm=76, prog=[0, 5, 3, 4, 0, 5, 6, 4], bars_per_chord=2, seed=41,
                  style={"bass": [0], "pad": True, "arp_step": 4, "rest": 0.55}, drums="soft", lead="sine",
                  arp="tri"),
    # Jefes: rápida y tensa
    "jefe": dict(key="C", mode="minor", bpm=150, prog=[0, 0, 5, 6, 0, 0, 3, 4], bars_per_chord=2, seed=51,
                 style={"bass": [0, 2, 4, 6, 8, 10, 12, 14], "arp_step": 2, "rest": 0.15, "busy": True},
                 drums="drive", lead="square", bass="square", vol=0.9),
}


def main():
    for name, kw in TRACKS.items():
        save(name, compose(name, **kw))


if __name__ == "__main__":
    main()
