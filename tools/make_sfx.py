#!/usr/bin/env python3
"""Synthesizes every sound effect in assets/sfx (pure Python stdlib + ffmpeg for .ogg encoding).

Usage:  python tools/make_sfx.py            (writes assets/sfx/*.ogg)
        python tools/make_sfx.py --wav DIR  (also keeps the .wav files in DIR, for previewing)

File names match what the game calls with Game.sfx(name, volume_db, pitch), so no code changes
are needed. Tweak a sound by editing its function below and re-running the script.
"""
import math
import os
import random
import shutil
import struct
import subprocess
import sys
import tempfile
import wave

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sfx")
TAU = 2 * math.pi


# ---------------------------------------------------------------- building blocks

def silence(sec):
    return [0.0] * int(sec * SR)


def mix(*tracks):
    n = max(len(t) for t in tracks)
    out = [0.0] * n
    for t in tracks:
        for i, v in enumerate(t):
            out[i] += v
    return out


def offset(track, sec):
    return silence(sec) + track


def gain(track, g):
    return [v * g for v in track]


def env(n, attack, decay_curve=4.0, hold=0.0):
    """Fast attack, exponential-ish decay over n samples."""
    a = max(1, int(attack * SR))
    h = int(hold * SR)
    out = []
    for i in range(n):
        if i < a:
            out.append(i / a)
        elif i < a + h:
            out.append(1.0)
        else:
            t = (i - a - h) / max(1, n - a - h)
            out.append(math.exp(-decay_curve * t) * (1 - t))
    return out


def tone(freq_fn, sec, shape="sine", harmonics=6, vibrato=0.0, vib_rate=6.0):
    """Oscillator with a time-varying frequency freq_fn(t) (t in 0..1).
    Shapes are band-limited (additive) so they sound smooth, not harsh."""
    n = int(sec * SR)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / n
        f = freq_fn(t) * (1 + vibrato * math.sin(TAU * vib_rate * i / SR))
        ph += TAU * f / SR
        if shape == "sine":
            v = math.sin(ph)
        elif shape == "square":
            v = sum(math.sin(ph * k) / k for k in range(1, 2 * harmonics, 2)
                    if f * k < SR / 2.2) * 0.8
        elif shape == "saw":
            v = sum(math.sin(ph * k) / k * (-1) ** (k + 1) for k in range(1, harmonics + 1)
                    if f * k < SR / 2.2) * 0.6
        elif shape == "bell":  # inharmonic partials -> metallic/glassy
            v = (math.sin(ph) + 0.45 * math.sin(ph * 2.76) + 0.25 * math.sin(ph * 5.4)
                 + 0.12 * math.sin(ph * 8.93))
            v *= 0.55
        else:
            raise ValueError(shape)
        out.append(v)
    return out


def noise(sec, seed=1):
    rnd = random.Random(seed)
    return [rnd.uniform(-1, 1) for _ in range(int(sec * SR))]


def lowpass(track, cutoff_fn):
    """One-pole low-pass; cutoff_fn(t) gives Hz over time (t in 0..1)."""
    out, y, n = [], 0.0, len(track)
    for i, x in enumerate(track):
        c = cutoff_fn(i / n)
        a = 1 - math.exp(-TAU * c / SR)
        y += a * (x - y)
        out.append(y)
    return out


def highpass(track, cutoff):
    low = lowpass(track, lambda t: cutoff)
    return [x - l for x, l in zip(track, low)]


def bandpass(track, center_fn, q=2.0):
    """State-variable band-pass with a sweepable centre frequency."""
    out, low, band, n = [], 0.0, 0.0, len(track)
    damp = 1.0 / q
    for i, x in enumerate(track):
        f = 2 * math.sin(math.pi * min(center_fn(i / n), SR / 6) / SR)
        low += f * band
        high = x - low - damp * band
        band += f * high
        out.append(band)
    return out


def shape(track, envelope):
    return [v * e for v, e in zip(track, envelope)]


def soft_clip(track, drive=1.5):
    return [math.tanh(v * drive) / math.tanh(drive) for v in track]


def reverb(track, wet=0.2, room=0.5, tail=0.6):
    """Small Schroeder-style room so sounds don't feel dry and cheap."""
    out = track + silence(tail)
    combs = [(1557, 0.77), (1617, 0.75), (1491, 0.79), (1422, 0.76)]
    acc = [0.0] * len(out)
    for d, fb in combs:
        fb *= 0.75 + 0.25 * room
        buf = [0.0] * len(out)
        for i in range(len(out)):
            buf[i] = out[i] + (buf[i - d] * fb if i >= d else 0.0)
            acc[i] += buf[i] * 0.25
    # one all-pass for diffusion
    d, g = 225, 0.5
    ap = [0.0] * len(acc)
    for i in range(len(acc)):
        xd = acc[i - d] if i >= d else 0.0
        yd = ap[i - d] if i >= d else 0.0
        ap[i] = -g * acc[i] + xd + g * yd
    wet_sig = lowpass(ap, lambda t: 5000)
    return [o + w * wet for o, w in zip(out, wet_sig)]


def note(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def finish(track, peak=0.89):
    # trim trailing near-silence, short fade-out, normalize
    m = max(abs(v) for v in track) or 1.0
    last = len(track) - 1
    while last > 0 and abs(track[last]) < m * 0.002:
        last -= 1
    track = track[: last + 1]
    fade = min(len(track), int(0.01 * SR))
    for k in range(fade):
        track[-1 - k] *= k / fade
    track = highpass(track, 30)  # remove DC / rumble
    m = max(abs(v) for v in track) or 1.0
    return [v / m * peak for v in track]


# ---------------------------------------------------------------- the sounds

def snd_jump():
    sec = 0.22
    body = tone(lambda t: 280 + 520 * (1 - (1 - t) ** 2.5), sec, "square", harmonics=5)
    sub = tone(lambda t: 140 + 260 * t, sec, "sine")
    e = env(int(sec * SR), 0.004, 3.0)
    s = mix(shape(lowpass(body, lambda t: 3500 - 1500 * t), e), gain(shape(sub, e), 0.4))
    return reverb(s, 0.12, tail=0.15)


def snd_throw():
    sec = 0.26
    whoosh = bandpass(noise(sec, 7), lambda t: 600 + 2600 * math.sin(math.pi * t), q=3.0)
    e = [math.sin(math.pi * min(1, i / (sec * SR))) ** 1.5 for i in range(int(sec * SR))]
    swish = tone(lambda t: 900 - 400 * t, sec, "sine")
    s = mix(gain(shape(whoosh, e), 1.6), gain(shape(swish, env(len(e), 0.02, 6)), 0.12))
    return reverb(s, 0.1, tail=0.12)


def snd_hurt():
    sec = 0.34
    a = tone(lambda t: 520 * (1 - 0.55 * t), sec, "saw", harmonics=8, vibrato=0.04, vib_rate=28)
    b = tone(lambda t: 505 * (1 - 0.55 * t), sec, "saw", harmonics=8)
    crunch = lowpass(noise(0.07, 3), lambda t: 2500)
    e = env(int(sec * SR), 0.003, 3.5)
    body = shape(lowpass(mix(a, b), lambda t: 2800 - 1800 * t), e)
    s = soft_clip(mix(gain(body, 0.5), gain(shape(crunch, env(len(crunch), 0.001, 6)), 0.6)), 2.2)
    return reverb(s, 0.12, tail=0.2)


def snd_coin():
    n1 = tone(lambda t: note(83), 0.08, "square", harmonics=4)  # B5
    n2 = tone(lambda t: note(88), 0.42, "square", harmonics=4)  # E6
    sh1 = tone(lambda t: note(95), 0.42, "bell")
    s = mix(shape(n1, env(len(n1), 0.002, 0.5, hold=0.05)),
            offset(shape(n2, env(len(n2), 0.002, 5.0, hold=0.03)), 0.075),
            offset(gain(shape(sh1, env(len(sh1), 0.002, 7.0)), 0.25), 0.075))
    return reverb(lowpass(gain(s, 0.6), lambda t: 6500), 0.18, tail=0.3)


def snd_score():
    # donut pickup: fast rising marimba-like pluck (E6, G#6, B6) with a soft bell sparkle on top
    def pluck(m, sec):
        f = note(m)
        n = int(sec * SR)
        body = [math.sin(TAU * f * i / SR) + 0.35 * math.exp(-i / (0.012 * SR)) * math.sin(TAU * f * 4 * i / SR)
                for i in range(n)]
        return shape(body, env(n, 0.002, 6.0))
    parts = [offset(gain(pluck(m, 0.22), 0.7), k * 0.04) for k, m in enumerate([88, 92, 95])]
    sparkle = tone(lambda t: note(100), 0.3, "bell")
    parts.append(offset(gain(shape(sparkle, env(len(sparkle), 0.002, 7)), 0.18), 0.08))
    return reverb(mix(*parts), 0.18, room=0.6, tail=0.25)


def snd_snow_throw():
    # soft airy whoosh with a light "fff" release, no harsh tone
    sec = 0.24
    n = int(sec * SR)
    air = bandpass(noise(sec, 31), lambda t: 900 + 2200 * math.sin(math.pi * min(1, t * 1.2)), q=1.6)
    e = [math.sin(math.pi * min(1, i / n)) ** 1.2 * (1 - 0.4 * i / n) for i in range(n)]
    fff = highpass(noise(0.06, 32), 4000)
    s = mix(gain(shape(air, e), 1.3), gain(shape(fff, env(len(fff), 0.004, 4)), 0.25))
    return reverb(lowpass(s, lambda t: 6500), 0.08, tail=0.1)


def snd_snow_hit():
    # crunchy "pff" of snow bursting
    sec = 0.18
    crunch = []
    rnd = random.Random(5)
    for i in range(int(sec * SR)):  # sparse crackle grains
        crunch.append(rnd.uniform(-1, 1) if rnd.random() < 0.25 * (1 - i / (sec * SR)) else 0.0)
    crunch = bandpass(crunch, lambda t: 2600 - 1200 * t, q=1.2)
    puff = lowpass(noise(sec, 33), lambda t: 1800 - 1200 * t)
    e = env(int(sec * SR), 0.002, 5)
    thud = tone(lambda t: 160 - 80 * t, 0.08, "sine")
    s = mix(gain(shape(crunch, e), 1.4), gain(shape(puff, e), 0.6), gain(shape(thud, env(len(thud), 0.001, 6)), 0.5))
    return reverb(s, 0.08, tail=0.1)


def snd_snow_pack():
    # hands packing snow: two short muffled crunches
    out = []
    rnd = random.Random(9)
    for k in range(2):
        sec = 0.07
        grains = [rnd.uniform(-1, 1) if rnd.random() < 0.35 else 0.0 for _ in range(int(sec * SR))]
        g = bandpass(grains, lambda t: 1500, q=1.0)
        out = mix(out, offset(shape(g, env(len(g), 0.003, 3)), k * 0.08))
    return reverb(lowpass(out, lambda t: 4000), 0.05, tail=0.05)


def snd_snow_ready():
    # the big snowball is ready: frosty sparkle up an arpeggio
    parts = []
    for k, m in enumerate([79, 84, 88, 91, 96]):
        t = tone(lambda _t, m=m: note(m), 0.35, "bell")
        parts.append(offset(gain(shape(t, env(len(t), 0.002, 6)), 0.5), k * 0.035))
    shimmer = highpass(noise(0.4, 41), 6000)
    shimmer = shape(shimmer, env(len(shimmer), 0.05, 3))
    return reverb(mix(*parts, gain(shimmer, 0.05)), 0.3, room=0.8, tail=0.4)


def snd_snow_big():
    # rolling the giant snowball: heavy low whump + rumbling crunch
    sec = 0.6
    whump = tone(lambda t: 90 - 50 * t, sec, "sine")
    rumble = lowpass(noise(sec, 51), lambda t: 500 - 300 * t)
    rumble = [v * (0.6 + 0.4 * math.sin(TAU * 11 * i / SR)) for i, v in enumerate(rumble)]
    crunch = bandpass(noise(0.15, 52), lambda t: 2000, q=1.5)
    e = env(int(sec * SR), 0.01, 2.5)
    s = mix(gain(shape(whump, e), 1.0), gain(shape(rumble, e), 1.2),
            gain(shape(crunch, env(len(crunch), 0.002, 4)), 0.5))
    return reverb(soft_clip(s, 1.8), 0.15, room=0.6, tail=0.3)


def snd_honk():
    # a car horn: "beep-beeeep", two detuned notes buzzing together
    def horn(sec):
        a = tone(lambda t: 415 * (1 + 0.004 * math.sin(TAU * 7 * t)), sec, "square", harmonics=6)
        b = tone(lambda t: 523 * (1 + 0.004 * math.sin(TAU * 6 * t)), sec, "square", harmonics=6)
        e = env(int(sec * SR), 0.01, 0.6, hold=sec * 0.7)
        return shape(lowpass(mix(a, b), lambda t: 2200), e)
    s = mix(horn(0.12), offset(horn(0.34), 0.17))
    return reverb(soft_clip(s, 1.6), 0.18, room=0.6, tail=0.3)


def snd_type():
    # a soft typewriter tick for the intro text
    sec = 0.04
    click = bandpass(noise(sec, 61), lambda t: 3000, q=2.0)
    body = tone(lambda t: 900, sec, "sine")
    e = env(int(sec * SR), 0.0005, 8)
    return mix(gain(shape(click, e), 1.0), gain(shape(body, e), 0.3))


def snd_blast():
    # the boss's blaster: a charging whine, a fat laser zap and a metal-tearing explosion
    whine = tone(lambda t: 600 + 1800 * t, 0.25, "saw", harmonics=8)
    whine = shape(lowpass(whine, lambda t: 2500 + 3000 * t), [min(1, i / (0.25 * SR)) ** 2 for i in range(int(0.25 * SR))])
    zap = tone(lambda t: 1400 * (1 - 0.8 * t), 0.35, "square", harmonics=7, vibrato=0.05, vib_rate=40)
    zap = shape(lowpass(zap, lambda t: 5000), env(int(0.35 * SR), 0.002, 3))
    boom = tone(lambda t: 30 + 120 * (1 - t) ** 3, 0.9, "sine")
    crack = lowpass(noise(0.6, 71), lambda t: 6000 - 5200 * t)
    metal = bandpass(noise(0.5, 72), lambda t: 2400 - 1400 * t, q=4)
    hit = mix(gain(shape(boom, env(len(boom), 0.002, 3)), 1.2), gain(shape(crack, env(len(crack), 0.001, 4)), 0.9),
              gain(shape(metal, env(len(metal), 0.01, 3)), 0.5))
    s = mix(gain(whine, 0.35), offset(gain(zap, 0.6), 0.22), offset(soft_clip(hit, 2.4), 0.3))
    return reverb(s, 0.25, room=0.8, tail=0.6)


def snd_warn():
    # two short alarm beeps: something is coming along the roof
    def beep(sec):
        b = tone(lambda t: 880, sec, "square", harmonics=5)
        return shape(lowpass(b, lambda t: 3500), env(int(sec * SR), 0.003, 0.5, hold=sec * 0.7))
    return reverb(mix(beep(0.09), offset(beep(0.09), 0.14)), 0.1, tail=0.1)


TRAIN_LOOP = 2.4  # seconds; loops seamlessly in the game


def snd_train():
    # metro rumble with the clack-clack of the wheels over rail joints (seamless loop)
    sec, fade = TRAIN_LOOP, 0.3
    raw = lowpass(noise(sec + fade, 81), lambda t: 260)
    n = int(sec * SR)
    f = min(int(fade * SR), len(raw) - n)
    rumble = raw[:n]
    for i in range(f):  # crossfade the extra tail into the start, so the loop has no seam
        k = i / f
        rumble[i] = rumble[i] * k + raw[n + i] * (1 - k)
    rumble = [v * (0.75 + 0.25 * math.sin(TAU * 5 * i / n)) for i, v in enumerate(rumble)]
    out = gain(rumble, 1.6)

    def clack(seed):
        c = bandpass(noise(0.07, seed), lambda t: 900, q=1.5)
        thump = tone(lambda t: 120 - 40 * t, 0.07, "sine")
        return mix(gain(shape(c, env(len(c), 0.001, 6)), 0.9), gain(shape(thump, env(len(thump), 0.001, 5)), 0.8))
    for k, at in enumerate([0.05, 0.23, 1.25, 1.43]):
        out = mix(out, offset(gain(clack(90 + k), 0.7 if k % 2 else 1.0), at))
    return out[:n]


def snd_select():
    a = tone(lambda t: note(76), 0.06, "square", harmonics=3)
    b = tone(lambda t: note(83), 0.13, "square", harmonics=3)
    s = mix(shape(a, env(len(a), 0.002, 1.5, hold=0.03)),
            offset(shape(b, env(len(b), 0.002, 5.0, hold=0.02)), 0.055))
    return reverb(lowpass(s, lambda t: 5000), 0.15, tail=0.2)


def snd_magic():
    parts = []
    for k, m in enumerate([72, 76, 79, 83, 84, 88, 91]):  # Cmaj7 sparkle upward
        t = tone(lambda _t, m=m: note(m), 0.45, "bell", vibrato=0.004)
        parts.append(offset(gain(shape(t, env(len(t), 0.003, 6)), 0.55), k * 0.045))
    shimmer = bandpass(noise(0.6, 11), lambda t: 6000 + 3000 * t, q=6)
    shimmer = shape(shimmer, [math.sin(math.pi * i / len(shimmer)) for i in range(len(shimmer))])
    pad = tone(lambda t: note(60), 0.6, "sine")
    s = mix(*parts, gain(shimmer, 0.02),gain(shape(pad, env(len(pad), 0.05, 3)), 0.25))
    return reverb(s, 0.35, room=0.8, tail=0.6)


def snd_bump():
    sec = 0.2
    thud = tone(lambda t: 55 + 140 * (1 - t) ** 3, sec, "sine")
    click = lowpass(noise(0.015, 5), lambda t: 3000)
    s = mix(shape(thud, env(int(sec * SR), 0.001, 5)),
            gain(shape(click, env(len(click), 0.0005, 8)), 0.5))
    return reverb(soft_clip(s, 1.8), 0.08, tail=0.12)


def snd_boss_hit():
    sec = 0.5
    boom = tone(lambda t: 40 + 160 * (1 - t) ** 4, sec, "sine")
    crack = lowpass(noise(0.12, 9), lambda t: 6000 - 5000 * t)
    mid = tone(lambda t: 320 * (1 - 0.4 * t), 0.2, "saw", harmonics=10)
    s = mix(gain(shape(boom, env(int(sec * SR), 0.001, 4)), 1.0),
            gain(shape(crack, env(len(crack), 0.0005, 5)), 0.8),
            gain(shape(lowpass(mid, lambda t: 1800), env(len(mid), 0.001, 6)), 0.4))
    return reverb(soft_clip(s, 2.5), 0.18, room=0.7, tail=0.35)


def snd_tamper():
    sec = 0.24
    n = int(sec * SR)
    out, ph, mph = [], 0.0, 0.0
    for i in range(n):  # FM zap sweeping down
        t = i / n
        fc = 1400 * (1 - 0.75 * t)
        mph += TAU * fc * 1.5 / SR
        ph += TAU * (fc + 900 * (1 - t) * math.sin(mph)) / SR
        out.append(math.sin(ph))
    # sample-and-hold "bitcrush" for a digital edge
    hold, crushed, v = 3, [], 0.0
    for i, x in enumerate(out):
        if i % hold == 0:
            v = round(x * 6) / 6
        crushed.append(v)
    s = shape(lowpass(crushed, lambda t: 7000), env(n, 0.002, 3.5))
    return reverb(s, 0.12, tail=0.15)


def snd_glitch():
    rnd = random.Random(42)
    out = []
    for _ in range(6):  # short random bursts of crushed tones / noise
        sec = rnd.uniform(0.012, 0.03)
        f = rnd.choice([220, 440, 880, 1760, 3520]) * rnd.uniform(0.9, 1.1)
        seg = tone(lambda t, f=f: f, sec, "square", harmonics=3)
        if rnd.random() < 0.4:
            seg = mix(gain(seg, 0.5), gain(noise(sec, rnd.randint(1, 999)), 0.5))
        step = rnd.choice([2, 4, 8])
        seg = [seg[i - i % step] for i in range(len(seg))]
        out += shape(seg, env(len(seg), 0.0005, 1.0, hold=sec * 0.6))
        out += silence(rnd.uniform(0.0, 0.012))
    return reverb(lowpass(out, lambda t: 8000), 0.08, tail=0.08)


def snd_ko():
    # sad descending "wah-wah-wah-waaah" brass-ish line
    out = []
    for k, (m, d) in enumerate([(67, 0.18), (66, 0.18), (65, 0.18), (64, 0.55)]):
        last = k == 3
        seg = tone(lambda t, m=m: note(m) * (1 - (0.03 * t if last else 0)), d, "saw",
                   harmonics=10, vibrato=0.012 if last else 0.0, vib_rate=5.5)
        wah = lowpass(seg, lambda t: 500 + 1800 * math.sin(math.pi * min(1, t * 1.4)))
        out = mix(out, offset(shape(wah, env(len(wah), 0.02, 2.0, hold=d * 0.4)), k * 0.19))
    return reverb(gain(out, 0.8), 0.25, room=0.7, tail=0.5)


def snd_victory():
    # short fanfare: G-C-E-G ... C-major chord with a bell top
    seq = [(67, 0.0, 0.14), (72, 0.13, 0.14), (76, 0.26, 0.14), (79, 0.39, 0.22)]
    parts = []
    for m, at, d in seq:
        t = tone(lambda _t, m=m: note(m), d + 0.05, "square", harmonics=5)
        parts.append(offset(shape(lowpass(t, lambda x: 4000), env(len(t), 0.004, 1.5, hold=d * 0.5)), at))
    chord_at, chord_len = 0.62, 1.1
    for m in (60, 64, 67, 72, 76):
        t = tone(lambda _t, m=m: note(m), chord_len, "saw", harmonics=8, vibrato=0.004, vib_rate=5)
        parts.append(offset(gain(shape(lowpass(t, lambda x: 3000 - 1500 * x),
                                       env(len(t), 0.01, 2.5, hold=0.25)), 0.35), chord_at))
    bell = tone(lambda _t: note(84), 0.9, "bell")
    parts.append(offset(gain(shape(bell, env(len(bell), 0.002, 5)), 0.4), chord_at))
    return reverb(mix(*parts), 0.3, room=0.85, tail=0.8)


def snd_disappear():
    sec = 0.6
    sweep = tone(lambda t: 1600 * (1 - 0.8 * t), sec, "bell", vibrato=0.02, vib_rate=14)
    air = bandpass(noise(sec, 21), lambda t: 4000 * (1 - 0.7 * t), q=4)
    e = env(int(sec * SR), 0.005, 2.5)
    s = mix(gain(shape(sweep, e), 0.6), gain(shape(air, e), 0.5))
    return reverb(s, 0.3, room=0.8, tail=0.4)


SOUNDS = {
    "jump": snd_jump, "throw": snd_throw, "hurt": snd_hurt, "coin": snd_coin, "score": snd_score,
    "snow_throw": snd_snow_throw, "snow_hit": snd_snow_hit, "snow_pack": snd_snow_pack,
    "snow_ready": snd_snow_ready, "snow_big": snd_snow_big, "honk": snd_honk, "type": snd_type,
    "blast": snd_blast, "warn": snd_warn, "train": snd_train,
    "select": snd_select, "magic": snd_magic, "bump": snd_bump, "boss_hit": snd_boss_hit,
    "tamper": snd_tamper, "glitch": snd_glitch, "ko": snd_ko, "victory": snd_victory,
    "disappear": snd_disappear,
}


LOOPS = {"train"}  ## sounds the game plays on a loop


# ---------------------------------------------------------------- output

def write_wav(path, track):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v)) * 32767)) for v in track))


def main():
    keep_wav = None
    if "--wav" in sys.argv:
        keep_wav = sys.argv[sys.argv.index("--wav") + 1]
        os.makedirs(keep_wav, exist_ok=True)
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        sys.exit("ffmpeg is needed to encode .ogg files")
    only = [a for a in sys.argv[1:] if a in SOUNDS]
    with tempfile.TemporaryDirectory() as tmp:
        for name, fn in SOUNDS.items():
            if only and name not in only:
                continue
            if name in LOOPS:  # keep the exact length: no trimming, no fade-out
                track = fn()
                m = max(abs(v) for v in track) or 1.0
                track = [v / m * 0.89 for v in track]
            else:
                track = finish(fn())
            wav = os.path.join(keep_wav or tmp, name + ".wav")
            write_wav(wav, track)
            ogg = os.path.join(OUT, name + ".ogg")
            subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-i", wav,
                            "-c:a", "libvorbis", "-q:a", "6", ogg], check=True)
            print(f"{name:10s} {len(track) / SR:5.2f}s -> {os.path.relpath(ogg, ROOT)}")


if __name__ == "__main__":
    main()
