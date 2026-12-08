#!/usr/bin/env python3
"""Genera los efectos de sonido del juego (síntesis al estilo sfxr, sin dependencias).

Uso:  python3 tools/gen_sfx.py
Escribe godot/assets/sfx/<nombre>.wav (mono, 16 bits, 22050 Hz). Cada sonido es una
función pequeña: para retocar uno, cambia sus números y vuelve a ejecutar el script.
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "godot", "assets", "sfx")
random.seed(7)


# --- Primitivas -------------------------------------------------------------

def osc(kind, phase):
    p = phase % 1.0
    if kind == "sine":
        return math.sin(p * 2 * math.pi)
    if kind == "square":
        return 1.0 if p < 0.5 else -1.0
    if kind == "pulse":   # cuadrada estrecha: más brillante
        return 1.0 if p < 0.25 else -1.0
    if kind == "tri":
        return 4 * abs(p - 0.5) - 1
    if kind == "saw":
        return 2 * p - 1
    raise ValueError(kind)


def tone(dur, f0, f1=None, kind="square", vol=0.5, attack=0.005, release=None,
         vibrato=0.0, vib_rate=8.0, curve=1.0):
    """Tono con barrido de frecuencia f0 -> f1 y envolvente (ataque lineal, caída exponencial)."""
    f1 = f0 if f1 is None else f1
    n = int(dur * RATE)
    release = dur if release is None else release
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        k = (t / dur) ** curve
        f = f0 + (f1 - f0) * k
        if vibrato:
            f *= 1 + vibrato * math.sin(2 * math.pi * vib_rate * t)
        phase += f / RATE
        env = min(1.0, t / attack) if attack > 0 else 1.0
        env *= max(0.0, 1 - max(0.0, t - (dur - release)) / release) ** 2
        out.append(osc(kind, phase) * env * vol)
    return out


def noise(dur, vol=0.5, lp=0.5, attack=0.002, lp_end=None, decay=2.0):
    """Ruido blanco con paso bajo de un polo (lp 0..1: 1 = sin filtro) y caída."""
    n = int(dur * RATE)
    lp_end = lp if lp_end is None else lp_end
    out, y = [], 0.0
    for i in range(n):
        t = i / RATE
        a = lp + (lp_end - lp) * (t / dur)
        y += a * (random.uniform(-1, 1) - y)
        env = min(1.0, t / attack) * (1 - t / dur) ** decay
        out.append(y * env * vol * 2.5)
    return out


def seq(*parts, gap=0.0):
    out = []
    for p in parts:
        out += p + [0.0] * int(gap * RATE)
    return out


def mix(*parts):
    n = max(len(p) for p in parts)
    return [sum(p[i] for p in parts if i < len(p)) for i in range(n)]


def notes(freqs, each, kind="square", vol=0.4, overlap=0.0, **kw):
    """Arpegio: una nota tras otra (cada una con su caída)."""
    out = []
    step = int(each * RATE)
    for j, f in enumerate(freqs):
        t = tone(each + overlap, f, kind=kind, vol=vol, **kw)
        start = j * step
        if len(out) < start + len(t):
            out += [0.0] * (start + len(t) - len(out))
        for i, s in enumerate(t):
            out[start + i] += s
    return out


def echo_fx(sig, delay=0.09, fb=0.35, taps=3):
    out = list(sig) + [0.0] * int(delay * RATE * taps)
    d = int(delay * RATE)
    for k in range(1, taps + 1):
        g = fb ** k
        for i, s in enumerate(sig):
            out[i + d * k] += s * g
    return out


def save(name, sig, peak=0.85):
    m = max(1e-6, max(abs(s) for s in sig))
    g = min(1.0, peak / m) if m > peak else 1.0
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * g)) * 32767)) for s in sig))
    print("%-12s %.2f s" % (name, len(sig) / RATE))


# Notas (Hz)
C5, E5, G5, C6, E6, G6 = 523.3, 659.3, 784.0, 1046.5, 1318.5, 1568.0
A4, D5, F5, A5 = 440.0, 587.3, 698.5, 880.0


# --- Sonidos ----------------------------------------------------------------

def main():
    # Movimiento
    save("jump", tone(0.16, 260, 620, "square", 0.35, curve=0.6))
    save("land", mix(noise(0.09, 0.5, lp=0.15, decay=3), tone(0.09, 140, 60, "sine", 0.5)))
    save("death", mix(tone(0.55, 520, 70, "square", 0.35, vibrato=0.06, vib_rate=14, curve=0.7),
                      noise(0.25, 0.25, lp=0.3)))
    # Recoger y avanzar
    save("gear", notes([E6, G6 * 1.335], 0.07, "pulse", 0.3, release=0.12))
    save("checkpoint", notes([C5, E5, G5, C6], 0.08, "tri", 0.45, overlap=0.1))
    save("goal", echo_fx(notes([C5, E5, G5, C6, G5, C6 * 1.26], 0.11, "square", 0.25, overlap=0.08)))
    save("eco", echo_fx(notes([G5, C6, E6, G6, C6 * 2], 0.06, "sine", 0.4, overlap=0.15,
                              vibrato=0.01, vib_rate=10), 0.12, 0.4))
    # Tiempo: cambio de época (al Pasado baja y suena cálido; al Presente sube y suena frío)
    save("to_past", mix(tone(0.45, 900, 300, "tri", 0.4, curve=0.5, vibrato=0.02, vib_rate=12),
                        noise(0.45, 0.18, lp=0.5, lp_end=0.05)))
    save("to_present", mix(tone(0.45, 300, 900, "sine", 0.45, curve=0.5, vibrato=0.02, vib_rate=12),
                           noise(0.45, 0.18, lp=0.05, lp_end=0.5)))
    # Ecos: empezar y terminar de grabar
    save("rec_start", seq(tone(0.06, 700, kind="tri", vol=0.4), tone(0.09, 1050, kind="tri", vol=0.4), gap=0.02))
    save("rec_stop", seq(tone(0.06, 1050, kind="tri", vol=0.4), tone(0.09, 700, kind="tri", vol=0.4), gap=0.02))
    # Mecanismos
    save("plate", mix(tone(0.06, 220, 160, "square", 0.3), noise(0.04, 0.3, lp=0.4)))
    save("door", mix(tone(0.28, 110, 150, "saw", 0.22, vibrato=0.08, vib_rate=30),
                     noise(0.28, 0.25, lp=0.08, decay=1)))
    save("press", mix(noise(0.35, 0.7, lp=0.25, lp_end=0.03, decay=2.5),
                      tone(0.35, 110, 38, "sine", 0.8, curve=0.4)))
    save("lever", seq(tone(0.04, 400, kind="square", vol=0.3), tone(0.05, 260, kind="square", vol=0.3), gap=0.03))
    # Vista cenital: destello y farol
    save("flash", mix(noise(0.25, 0.35, lp=0.05, lp_end=0.6, decay=1.5), tone(0.25, 600, 1400, "sine", 0.3)))
    save("lamp", echo_fx(tone(0.3, A5, kind="tri", vol=0.4, release=0.28), 0.1, 0.3, 2))
    # Agua y jefe
    save("splash", noise(0.35, 0.5, lp=0.6, lp_end=0.05, decay=1.8))
    save("hit", mix(tone(0.18, 300, 90, "square", 0.35), noise(0.15, 0.4, lp=0.5)))
    # Interfaz
    save("click", tone(0.035, 1200, 900, "sine", 0.4))


if __name__ == "__main__":
    main()
