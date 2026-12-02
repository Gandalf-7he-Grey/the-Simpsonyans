#!/usr/bin/env python3
"""Composes and synthesizes the game's music loops (needs numpy + ffmpeg).

    python tools/make_music.py              -> assets/music/title.ogg, intro.ogg, level2.ogg, boss.ogg
    python tools/make_music.py boss         -> only that track

(Level 1 has no track of its own: the intro loop plays on through hero select and level 1.)
* level2 "Christmas Mall" - bouncy festive mall tune (126 bpm): celesta, glockenspiel, flute,
                            pizzicato strings, shaker and sleigh bells.
* intro  "Snowy City"     - calm wintry loop for the opening scene, hero select and level 1 (64 bpm):
                            string pad, music-box celesta, choir air, wind and sleigh bells.
* boss   "Final Showdown" - deep, epic cinematic score (100 bpm, D minor): huge brass "braams",
                            driving low-string ostinato, ticking spiccato strings, taiko and
                            timpani, choir, and the quirky cartoon motif turned dark on horns.

* title  "Jingle Bells"   - the traditional carol (J. L. Pierpont, 1857 - public domain) in a festive
                            arrangement for the title card (132 bpm, F major): sleigh bells, glock,
                            celesta, flute, clarinet, pizzicato oom-pah, brass and choir.

Apart from that public-domain carol tune, all melodies, harmonies and arrangements here are written
for this game; every arrangement is. Every track loops
seamlessly (the reverb tail is wrapped around to the start); the game sets `loop = true`.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
import wave

import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "music")
TAU = 2 * np.pi
RNG = np.random.default_rng(7)


# ----------------------------------------------------------------------------- DSP helpers

def _fft_size(n: int) -> int:
    return 1 << int(np.ceil(np.log2(max(n, 2) + 512)))


def fft_filter(x: np.ndarray, response) -> np.ndarray:
    n = len(x)
    size = _fft_size(n)
    spec = np.fft.rfft(x, size)
    f = np.fft.rfftfreq(size, 1 / SR)
    return np.fft.irfft(spec * response(f), size)[:n]


def lp(x, fc, order=2):
    return fft_filter(x, lambda f: 1 / np.sqrt(1 + (f / fc) ** (2 * order)))


def hp(x, fc, order=2):
    return fft_filter(x, lambda f: 1 / np.sqrt(1 + (fc / np.maximum(f, 1.0)) ** (2 * order)))


def bp(x, fc, width):
    return fft_filter(x, lambda f: np.exp(-0.5 * ((f - fc) / width) ** 2))


def formants(x, peaks):
    return fft_filter(x, lambda f: sum(g * np.exp(-0.5 * ((f - fc) / w) ** 2) for fc, w, g in peaks))


def secs(n):
    return np.arange(n) / SR


def adsr(dur, a=0.01, d=0.1, s=0.8, r=0.1):
    n = int((dur + r) * SR)
    t = secs(n)
    e = np.where(t < a, t / max(a, 1e-4), s + (1 - s) * np.exp(-np.maximum(t - a, 0) / max(d, 1e-3)))
    cut = int(dur * SR)
    if cut < n:
        e[cut:] = e[max(0, cut - 1)] * np.exp(-(t[cut:] - dur) / max(r / 5, 1e-3))
    return e


def perc(n, attack=0.002, decay=0.3):
    t = secs(n)
    return np.minimum(t / attack, 1.0) * np.exp(-t / decay)


def phase(f, n, vib=0.0, rate=5.0, delay=0.15, glide=None):
    t = secs(n)
    fm = np.full(n, float(f))
    if glide is not None:  # (start_ratio, time): pitch slides into the note
        ratio, gt = glide
        fm *= 1 + (ratio - 1) * np.exp(-t / gt)
    if vib:
        fm *= 1 + vib * np.sin(TAU * rate * t) * np.clip((t - delay) / 0.25, 0, 1)
    return TAU * np.cumsum(fm) / SR


def harm(ph, f, amps):
    out = np.zeros(len(ph))
    for k, a in enumerate(amps, 1):
        if a and f * k < SR * 0.45:
            out += a * np.sin(k * ph)
    return out


SAW = [1 / k for k in range(1, 61)]
SQUARE = [1 / k if k % 2 else 0 for k in range(1, 40)]


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name: str) -> int:
    i, acc = 1, 0
    while name[i] in "#b":
        acc += 1 if name[i] == "#" else -1
        i += 1
    return 12 * (int(name[i:]) + 1) + NOTE[name[0]] + acc


def seq(text: str):
    """"E5:.5 G5:.5 r:1" -> [(beat_in_bar, beats, midi)] (rests skipped)."""
    out, beat = [], 0.0
    for tok in text.split():
        name, dur = tok.split(":")
        dur = float(dur)
        if name != "r":
            out.append((beat, dur, midi(name)))
        beat += dur
    return out


def noise(n):
    return RNG.standard_normal(n)


def layer(*sigs):
    """Sum signals of different lengths."""
    out = np.zeros(max(len(x) for x in sigs))
    for x in sigs:
        out[: len(x)] += x
    return out


# ----------------------------------------------------------------------------- instruments

def marimba(m, dur, vel=1.0):
    f = hz(m)
    n = int(0.9 * SR)
    ph, t = phase(f, n), secs(n)
    x = np.sin(ph) + 0.3 * np.sin(4 * ph) * np.exp(-t / 0.04) + 0.12 * np.sin(9.9 * ph) * np.exp(-t / 0.012)
    return vel * x * perc(n, 0.001, 0.32)


def clarinet(m, dur, vel=1.0):
    f = hz(m)
    e = adsr(dur, 0.025, 0.12, 0.8, 0.09)
    ph = phase(f, len(e), vib=0.004, rate=5.2, delay=0.2)
    x = harm(ph, f, [1, 0.04, 0.55, 0.03, 0.32, 0.02, 0.16, 0, 0.08, 0, 0.04])
    return vel * lp(x * e, 3200)


def upright_bass(m, dur, vel=1.0):
    f = hz(m)
    n = int(max(dur, 0.25) * SR + 0.15 * SR)
    ph, t = phase(f, n), secs(n)
    x = np.sin(ph) + 0.55 * np.sin(2 * ph) * np.exp(-t / 0.25) + 0.22 * np.sin(3 * ph) * np.exp(-t / 0.12)
    thump = lp(noise(n), 300) * np.exp(-t / 0.015) * 0.6
    env = perc(n, 0.004, 0.55) * np.clip((dur + 0.08 - t) / 0.08, 0, 1)
    return vel * lp((x + thump) * env, 1400)


def epiano(chord, dur, vel=1.0):
    n = int((dur + 0.5) * SR)
    t = secs(n)
    out = np.zeros(n)
    for m in chord:
        f = hz(m)
        ph = phase(f, n)
        out += np.sin(ph) + 0.25 * np.sin(14 * ph) * np.exp(-t / 0.02) + 0.1 * np.sin(3 * ph)
    env = perc(n, 0.002, 0.9) * np.clip((dur + 0.15 - t) / 0.15, 0, 1)
    return vel * out * env / len(chord)


def brass(m, dur, vel=1.0, bright=3800.0, dark=900.0, detune=0.004):
    f = hz(m)
    e = adsr(dur, 0.035, 0.18, 0.7, 0.14)
    n = len(e)
    x = harm(phase(f * (1 - detune), n, vib=0.003, glide=(0.97, 0.03)), f, SAW[:30])
    x += harm(phase(f * (1 + detune), n, vib=0.003, glide=(0.97, 0.03)), f, SAW[:30])
    t = secs(n)
    blat = np.clip(t / 0.03, 0, 1) * (0.35 + 0.65 * np.exp(-t / 0.18))
    x = lp(x, dark) * (1 - blat) + lp(x, bright) * blat
    return vel * np.tanh(1.4 * x * e) * 0.6


def celesta(m, dur, vel=1.0):
    f = hz(m)
    n = int(1.4 * SR)
    ph, t = phase(f, n), secs(n)
    x = np.sin(ph) + 0.35 * np.sin(4 * ph) * np.exp(-t / 0.25) + 0.12 * np.sin(2 * ph)
    return vel * x * perc(n, 0.001, 0.55)


def glock(m, dur, vel=1.0):
    f = hz(m)
    n = int(1.6 * SR)
    ph, t = phase(f, n), secs(n)
    x = np.sin(ph) + 0.32 * np.sin(2.76 * ph) * np.exp(-t / 0.4) + 0.16 * np.sin(5.4 * ph) * np.exp(-t / 0.15)
    return vel * x * perc(n, 0.0005, 0.7)


def pizz(m, dur, vel=1.0):
    f = hz(m)
    n = int(0.6 * SR)
    ph, t = phase(f, n), secs(n)
    x = harm(ph, f, [1, 0.5, 0.3, 0.18, 0.1, 0.06]) * perc(n, 0.002, 0.16)
    return vel * lp(x, 2600)


def flute(m, dur, vel=1.0):
    f = hz(m)
    e = adsr(dur, 0.05, 0.12, 0.85, 0.12)
    n = len(e)
    ph = phase(f, n, vib=0.006, rate=5.0, delay=0.25)
    x = np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.05 * np.sin(3 * ph)
    breath = bp(noise(n), f * 2, f * 0.6) * 0.08
    return vel * (x + breath) * e


def strings_pad(chord, dur, vel=1.0):
    e = adsr(dur, 0.35, 0.3, 0.9, 0.6)
    n = len(e)
    out = np.zeros(n)
    for m in chord:
        f = hz(m)
        for d in (-0.003, 0.003):
            out += harm(phase(f * (1 + d), n, vib=0.004, rate=5.5, delay=0.0), f, SAW[:24])
    return vel * lp(out * e, 2400) / len(chord)


# drums
def kick(vel=1.0, low=45.0, high=120.0, decay=0.28):
    n = int(0.5 * SR)
    t = secs(n)
    f = low + (high - low) * np.exp(-t / 0.035)
    x = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / decay)
    click = hp(noise(n), 2000) * np.exp(-t / 0.004) * 0.25
    return vel * (x + click)


def brush(vel=1.0):
    n = int(0.3 * SR)
    t = secs(n)
    x = bp(noise(n), 3500, 2200) * np.exp(-t / 0.09) * np.minimum(t / 0.01, 1)
    return vel * x * 0.8


def ride(vel=1.0):
    n = int(1.0 * SR)
    t = secs(n)
    metal = sum(np.sin(TAU * f * t + i) for i, f in enumerate([3150, 4720, 5930, 7410, 8230]))
    x = (hp(noise(n), 7500) * 0.35 + metal * 0.12) * perc(n, 0.001, 0.2)
    return vel * x * 0.3


def hat(vel=1.0, decay=0.03):
    n = int(0.2 * SR)
    t = secs(n)
    return vel * hp(noise(n), 7000) * np.exp(-t / decay) * 0.6


def snare(vel=1.0):
    n = int(0.35 * SR)
    t = secs(n)
    tone = np.sin(TAU * 190 * t) * np.exp(-t / 0.05)
    x = bp(noise(n), 4000, 2600) * np.exp(-t / 0.12) + 0.6 * tone
    return vel * x


def snap(vel=1.0):
    n = int(0.25 * SR)
    t = secs(n)
    x = bp(noise(n), 2200, 900) * (np.exp(-t / 0.02) + 0.3 * np.exp(-np.maximum(t - 0.012, 0) / 0.05) * (t > 0.012))
    return vel * x


def shaker(vel=1.0):
    n = int(0.12 * SR)
    t = secs(n)
    return vel * hp(noise(n), 5000) * np.minimum(t / 0.015, 1) * np.exp(-t / 0.04) * 0.5


def sleigh(vel=1.0):
    n = int(0.35 * SR)
    t = secs(n)
    out = np.zeros(n)
    for _ in range(7):
        start = int(RNG.uniform(0, 0.03) * SR)
        f = RNG.uniform(5200, 9400)
        tt = t[: n - start]
        out[start:] += np.sin(TAU * f * tt) * np.exp(-tt / RNG.uniform(0.03, 0.08))
    out += hp(noise(n), 8000) * np.exp(-t / 0.05) * 0.5
    return vel * out * 0.25


# boss instruments
def braam(chord, dur, vel=1.0):
    e = adsr(dur, 0.06, 0.8, 0.75, 2.2)
    n = len(e)
    t = secs(n)
    x = np.zeros(n)
    for m in chord:
        f = hz(m)
        for d in (-0.006, 0.0, 0.006):
            x += harm(phase(f * (1 + d), n), f, SAW[:60])
    x /= len(chord)
    bright = np.clip(t / 0.12, 0, 1) * (0.25 + 0.75 * np.exp(-t / 0.9))
    x = lp(x, 260, 3) * (1 - bright) + lp(x, 2200, 2) * bright
    return vel * np.tanh(2.2 * x * e) * 0.8


def low_strings(m, dur, vel=1.0):
    f = hz(m)
    e = adsr(dur, 0.008, 0.07, 0.55, 0.07)
    n = len(e)
    x = harm(phase(f * 0.997, n), f, SAW[:28]) + harm(phase(f * 1.003, n), f, SAW[:28])
    return vel * lp(x * e, 1600) * 0.5


def spiccato(m, dur, vel=1.0):
    f = hz(m)
    n = int(0.22 * SR)
    t = secs(n)
    x = harm(phase(f, n), f, SAW[:14]) * perc(n, 0.004, 0.05)
    return vel * lp(x, 3200)


def choir(chord, dur, vel=1.0, vowel="ah"):
    e = adsr(dur, 0.7, 0.5, 0.9, 1.4)
    n = len(e)
    out = np.zeros(n)
    for m in chord:
        f = hz(m)
        for d, r in ((-0.005, 4.8), (0.0, 5.3), (0.005, 5.9)):
            out += harm(phase(f * (1 + d), n, vib=0.005, rate=r, delay=0.3), f, SAW[:40])
    peaks = {"ah": [(750, 120, 1.0), (1150, 150, 0.6), (2700, 250, 0.25)],
             "oh": [(450, 90, 1.0), (800, 120, 0.5), (2600, 250, 0.12)]}[vowel]
    return vel * formants(out * e, peaks) / len(chord) * 1.6


def horn(m, dur, vel=1.0):
    f = hz(m)
    e = adsr(dur, 0.07, 0.25, 0.85, 0.3)
    n = len(e)
    ph = phase(f, n, vib=0.0045, rate=5.0, delay=0.35, glide=(0.985, 0.04))
    x = harm(ph, f, SAW[:20]) + 0.4 * harm(phase(f / 2, n, vib=0.004, delay=0.35), f / 2, SAW[:20])
    return vel * np.tanh(1.2 * lp(x * e, 1100)) * 0.7


def bassoon(m, dur, vel=1.0):
    f = hz(m)
    e = adsr(dur, 0.01, 0.06, 0.6, 0.05)
    n = len(e)
    return vel * lp(harm(phase(f, n), f, SQUARE[:16]) * e, 1500) * 0.6


def taiko(vel=1.0, low=48.0):
    n = int(1.4 * SR)
    t = secs(n)
    f = low + 26 * np.exp(-t / 0.05)
    body = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.42)
    skin = lp(noise(n), 500) * np.exp(-t / 0.05) * 1.2
    slap = bp(noise(n), 1500, 700) * np.exp(-t / 0.012) * 0.5
    return vel * np.tanh(1.5 * (body + skin + slap))


def timpani(m, vel=1.0):
    f = hz(m)
    n = int(1.8 * SR)
    t = secs(n)
    ph = phase(f, n, glide=(1.03, 0.05))
    x = np.sin(ph) + 0.5 * np.sin(1.5 * ph) * np.exp(-t / 0.4) + 0.25 * np.sin(1.98 * ph) * np.exp(-t / 0.3)
    mallet = lp(noise(n), 900) * np.exp(-t / 0.02) * 0.6
    return vel * (x * np.exp(-t / 0.8) + mallet)


def sub(m, dur, vel=1.0):
    e = adsr(dur, 1.2, 1.0, 1.0, 1.5)
    n = len(e)
    f = hz(m)
    ph = phase(f, n)
    return vel * (np.sin(ph) + 0.3 * np.sin(2 * ph)) * e


def riser(dur, vel=1.0):
    n = int(dur * SR)
    t = secs(n)
    k = t / dur
    bands = [bp(noise(n), fc, fc * 0.35) for fc in (400, 900, 2000, 4500, 9000)]
    x = np.zeros(n)
    for i, b in enumerate(bands):  # crossfade upwards through the bands
        x += b * np.clip(1 - np.abs(k * 4 - i), 0, 1)
    tone = np.sin(TAU * np.cumsum(110 * 2 ** (k * 3)) / SR) * 0.3
    return vel * (x + tone) * k ** 2


# ----------------------------------------------------------------------------- song container

class Song:
    def __init__(self, bpm: float, bars: int, beats: int = 4, tail: float = 5.0) -> None:
        self.spb = 60.0 / bpm
        self.beats = beats
        self.length = int(round(bars * beats * self.spb * SR))
        self.n = self.length + int(tail * SR)
        self.buses: dict[str, np.ndarray] = {}
        self.cfg: dict[str, tuple[float, float]] = {}

    def bus(self, name: str, gain: float = 1.0, rev: float = 0.2) -> None:
        self.buses[name] = np.zeros((self.n, 2))
        self.cfg[name] = (gain, rev)

    def add(self, bus: str, sig: np.ndarray, beat: float, pan: float = 0.0, gain: float = 1.0) -> None:
        start = int(round(beat * self.spb * SR))
        if start >= self.n:
            return
        end = min(self.n, start + len(sig))
        left, right = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        seg = sig[: end - start] * gain
        self.buses[bus][start:end, 0] += seg * left
        self.buses[bus][start:end, 1] += seg * right

    def bar(self, b: int, beat: float = 0.0) -> float:
        return b * self.beats + beat

    def render(self, ir_sec: float, ir_decay: float, ir_lp: float, width: float = 0.35) -> np.ndarray:
        dry = np.zeros((self.n, 2))
        send = np.zeros((self.n, 2))
        for name, buf in self.buses.items():
            gain, rev = self.cfg[name]
            dry += buf * gain
            send += buf * gain * rev
        wet = np.zeros_like(send)
        for ch in range(2):
            ir = room_ir(ir_sec, ir_decay, ir_lp, seed=11 + ch)
            size = _fft_size(self.n + len(ir))
            wet[:, ch] = np.fft.irfft(np.fft.rfft(send[:, ch], size) * np.fft.rfft(ir, size), size)[: self.n]
        mix = dry + wet
        mid, side = (mix[:, 0] + mix[:, 1]) / 2, (mix[:, 0] - mix[:, 1]) / 2
        mix = np.stack([mid + side * (1 + width), mid - side * (1 + width)], axis=1)
        out = mix[: self.length].copy()
        tail = mix[self.length:]
        out[: len(tail)] += tail  # seamless loop: the tail rings into the start
        for ch in range(2):
            out[:, ch] = hp(out[:, ch], 28)
        out /= np.max(np.abs(out)) + 1e-9
        out = np.tanh(out * 1.6) / np.tanh(1.6)  # gentle glue / limiter
        return out / (np.max(np.abs(out)) + 1e-9) * 0.93


def room_ir(sec, decay, lp_fc, seed):
    n = int(sec * SR)
    t = secs(n)
    r = np.random.default_rng(seed)
    ir = r.standard_normal(n) * np.exp(-t * 6.9 / decay)
    ir = lp(ir, lp_fc) * 0.6 + lp(ir, lp_fc * 0.3) * 0.4
    ir[: int(0.012 * SR)] = 0  # pre-delay
    return ir / np.sqrt(np.sum(ir ** 2)) * 0.5


# ----------------------------------------------------------------------------- shared

def chord_parts(entry):
    """A bar is (bass, voicing) or a pair of them for two chords in one bar."""
    if isinstance(entry[0], tuple):
        return [(0.0, 2.0, entry[0]), (2.0, 2.0, entry[1])]
    return [(0.0, 4.0, entry)]




# ----------------------------------------------------------------------------- level 2

L2_CHORDS_A = [("F2", "F4 A4 C5 E5"), ("D2", "D4 F4 A4 C5"), ("G2", "D4 F4 G4 Bb4"), ("C2", "E4 G4 Bb4 C5"),
               ("A2", "E4 G4 A4 C5"), ("D2", "D4 F#4 A4 C5"), (("G2", "D4 F4 G4 Bb4"), ("C2", "E4 G4 Bb4 C5")),
               ("F2", "D4 F4 A4 C5")]
L2_CHORDS_B = [("Bb1", "D4 F4 A4 Bb4"), ("Bb1", "Db4 F4 G4 Bb4"), ("A2", "E4 G4 A4 C5"), ("D2", "D4 F#4 A4 C5"),
               ("G2", "D4 F4 G4 Bb4"), ("C2", "E4 G4 Bb4 C5"), ("F2", "F4 A4 C5 F5"), ("C2", "E4 G4 Bb4 C5")]
L2_MEL_A = ["C6:.5 A5:.5 F5:.5 A5:.5 C6:1 D6:1", "F6:1 E6:.5 D6:.5 A5:2",
            "Bb5:.5 D6:.5 G6:1 F6:.5 E6:.5 D6:1", "E6:1.5 C6:.5 G5:1 Bb5:1",
            "A5:.5 C6:.5 E6:.5 G6:.5 F6:1 E6:1", "F#6:1 D6:.5 A5:.5 C6:2",
            "Bb5:1 D6:.5 Bb5:.5 C6:1 E6:1", "F6:1.5 C6:.5 A5:1 r:1"]
L2_MEL_B = ["D6:1 F6:1 A6:1 G6:.5 F6:.5", "Db6:1.5 Bb5:.5 G5:1 r:1",
            "C6:.5 E6:.5 G6:1 E6:.5 C6:.5 A5:1", "F#6:1.5 D6:.5 A5:1 C6:1",
            "Bb5:.5 A5:.5 G5:.5 Bb5:.5 D6:1 C6:1", "E6:.5 G6:.5 Bb6:1 G6:.5 E6:.5 C6:1",
            "A6:1 F6:1 C6:1 A5:1", "G5:.5 A5:.5 Bb5:.5 C6:.5 E6:1 r:1"]


def level2() -> np.ndarray:
    s = Song(126, 34)
    for name, gain, rev in [("mel", 0.5, 0.3), ("flute", 0.38, 0.3), ("bass", 0.85, 0.08), ("pizz", 0.3, 0.2),
                            ("pad", 0.22, 0.35), ("drums", 0.45, 0.12), ("bells", 0.32, 0.25)]:
        s.bus(name, gain, rev)
    k_kick, k_snap, k_shake, k_bell = kick(0.9, 48, 120, 0.22), snap(), shaker(), sleigh()

    def drums_bar(b, bells=False, light=False):
        for beat in (0, 2):
            s.add("drums", k_kick * (0.6 if light else 1.0), s.bar(b, beat))
        if not light:
            for beat in (1, 3):
                s.add("drums", k_snap, s.bar(b, beat), pan=-0.1)
        for i in range(8):
            s.add("drums", k_shake * (1.0 if i % 2 else 0.6), s.bar(b, i * 0.5), pan=0.4)
        if bells:
            for i in range(8):
                s.add("bells", k_bell * (1.0 if i % 2 == 0 else 0.6), s.bar(b, i * 0.5), pan=-0.4)

    def accompany(b, entry):
        for (beat, length, (bass, voicing)) in chord_parts(entry):
            root = midi(bass)
            chord = [midi(v) for v in voicing.split()]
            pattern = [(0, root), (1, root + 7), (2, root + 12), (3, root + 7)] if length == 4 else \
                [(0, root), (1, root + 7)]
            for pb, m in pattern:
                s.add("bass", layer(pizz(m, 0.4) * 1.5, upright_bass(m, 0.35) * 0.5), s.bar(b, beat + pb))
            for off in np.arange(0.5, length, 1.0):
                for v in chord:
                    s.add("pizz", pizz(v, 0.2), s.bar(b, beat + off), pan=0.3)
            s.add("pad", strings_pad(chord, length * s.spb), s.bar(b, beat), pan=-0.2)

    # intro: bells and pizzicato on F
    for b in (0, 1):
        drums_bar(b, bells=True, light=True)
        accompany(b, ("F2", "F4 A4 C5 E5") if b == 0 else ("C2", "E4 G4 Bb4 C5"))
        for j, m in enumerate(["C6", "F6", "A6", "C7"] if b == 0 else ["Bb6", "G6", "E6", "C6"]):
            s.add("mel", glock(midi(m), 0.5), s.bar(b, j), pan=0.2)
    form = [("A", 2), ("A2", 10), ("B", 18), ("A3", 26)]
    for section, start in form:
        bars = L2_CHORDS_B if section == "B" else L2_CHORDS_A
        mel = L2_MEL_B if section == "B" else L2_MEL_A
        for i in range(8):
            b = start + i
            drums_bar(b, bells=section in ("A2", "A3"))
            accompany(b, bars[i])
            for (beat, length, m) in seq(mel[i]):
                when, dur = s.bar(b, beat), length * s.spb * 0.9
                if section == "A":
                    s.add("mel", celesta(m, dur), when, pan=-0.1)
                elif section == "A2":
                    s.add("flute", flute(m - 12, dur), when, pan=0.15)
                    s.add("mel", glock(m, dur, 0.55), when, pan=-0.25)
                elif section == "B":
                    s.add("flute", flute(m - 12, dur), when, pan=0.1)
                    s.add("mel", celesta(m, dur, 0.5), when, pan=-0.2)
                else:
                    s.add("mel", celesta(m, dur), when, pan=-0.1)
                    s.add("mel", glock(m, dur, 0.4), when, pan=0.3)
                    s.add("flute", flute(m - 12, dur, 0.8), when, pan=0.15)
    return s.render(2.6, 2.0, 7000)


# ----------------------------------------------------------------------------- boss

B_CHORDS = {"Dm": "D3 F3 A3 D4", "Bb": "Bb2 D3 F3 Bb3", "Gm": "G2 D3 G3 Bb3", "A": "A2 C#3 E3 A3",
            "F": "F2 C3 F3 A3", "C": "C3 E3 G3 C4"}
B_ROOTS = {"Dm": "D", "Bb": "Bb", "Gm": "G", "A": "A", "F": "F", "C": "C"}


def low_root(chord: str) -> int:
    pc = midi(B_ROOTS[chord] + "4") % 12
    return 33 + (pc - 9) % 12  # A1..G#2: deep enough for basses, still a clear pitch


def boss() -> np.ndarray:
    s = Song(100, 32, tail=7.0)
    for name, gain, rev in [("braam", 0.6, 0.3), ("ost", 0.55, 0.18), ("spic", 0.28, 0.3), ("choir", 0.42, 0.45),
                            ("horn", 0.55, 0.35), ("perc", 0.75, 0.25), ("sub", 0.5, 0.0), ("fx", 0.3, 0.5),
                            ("bsn", 0.3, 0.2)]:
        s.bus(name, gain, rev)
    k_taiko, k_taiko_hi, k_snare = taiko(1.0), taiko(0.6, 70.0), snare(0.6)

    def chord_notes(c):
        return [midi(v) for v in B_CHORDS[c].split()]

    def braam_at(b, c, beats=4):
        notes = [low_root(c), low_root(c) + 12] + chord_notes(c)[1:3]
        s.add("braam", braam(notes, beats * s.spb * 0.8), s.bar(b))

    def ostinato(b, c, accents=(1.0, 0.55, 0.55, 0.9, 0.55, 0.55, 0.85, 0.6)):
        r = low_root(c)
        for i, v in enumerate(accents):
            for m, g in ((r, 1.0), (r + 12, 0.7)):
                s.add("ost", low_strings(m, 0.5 * s.spb * 0.8, v), s.bar(b, i * 0.5), pan=-0.2 if m == r else 0.2, gain=g)

    def ticking(b, c, vel=1.0):
        notes = chord_notes(c)
        top = [notes[3] + 12, notes[2] + 12, notes[3] + 12, notes[1] + 24]
        for i in range(16):
            s.add("spic", spiccato(top[i % 4], 0.2, vel * (1.0 if i % 4 == 0 else 0.7)), s.bar(b, i * 0.25),
                  pan=0.45 if i % 2 else -0.45)

    def taiko_groove(b, full=True):
        hits = [(0, 1.0), (1.5, 0.6), (2, 0.85), (3, 0.7), (3.5, 0.5)] if full else [(0, 1.0), (2.5, 0.5)]
        for beat, v in hits:
            s.add("perc", (k_taiko if beat in (0, 2) else k_taiko_hi) * v, s.bar(b, beat), pan=0.0 if beat in (0, 2) else 0.25)

    def melody(b, text, inst=horn, octave=0, gain=1.0, bus="horn"):
        for (beat, length, m) in seq(text):
            s.add(bus, inst(m + octave, length * s.spb * 0.95), s.bar(b, beat), pan=-0.1, gain=gain)

    # I. bars 0-3: deep drone, braams, ticking clock creeping in
    s.add("sub", sub(midi("D1"), 4 * 4 * s.spb), 0)
    s.add("sub", sub(midi("D2"), 4 * 4 * s.spb, 0.5), 0)
    for b in (0, 2):
        braam_at(b, "Dm", 8)
        s.add("perc", k_taiko, s.bar(b))
    for b in (1, 2, 3):
        ticking(b, "Dm", 0.35 + 0.2 * b)
    s.add("choir", choir(chord_notes("Dm"), 4 * 4 * s.spb, 0.6, "oh"), 0)
    s.add("fx", riser(4 * s.spb), s.bar(3))

    # II. bars 4-11: the driving ostinato and the dark cartoon motif on horns
    prog2 = ["Dm", "Dm", "Bb", "Bb", "Gm", "Gm", "A", "A"]
    mel2 = ["D4:1 F4:.5 A4:.5 G#4:1 A4:1", "F4:1.5 E4:.5 D4:2", "D4:1 F4:.5 Bb4:.5 A4:1 F4:1", "G4:3 r:1",
            "G4:1 Bb4:.5 D5:.5 C#5:1 D5:1", "Bb4:1.5 A4:.5 G4:2", "A4:1 C#5:1 E5:1 G5:1", "F5:1 E5:1 C#5:2"]
    for i, c in enumerate(prog2):
        b = 4 + i
        ostinato(b, c)
        ticking(b, c, 0.6)
        taiko_groove(b)
        if i % 2 == 0:
            s.add("choir", choir(chord_notes(c), 8 * s.spb, 0.8), s.bar(b))
        melody(b, mel2[i])
    braam_at(4, "Dm")

    # III. bars 12-19: the build - brass chords, bassoon staccato (the cartoon wink), rolls
    mel3 = ["A4:2 D5:2", "C5:1 A4:1 F4:2", "Bb4:2 F5:2", "D5:1 Bb4:1 F4:2",
            "G4:1 Bb4:1 D5:1 G5:1", "F5:1 D5:1 Bb4:2", "A4:1 C#5:1 E5:1 A5:1", "G#5:1 A5:1 E5:2"]
    for i, c in enumerate(prog2):
        b = 12 + i
        ostinato(b, c)
        ticking(b, c, 0.8)
        taiko_groove(b)
        melody(b, mel3[i], gain=1.15)
        if i % 2 == 0:
            s.add("choir", choir(chord_notes(c), 8 * s.spb, 1.0), s.bar(b))
            for m in chord_notes(c)[1:]:
                s.add("horn", brass(m, 8 * s.spb * 0.9, 0.5, bright=1800, dark=500), s.bar(b), pan=0.3, gain=0.8)
        r = low_root(c) + 12
        wink = [r, r + 3, r + 7, r + 6, r + 7, r + 3, r, None]
        for j, m in enumerate(wink):
            if m is not None:
                s.add("bsn", bassoon(m, 0.4 * s.spb), s.bar(b, j * 0.5), pan=0.35)
    for b in (18, 19):  # timpani + snare roll crescendo into the climax
        for j in range(16):
            v = 0.3 + 0.7 * ((b - 18) * 16 + j) / 32
            s.add("perc", k_snare * v, s.bar(b, j * 0.25), pan=-0.2)
        s.add("perc", timpani(midi("A1"), 0.9), s.bar(b))
        s.add("perc", timpani(midi("E2"), 0.8), s.bar(b, 2))
    s.add("fx", riser(8 * s.spb), s.bar(18))

    # IV. bars 20-27: climax - braams every two bars, choir high, melody an octave up
    prog4 = ["Dm", "Bb", "F", "C", "Gm", "Bb", "A", "A"]
    mel4 = ["D5:1 F5:.5 A5:.5 G#5:1 A5:1", "F5:1.5 D5:.5 Bb4:2", "C5:1 F5:.5 A5:.5 G5:1 F5:1", "E5:1.5 G5:.5 C5:2",
            "D5:1 G5:.5 Bb5:.5 A5:1 G5:1", "F5:1.5 D5:.5 Bb4:2", "A4:1 C#5:1 E5:1 A5:1", "A5:4"]
    for i, c in enumerate(prog4):
        b = 20 + i
        ostinato(b, c, (1.0, 0.7, 0.7, 1.0, 0.7, 0.7, 1.0, 0.8))
        ticking(b, c, 1.0)
        taiko_groove(b)
        s.add("choir", choir([m + 12 for m in chord_notes(c)], 4 * s.spb, 1.0), s.bar(b))
        s.add("choir", choir(chord_notes(c), 4 * s.spb, 0.7, "oh"), s.bar(b))
        melody(b, mel4[i], gain=1.2)
        melody(b, mel4[i], inst=lambda m, d: brass(m, d, 0.8, bright=1500, dark=450), octave=-12, gain=0.8)
        if i % 2 == 0:
            braam_at(b, c, 8)
        s.add("perc", timpani(low_root(c) + 12, 0.8), s.bar(b))
    s.add("sub", sub(midi("D1"), 8 * 4 * s.spb, 0.6), s.bar(20))

    # V. bars 28-31: breakdown - heartbeat taiko, drone, ticking; swells back into the top
    s.add("sub", sub(midi("D1"), 4 * 4 * s.spb, 0.9), s.bar(28))
    s.add("choir", choir(chord_notes("Dm"), 4 * 4 * s.spb * 0.9, 0.7, "oh"), s.bar(28))
    for b in range(28, 32):
        ticking(b, "Dm", 0.5)
        s.add("perc", k_taiko * 0.7, s.bar(b, 0))
        s.add("perc", k_taiko_hi * 0.45, s.bar(b, 0.5))
    swell = braam([low_root("Dm"), low_root("Dm") + 12, midi("A2"), midi("D3")], 2.0)[::-1]  # reversed braam
    s.add("braam", swell * 0.7, s.bar(32) - len(swell) / SR / s.spb)
    s.add("fx", riser(8 * s.spb, 0.8), s.bar(30))
    return s.render(4.5, 3.2, 5000, width=0.5)


# ----------------------------------------------------------------------------- intro

def wind(dur, vel=1.0):
    n = int(dur * SR)
    t = secs(n)
    gust = 0.55 + 0.45 * np.sin(TAU * t / 7.0) * np.sin(TAU * t / 3.1 + 1.0)
    return vel * bp(noise(n), 500, 380) * gust * 0.25


def intro() -> np.ndarray:
    """Calm, wintry and a little mysterious: string pad, music-box celesta, choir air, wind."""
    s = Song(64, 8, tail=5.0)
    for name, gain, rev in [("pad", 0.45, 0.45), ("mel", 0.5, 0.5), ("choir", 0.25, 0.6), ("sub", 0.35, 0.0),
                            ("wind", 0.6, 0.2), ("bells", 0.25, 0.6)]:
        s.bus(name, gain, rev)
    chords = [("D3 A3 E4 F4", "D2"), ("Bb2 F3 A3 D4", "Bb1"), ("G2 D3 A3 Bb3", "G1"), ("A2 E3 A3 C#4", "A1")]
    for i, (voicing, bass) in enumerate(chords):
        notes = [midi(v) for v in voicing.split()]
        s.add("pad", strings_pad(notes, 8 * s.spb), s.bar(i * 2), pan=-0.1)
        s.add("choir", choir(notes[1:], 8 * s.spb, 0.6, "oh"), s.bar(i * 2), pan=0.15)
        s.add("sub", sub(midi(bass), 8 * s.spb, 0.6), s.bar(i * 2))
    tune = ["F5:1.5 E5:.5 D5:1 A5:1", "G5:3 r:1", "F5:1.5 E5:.5 D5:1 Bb5:1", "A5:3 r:1",
            "D6:1.5 C6:.5 Bb5:1 G5:1", "A5:2 F5:2", "E5:1 F5:1 G5:1 E5:1", "D5:3 r:1"]
    for b, text in enumerate(tune):
        for beat, length, m in seq(text):
            s.add("mel", celesta(m, length * s.spb), s.bar(b, beat), pan=0.1)
            s.add("mel", glock(m + 12, length * s.spb, 0.18), s.bar(b, beat), pan=-0.3)
    for b in range(8):
        s.add("bells", sleigh(0.5), s.bar(b, 3.5), pan=0.5)
    s.add("wind", wind(8 * 4 * s.spb), 0, pan=-0.2)
    return s.render(4.0, 3.5, 6000, width=0.6)


# ----------------------------------------------------------------------------- title

# "Jingle Bells" (James Lord Pierpont, 1857 - public domain), written here in C and played in F.
T_KEY = 5
T_CHORDS = {"C": ("C3", "E4 G4 C5"), "C7": ("C3", "E4 G4 Bb4"), "F": ("F2", "F4 A4 C5"), "G": ("G2", "D4 G4 B4"),
            "G7": ("G2", "D4 F4 B4"), "D7": ("D3", "D4 F#4 C5"), "Am": ("A2", "E4 A4 C5")}
T_VERSE = ["G4:1 E5:1 D5:1 C5:1", "G4:3 G4:.5 G4:.5", "G4:1 E5:1 D5:1 C5:1", "A4:4",
           "A4:1 F5:1 E5:1 D5:1", "B4:4", "G5:1 G5:1 F5:1 D5:1", "E5:4",
           "G4:1 E5:1 D5:1 C5:1", "G4:4", "G4:1 E5:1 D5:1 C5:1", "A4:3 A4:1",
           "A4:1 F5:1 E5:1 D5:1", "G5:1 G5:1 G5:1 G5:1", "A5:1 G5:1 F5:1 D5:1", "C5:3 r:1"]
T_VERSE_CHORDS = ["C", "C", "C", "F", "F", "G", "G7", "C", "C", "C", "C", "F", "F", "G", "G7", "C"]
T_CHORUS = ["E5:1 E5:1 E5:2", "E5:1 E5:1 E5:2", "E5:1 G5:1 C5:1.5 D5:.5", "E5:4",
            "F5:1 F5:1 F5:1.5 F5:.5", "F5:1 E5:1 E5:1 E5:.5 E5:.5", "E5:1 D5:1 D5:1 E5:1", "D5:2 G5:2",
            "E5:1 E5:1 E5:2", "E5:1 E5:1 E5:2", "E5:1 G5:1 C5:1.5 D5:.5", "E5:4",
            "F5:1 F5:1 F5:1.5 F5:.5", "F5:1 E5:1 E5:1 E5:.5 E5:.5", "G5:1 G5:1 F5:1 D5:1", "C5:4"]
T_CHORUS_CHORDS = ["C", "C", "C", "C7", "F", "C", "D7", "G7", "C", "C", "C", "C7", "F", "C", "G7", "C"]


def title() -> np.ndarray:
    """Festive and warm for the title card: sleigh bells, glockenspiel and celesta, pizzicato
    oom-pah, a brass section and a choir on the last chorus - the classic Christmas-special sound."""
    s = Song(132, 68, tail=4.0)
    for name, gain, rev in [("mel", 0.5, 0.3), ("lead", 0.4, 0.28), ("bass", 0.85, 0.07), ("comp", 0.3, 0.2),
                            ("pad", 0.2, 0.4), ("brass", 0.38, 0.25), ("choir", 0.2, 0.5), ("drums", 0.42, 0.12),
                            ("bells", 0.4, 0.22)]:
        s.bus(name, gain, rev)
    k_kick, k_snap, k_shake, k_bell = kick(0.85, 50, 125, 0.2), snap(0.9), shaker(), sleigh()

    def notes(voicing):
        return [midi(v) + T_KEY for v in voicing.split()]

    def drums_bar(b, full=True):
        for beat in range(8):  # sleigh bells on every eighth, leaning on the beat
            s.add("bells", k_bell * (1.0 if beat % 2 == 0 else 0.55), s.bar(b, beat * 0.5), pan=0.45)
        if not full:
            return
        for beat in (0, 2):
            s.add("drums", k_kick, s.bar(b, beat))
        for beat in (1, 3):
            s.add("drums", k_snap, s.bar(b, beat), pan=-0.1)
        for beat in range(8):
            s.add("drums", k_shake * (0.9 if beat % 2 else 0.5), s.bar(b, beat * 0.5), pan=-0.4)

    def accompany(b, name, stabs=False, brassy=False):
        bass, voicing = T_CHORDS[name]
        root, chord = midi(bass) + T_KEY, notes(voicing)
        for beat, m in ((0, root), (2, root + 7)):  # oom ... pah: bass on 1 and 3, chord on 2 and 4
            s.add("bass", layer(upright_bass(m, s.spb * 0.9), pizz(m, 0.4) * 0.8), s.bar(b, beat))
        for beat in (1, 3):
            for v in chord:
                s.add("comp", pizz(v, 0.25), s.bar(b, beat), pan=0.3)
            if brassy:
                for v in chord:
                    s.add("brass", brass(v, s.spb * 0.45, 0.6), s.bar(b, beat), pan=-0.25)
        s.add("pad", strings_pad(chord, 4 * s.spb), s.bar(b), pan=-0.15)
        if stabs:
            s.add("choir", choir(chord, 4 * s.spb, 0.7, "ah"), s.bar(b), pan=0.2)

    # intro: bells shaking in, a glockenspiel twinkle down the chords, the first "hey!" of brass
    for b, name in enumerate(["C", "Am", "F", "G7"]):
        drums_bar(b, full=b >= 2)
        accompany(b, name)
        tones = sorted(notes(T_CHORDS[name][1]), reverse=True)
        for j in range(8):
            s.add("mel", glock(tones[j % len(tones)] + 12, 0.4, 0.6 - 0.04 * j), s.bar(b, j * 0.5), pan=0.25)
    for v in notes("D4 F4 G4 B4"):
        s.add("brass", brass(v, s.spb * 1.6, 0.8), s.bar(3, 2), pan=-0.2)

    form = [("verse", 4, T_VERSE, T_VERSE_CHORDS), ("chorus", 20, T_CHORUS, T_CHORUS_CHORDS),
            ("verse2", 36, T_VERSE, T_VERSE_CHORDS), ("chorus2", 52, T_CHORUS, T_CHORUS_CHORDS)]
    for section, start, tune, chords in form:
        for i in range(16):
            b = start + i
            drums_bar(b, full=section != "verse")
            accompany(b, chords[i], stabs=section == "chorus2", brassy=section.startswith("chorus"))
            for beat, length, m in seq(tune[i]):
                m += T_KEY
                when, dur = s.bar(b, beat), length * s.spb * 0.9
                if section == "verse":
                    s.add("mel", celesta(m, dur), when, pan=-0.1)
                elif section == "chorus":
                    s.add("mel", glock(m, dur, 0.7), when, pan=-0.2)
                    s.add("lead", flute(m, dur), when, pan=0.15)
                elif section == "verse2":
                    s.add("lead", clarinet(m - 12, dur), when, pan=0.15)
                    s.add("mel", celesta(m, dur, 0.6), when, pan=-0.2)
                else:
                    s.add("lead", brass(m, dur, 0.75, bright=2600, dark=800), when, pan=0.05)
                    s.add("mel", glock(m + 12, dur, 0.45), when, pan=-0.3)
        if section.startswith("chorus"):  # "...one-horse open sleigh - HEY!"
            for v in notes("D4 G4 B4 D5"):
                s.add("brass", brass(v, s.spb * 1.2, 0.85), s.bar(start + 7, 2), pan=0.2)
    for v in notes("C4 E4 G4 C5"):  # a warm button on the very last bar, ringing back into the intro
        s.add("brass", brass(v, s.spb * 3, 0.8), s.bar(67), pan=-0.1)
    return s.render(2.6, 2.0, 7000, width=0.45)


# ----------------------------------------------------------------------------- output

TRACKS = {"title": title, "intro": intro, "level2": level2, "boss": boss}


def write_wav(path: str, audio: np.ndarray) -> None:
    data = (np.clip(audio, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def main() -> None:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        sys.exit("ffmpeg is needed to encode .ogg files")
    os.makedirs(OUT, exist_ok=True)
    wanted = [a for a in sys.argv[1:] if a in TRACKS] or list(TRACKS)
    with tempfile.TemporaryDirectory() as tmp:
        for name in wanted:
            audio = TRACKS[name]()
            wav = os.path.join(tmp, name + ".wav")
            write_wav(wav, audio)
            ogg = os.path.join(OUT, name + ".ogg")
            subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", ogg],
                           check=True)
            print(f"{name:7s} {len(audio) / SR:5.1f}s -> {os.path.relpath(ogg, ROOT)}")


if __name__ == "__main__":
    main()
