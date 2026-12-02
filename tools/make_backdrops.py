#!/usr/bin/env python3
"""Draws the big ORIGINAL pixel-art scenery (needs Pillow; shares Canvas & helpers with make_pixel_art).

    python tools/make_backdrops.py            -> everything
    python tools/make_backdrops.py traffic    -> level 1 traffic jam only
    python tools/make_backdrops.py intro      -> intro panorama only
    python tools/make_backdrops.py metro      -> boss level metro art only

* traffic - level 1 backdrop strip: a snowy street of pink-tuff apartment blocks, trolleybus wires
            and a jammed lane of cars (sedans, minibus, taxi, trolleybus, SUV) -> assets/xmas/
            traffic_strip.png, plus animated angry people (2-frame sheets) -> assets/traffic/.
            Prints the TrafficJam.PEOPLE anchor list used by scripts/traffic_jam.gd.
* intro   - the opening "video": a snowy city seen from high ground with a twin-peaked mountain,
            a red-and-white TV tower, church domes and a stone terrace -> assets/intro/*.png
            (layers that the intro scene pans past each other for parallax).
* metro   - boss level: carriage interiors, tunnel, rails, outskirts, train roof, girder /
            lamp platforms, roof barrier and the blasted ceiling hole -> assets/metro/*.png
Everything is drawn at 1/4 resolution and saved at 4x, like the rest of the pixel art.
"""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_pixel_art import (INK, ROOT, SKIN, SKIN_SHADE, Canvas, fill_ellipse, fill_poly, inside,  # noqa: E402
                            mix, poly_edge)

TAU_ = 2 * math.pi
SNOW, SNOW_SHADE = (242, 247, 255), (198, 212, 236)
TUFF = [((214, 148, 138), (178, 112, 108), (236, 180, 168)),   # pink tuff: base, shade, light
        ((222, 166, 120), (184, 128, 92), (240, 196, 150)),    # orange tuff
        ((196, 178, 172), (156, 140, 138), (222, 206, 200)),   # grey-pink stone
        ((170, 120, 128), (132, 88, 98), (198, 150, 156))]     # dark rose tuff
WIN_DARK, WIN_LIT, WIN_WARM = (46, 54, 86), (255, 214, 120), (255, 176, 90)
ROAD, ROAD_LIGHT, SLUSH = (84, 86, 100), (104, 106, 122), (150, 156, 174)
ANGRY = (236, 92, 70)


def paste(dst: Canvas, src: Canvas, x: int, y: int) -> None:
    dst.im.alpha_composite(src.im, (max(0, x), max(0, y)), (max(0, -x), max(0, -y)))
    dst.px = dst.im.load()


def save(c: Canvas, rel: str, scale: int = 4) -> None:
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    c.im.resize((c.w * scale, c.h * scale), 0).save(path)


# ----------------------------------------------------------------------------- traffic: buildings

def building(c: Canvas, x0: int, x1: int, top: int, base: int, rnd: random.Random) -> None:
    col, shade, light = rnd.choice(TUFF)
    kind = rnd.choice(["block", "block", "tuff", "old"])
    c.rect(x0, top, x1, base, col)
    c.rect(x1 - 1, top, x1, base, shade)  # right side in shadow
    c.rect(x0, top, x0, base, light)
    if kind == "old":  # pitched snowy roof
        mid = (x0 + x1) / 2
        for y in range(top - 6, top):
            half = (y - (top - 7)) * (x1 - x0) / 12
            c.rect(round(mid - half), y, round(mid + half), y, SNOW if y < top - 3 else SNOW_SHADE)
    else:
        c.rect(x0, top - 1, x1, top, SNOW)  # snow on the flat roof
        c.rect(x0 + 1, top + 1, x1 - 1, top + 1, SNOW_SHADE)
        if kind == "tuff":  # carved cornice
            for x in range(x0, x1 + 1, 2):
                c.dot(x, top + 2, shade)
    # windows: rows of 2x3 (blocks get balconies, tuff gets arches)
    floor_h = 6 if kind != "block" else 5
    y = top + 4
    while y + 4 < base - 4:
        x = x0 + 2
        while x + 2 < x1 - 1:
            lit = rnd.random() < 0.38
            colour = rnd.choice([WIN_LIT, WIN_WARM]) if lit else WIN_DARK
            c.rect(x, y, x + 1, y + 2, colour)
            if kind == "tuff":
                c.dot(x, y - 1, shade)
                c.dot(x + 1, y - 1, shade)
            if kind == "block" and rnd.random() < 0.5:
                c.rect(x - 1, y + 3, x + 2, y + 3, shade)  # balcony slab
                c.dot(x - 1, y + 2, SNOW)  # snow on it
            x += 4
        y += floor_h
    # ground floor: a shop window or a door
    if rnd.random() < 0.6 and x1 - x0 > 12:
        sx = rnd.randint(x0 + 2, x1 - 10)
        c.rect(sx, base - 5, sx + 7, base - 1, WIN_WARM)
        c.rect(sx, base - 7, sx + 7, base - 6, rnd.choice([(40, 120, 70), (160, 40, 50), (40, 70, 150)]))
        for k in range(sx + 1, sx + 7, 2):
            c.dot(k, base - 7, (245, 240, 220))  # sign lettering
    else:
        dx = (x0 + x1) // 2
        c.rect(dx - 1, base - 5, dx + 1, base - 1, shade)


def traffic_strip() -> tuple[Canvas, list]:
    W, H = 256, 83
    c = Canvas(W, H)
    rnd = random.Random(2026)
    base = 57
    x = 0
    while x < W:  # buildings tile the strip edge to edge, so it repeats seamlessly
        w = min(rnd.randint(22, 38), W - x)
        if W - x - w < 14:
            w = W - x
        building(c, x, x + w - 1, base - rnd.randint(28, 52), base, rnd)
        x += w
    c.outline()  # ink only where the rooftops meet the sky
    # far pavement, kerb and snow banks
    c.rect(0, base + 1, W - 1, base + 3, SNOW)
    c.rect(0, base + 4, W - 1, base + 4, SNOW_SHADE)
    for lx in range(20, W, 64):  # street lamps
        c.rect(lx, base - 16, lx, base + 1, (52, 52, 66))
        c.rect(lx, base - 17, lx + 3, base - 17, (52, 52, 66))
        c.rect(lx + 3, base - 16, lx + 4, base - 15, (255, 236, 170))
    # road with slushy tyre tracks
    c.rect(0, base + 5, W - 1, H - 1, ROAD)
    for ty in (base + 9, base + 10, H - 6, H - 5):
        for tx in range(W):
            if (tx * 7 + ty * 3) % 11 < 7:
                c.dot(tx, ty, ROAD_LIGHT)
    for tx in range(0, W, 3):  # snow heaped against the kerb
        c.dot(tx, base + 5, SNOW_SHADE if tx % 2 else SNOW)
    # trolleybus wires across the whole street
    for wy in (34, 36):
        c.rect(0, wy, W - 1, wy, (36, 36, 48))
    # the jam: one packed lane, everybody facing right
    lane = [("sedan", (232, 232, 226)), ("van", (250, 204, 40)), ("taxi", (250, 250, 250)),
            ("trolley", (64, 120, 196)), ("suv", (40, 44, 56)), ("sedan", (176, 40, 44)), ("hatch", (60, 140, 110))]
    people = []
    cx = 3
    bottom = 77
    for kind, colour in lane:
        car, lean = draw_car(kind, colour, rnd)
        paste(c, car, cx - 1, bottom - car.h + 1)
        if kind == "trolley":  # two poles leaning back from the roof up to the wires
            roof = bottom - car.h + 1
            for k in range(roof - 36):
                c.dot(cx + 22 - k // 2, roof - k, (40, 40, 52))
                c.dot(cx + 26 - k // 2, roof - k, (40, 40, 52))
        if lean is not None:
            people.append(("driver", cx + lean[0], bottom - car.h + 1 + lean[1]))
        cx += car.w - 2 + 2
    # exhaust puffs behind a few cars
    for px_ in (36, 140, 214):
        fill_ellipse(c, px_, bottom - 3, 2.5, 1.8, lambda x, y, r: (200, 204, 216) if r > 0.5 else (226, 230, 238))
    # standing people in front of the cars (animated sprites, feet on y = 81)
    for sx in (30, 66, 98, 118, 166, 200, 232):
        people.append(("person", sx, 81))
    return c, people


# ----------------------------------------------------------------------------- traffic: cars

def wheel(c: Canvas, x: int, y: int) -> None:
    fill_ellipse(c, x + 0.5, y + 0.5, 3, 3, lambda px_, py, r: (150, 150, 160) if r < 0.4 else (26, 26, 32))


def window_head(c: Canvas, x: int, y: int, angry: bool = True) -> None:
    c.rect(x, y, x + 2, y + 2, SKIN)
    c.dot(x + 2, y + 1, ANGRY if angry else SKIN_SHADE)
    c.dot(x + 1, y, (60, 40, 30))


def draw_car(kind: str, colour: tuple, rnd: random.Random):
    """Returns (canvas, lean) - lean is where a driver could lean out (x, y in the canvas) or None."""
    dark = mix(colour, (0, 0, 0), 0.35)
    light = mix(colour, (255, 255, 255), 0.35)
    glass, glass_lit = (72, 92, 132), (130, 160, 200)
    lean = None
    if kind in ("sedan", "taxi", "hatch", "suv"):
        w = {"sedan": 30, "taxi": 30, "hatch": 26, "suv": 32}[kind]
        h = 15 if kind == "suv" else 13
        c = Canvas(w + 2, h + 2)
        ox, oy = 1, 1
        body_top = oy + h - 9
        c.rect(ox, body_top, ox + w - 1, oy + h - 4, colour)
        c.rect(ox, body_top, ox + w - 1, body_top, light)
        c.rect(ox, oy + h - 4, ox + w - 1, oy + h - 4, dark)
        cab0 = ox + (5 if kind != "hatch" else 3)
        cab1 = ox + w - (9 if kind != "suv" else 6)
        roof = oy + (0 if kind == "suv" else 1)
        c.rect(cab0 + 1, roof, cab1 - 1, body_top - 1, colour)
        c.rect(cab0 + 2, roof + 1, cab1 - 2, body_top - 1, glass)
        mid = (cab0 + cab1) // 2
        c.rect(mid, roof + 1, mid, body_top - 1, colour)  # pillar
        c.dot(cab0 + 3, roof + 1, glass_lit)
        window_head(c, mid + 2, body_top - 3)
        if rnd.random() < 0.7:
            window_head(c, cab0 + 3, body_top - 3, angry=rnd.random() < 0.5)
        c.rect(cab0 + 1, roof - 1, cab1 - 1, roof - 1, SNOW)  # snow on the roof
        if kind == "taxi":
            c.rect(mid - 2, roof - 3, mid + 2, roof - 2, (250, 200, 40))
            c.dot(mid - 1, roof - 3, INK)
            c.dot(mid + 1, roof - 3, INK)
            c.rect(ox, body_top + 2, ox + w - 1, body_top + 2, (250, 200, 40))
        if kind == "suv":
            c.rect(cab0 + 2, roof - 1, cab1 - 2, roof - 1, (90, 90, 100))  # roof rack
        c.rect(ox + w - 1, body_top + 1, ox + w - 1, body_top + 2, (255, 244, 190))  # headlight
        c.rect(ox, body_top + 1, ox, body_top + 2, (255, 60, 60))  # brake light
        wheel(c, ox + 5, oy + h - 3)
        wheel(c, ox + w - 6, oy + h - 3)
        lean = (mid + 1, roof - 6) if kind in ("sedan", "taxi", "suv") else None
    elif kind == "van":  # yellow minibus
        w, h = 36, 18
        c = Canvas(w + 2, h + 2)
        ox, oy = 1, 1
        c.rect(ox, oy + 1, ox + w - 4, oy + h - 4, colour)
        for y in range(oy + 3, oy + h - 3):  # sloped nose
            c.rect(ox + w - 4, y, ox + w - 4 + min(3, (y - oy - 2) // 2), y, colour)
        c.rect(ox, oy + 1, ox + w - 4, oy + 1, light)
        c.rect(ox + 2, oy + 3, ox + w - 7, oy + 7, glass)
        for k in range(ox + 7, ox + w - 7, 6):
            c.rect(k, oy + 3, k, oy + 7, colour)
        for k in range(ox + 3, ox + w - 9, 6):
            window_head(c, k, oy + 5, angry=rnd.random() < 0.6)
        c.rect(ox + w - 6, oy + 3, ox + w - 3, oy + 7, glass_lit)
        c.rect(ox + w - 6, oy + 8, ox + w - 4, oy + 9, (250, 250, 250))  # route number plate
        c.dot(ox + w - 5, oy + 8, INK)
        c.rect(ox, oy, ox + w - 4, oy, SNOW)
        c.rect(ox, oy + h - 5, ox + w - 1, oy + h - 4, dark)
        c.rect(ox + w - 1, oy + h - 8, ox + w - 1, oy + h - 7, (255, 244, 190))
        c.rect(ox, oy + h - 8, ox, oy + h - 7, (255, 60, 60))
        wheel(c, ox + 6, oy + h - 3)
        wheel(c, ox + w - 8, oy + h - 3)
    else:  # trolleybus
        w, h = 58, 22
        c = Canvas(w + 2, h + 2)
        ox, oy = 1, 1
        c.rect(ox, oy + 1, ox + w - 1, oy + h - 4, (236, 236, 230))
        c.rect(ox, oy + h - 9, ox + w - 1, oy + h - 4, colour)
        c.rect(ox, oy + h - 10, ox + w - 1, oy + h - 10, dark)
        c.rect(ox + 2, oy + 4, ox + w - 3, oy + 10, glass)
        for k in range(ox + 8, ox + w - 3, 7):
            c.rect(k, oy + 4, k, oy + 10, (236, 236, 230))
        for k in range(ox + 4, ox + w - 6, 7):
            window_head(c, k, oy + 7, angry=rnd.random() < 0.5)
        c.rect(ox + w - 4, oy + 3, ox + w - 2, oy + 11, glass_lit)
        c.rect(ox + 20, oy + 12, ox + 24, oy + h - 5, glass)  # door
        c.rect(ox, oy, ox + w - 1, oy, SNOW)
        c.rect(ox + w - 1, oy + h - 8, ox + w - 1, oy + h - 7, (255, 244, 190))
        c.rect(ox, oy + h - 8, ox, oy + h - 7, (255, 60, 60))
        wheel(c, ox + 8, oy + h - 3)
        wheel(c, ox + w - 10, oy + h - 3)
    c.outline()
    return c, lean


# ----------------------------------------------------------------------------- traffic: people

COATS = [(196, 40, 48), (40, 70, 150), (60, 120, 70), (120, 80, 50), (90, 60, 130), (210, 120, 40), (60, 60, 70),
         (30, 120, 140), (150, 30, 90), (110, 110, 120), (200, 170, 60), (40, 40, 44), (170, 90, 60), (80, 140, 200)]
HATS = ["knit", "ushanka", "none", "cap", "knit", "ushanka", "none",
        "cap", "none", "knit", "ushanka", "cap", "none", "knit"]
POSES = ["fist", "point", "both", "fist", "point", "both", "fist",
         "both", "point", "fist", "point", "fist", "both", "point"]


def draw_person(variant: int, frame: int) -> Canvas:
    coat = COATS[variant]
    coat_dark = mix(coat, (0, 0, 0), 0.3)
    hat, pose = HATS[variant], POSES[variant]
    c = Canvas(14, 22)
    o = 1  # margin for the outline

    def r(x0, y0, x1, y1, col):
        c.rect(x0 + o, y0 + o, x1 + o, y1 + o, col)

    def d(x, y, col):
        c.dot(x + o, y + o, col)

    # legs and shoes
    trousers = (44, 46, 62)
    r(4, 15, 5, 18, trousers)
    r(7, 15, 8, 18, trousers)
    r(3, 19, 5, 19, (30, 26, 30))
    r(7, 19, 9, 19, (30, 26, 30))
    # coat
    r(3, 9, 8, 15, coat)
    r(3, 9, 3, 15, coat_dark)
    r(5, 9, 6, 9, (240, 240, 240))  # scarf
    # head (facing right)
    r(4, 3, 8, 8, SKIN)
    r(4, 3, 4, 8, SKIN_SHADE)
    d(7, 5, INK)  # eye
    d(6, 4, INK)  # angry brow
    d(7, 4, INK) if frame == 0 else d(8, 4, INK)
    d(8, 6, ANGRY)  # red, furious cheek
    if frame == 0:
        d(8, 7, (90, 20, 30))  # shouting mouth
    else:
        r(7, 7, 8, 8, (90, 20, 30))  # wide open
    # hat / hair
    if hat == "knit":
        r(4, 1, 8, 3, (220, 60, 60) if variant % 2 else (240, 200, 60))
        d(6, 0, (250, 250, 250))
    elif hat == "ushanka":
        r(3, 1, 9, 3, (110, 76, 50))
        r(3, 4, 3, 6, (110, 76, 50))
    elif hat == "cap":
        r(4, 2, 8, 3, (40, 40, 50))
        r(8, 3, 10, 3, (40, 40, 50))
    else:
        r(4, 2, 8, 3, (52, 36, 30))
    # arms
    sleeve = coat
    if pose in ("fist", "both"):
        if frame == 0:
            r(9, 3, 10, 9, sleeve)
            r(9, 1, 10, 2, SKIN)
        else:
            for k, (ax, ay) in enumerate([(9, 9), (9, 8), (10, 7), (10, 6), (11, 5), (11, 4)]):
                d(ax, ay, sleeve)
                d(ax - 1 if k < 2 else ax, ay, sleeve)
            r(11, 2, 12, 3, SKIN)
    elif pose == "point":
        yy = 9 if frame == 0 else 8
        r(9, yy, 11, yy + 1, sleeve)
        d(12, yy, SKIN)
        r(12, yy + 1, 12, yy + 1, SKIN)
    if pose == "both":
        if frame == 0:
            r(1, 3, 2, 9, sleeve)
            r(1, 1, 2, 2, SKIN)
        else:
            for ax, ay in [(2, 9), (2, 8), (1, 7), (1, 6), (0, 5), (0, 4)]:
                d(ax, ay, sleeve)
            r(0, 2, 1, 3, SKIN)
    else:
        r(2, 9, 2, 13, coat_dark)
        d(2, 14, SKIN)
    c.outline()
    return c


def draw_driver(variant: int, frame: int) -> Canvas:
    """A driver's head and fist poking out of the car window."""
    c = Canvas(12, 11)
    hat = ["ushanka", "none", "knit"][variant % 3]
    c.rect(2, 4, 6, 9, SKIN)
    c.rect(2, 4, 2, 9, SKIN_SHADE)
    c.dot(5, 6, INK)
    c.dot(4, 5, INK)
    c.dot(5 if frame == 0 else 6, 5, INK)
    c.dot(6, 7, ANGRY)
    c.dot(6, 8, (90, 20, 30)) if frame == 0 else c.rect(5, 8, 6, 9, (90, 20, 30))
    if hat == "ushanka":
        c.rect(1, 2, 7, 4, (110, 76, 50))
    elif hat == "knit":
        c.rect(2, 2, 6, 4, (60, 110, 200))
        c.dot(4, 1, (250, 250, 250))
    else:
        c.rect(2, 3, 6, 4, (52, 36, 30))
    if frame == 0:
        c.rect(7, 3, 8, 8, COATS[variant])
        c.rect(7, 1, 8, 2, SKIN)
    else:
        for ax, ay in [(7, 8), (7, 7), (8, 6), (8, 5), (9, 4), (9, 3)]:
            c.dot(ax, ay, COATS[variant])
        c.rect(9, 1, 10, 2, SKIN)
    c.outline()
    return c


def sheet(frames: list[Canvas]) -> Canvas:
    c = Canvas(sum(f.w for f in frames), max(f.h for f in frames))
    x = 0
    for f in frames:
        paste(c, f, x, 0)
        x += f.w
    return c


def make_traffic() -> None:
    strip, people = traffic_strip()
    save(strip, "assets/xmas/traffic_strip.png")
    for v in range(len(COATS)):
        save(sheet([draw_person(v, 0), draw_person(v, 1)]), f"assets/traffic/person_{v}.png")
    for v in range(3):
        save(sheet([draw_driver(v, 0), draw_driver(v, 1)]), f"assets/traffic/driver_{v}.png")
    print("TrafficJam.PEOPLE (kind, x, y in strip pixels at 4x):")
    print("[" + ", ".join(f'["{k}", {x * 4}, {y * 4}]' for k, x, y in people) + "]")


# ----------------------------------------------------------------------------- intro panorama

def make_mountain() -> Canvas:
    """Twin snowy peaks: a big broad volcano on the right, a smaller sharp cone on the left, with a
    smooth snow line, ridges running down from the summits and a hazy base."""
    W, H = 340, 112
    c = Canvas(W, H)
    rock, rock_shade, rock_light = (124, 118, 166), (98, 92, 138), (150, 142, 184)
    snow_lit, snow, snow_shade = (255, 236, 234), (236, 230, 246), (190, 190, 224)
    big = (214, 12, 170, 0.80)   # peak x, summit y, half width, slope curve (<1: broad shoulders)
    small = (96, 50, 72, 1.0)

    def height(x, peak):
        px_, top, half, curve = peak
        d = min(1.0, abs(x - px_) / half)
        return top + (H - top) * d ** curve

    def snowline(x, on_big):
        wave = math.sin(x * 0.09) * 3 + math.sin(x * 0.23 + 1.3) * 1.6 + math.sin(x * 0.51) * 0.8
        return (0.52 if on_big else 0.42) + wave / 60

    rnd = random.Random(5)
    ridges = []  # (peak, angle offset) - gullies the snow outlines
    for peak in (big, small):
        for _ in range(9 if peak is big else 5):
            ridges.append((peak, rnd.uniform(-0.85, 0.85), rnd.uniform(0.35, 0.8)))
    for x in range(W):
        y_big, y_small = height(x, big), height(x, small)
        for y in range(int(min(y_big, y_small)), H):
            on_big = y_big <= y_small
            peak = big if on_big else small
            px_, top, half, _ = peak
            depth = (y - top) / (H - top)
            lit = (px_ - x) + rnd.uniform(-1.0, 1.0) * (2 + depth * 10) > 0  # soft, dithered terminator
            line = snowline(x, on_big)
            gully = False
            for rp, slope, length in ridges:
                if rp is peak and depth < length:
                    rx = rp[0] + slope * (y - rp[1]) * 1.6
                    if abs(x - rx) < 0.6:
                        gully = True
            if depth < line:
                col = snow_lit if lit else snow
                if gully or (not lit and depth > line * 0.75):
                    col = snow_shade if not lit else snow
            elif depth < line + 0.05 and rnd.random() < 0.5:
                col = snow if lit else snow_shade  # ragged edge of the snow
            else:
                col = rock_light if lit else rock_shade
                if gully:
                    col = rock if lit else (84, 78, 122)
            fade = max(0.0, (y - H * 0.6) / (H * 0.4))  # base fades into the evening haze
            c.dot(x, y, (*col, int(255 * (1 - fade * 0.88))))
    return c


def city_layer(W: int, H: int, seed: int, near: bool) -> Canvas:
    c = Canvas(W, H)
    rnd = random.Random(seed)
    x = 0
    sky_haze = (120, 96, 140)
    while x < W:
        w = rnd.randint(8, 16) if not near else rnd.randint(16, 30)
        top = rnd.randint(H // 3, H - 14) if not near else rnd.randint(H // 4, H // 2 + 6)
        col, shade, light = rnd.choice(TUFF)
        if not near:  # distance: towards the hazy purple
            col, shade, light = (mix(col, sky_haze, 0.55), mix(shade, sky_haze, 0.55), mix(light, sky_haze, 0.5))
        c.rect(x, top, x + w - 1, H - 1, col)
        c.rect(x + w - 1, top, x + w - 1, H - 1, shade)
        c.rect(x, top, x + w - 1, top, SNOW if near else (220, 214, 236))
        step_y = 4 if near else 3
        for wy in range(top + 3, H - 2, step_y):
            for wx in range(x + 2, x + w - 2, 3 if near else 2):
                if rnd.random() < (0.42 if near else 0.3):
                    c.dot(wx, wy, rnd.choice([WIN_LIT, WIN_WARM, (255, 240, 200)]))
                    if near:
                        c.dot(wx, wy + 1, rnd.choice([WIN_LIT, WIN_WARM]))
                elif near:
                    c.rect(wx, wy, wx, wy + 1, mix(col, (40, 40, 70), 0.5))
        x += w
    return c


def church(c: Canvas, cx: int, base: int, size: float, colours) -> None:
    """An original church silhouette: body, drum and a conical snowy roof with a cross."""
    col, shade, light = colours
    bw, bh = int(14 * size), int(10 * size)
    c.rect(cx - bw, base - bh, cx + bw, base, col)
    c.rect(cx + bw - 1, base - bh, cx + bw, base, shade)
    for k in (-1, 1):  # gable roofs
        for y in range(int(5 * size)):
            c.rect(cx - bw + y * 2 * (k < 0), base - bh - y, cx + bw - y * 2 * (k > 0), base - bh - y, SNOW_SHADE)
    dw, dh = int(5 * size), int(9 * size)
    c.rect(cx - dw, base - bh - dh, cx + dw, base - bh, light)
    c.rect(cx + dw - 1, base - bh - dh, cx + dw, base - bh, shade)
    for wy in range(base - bh - dh + 2, base - bh - 1, 3):
        c.dot(cx - 1, wy, WIN_WARM)
        c.dot(cx + 1, wy, WIN_WARM)
    cone = int(9 * size)
    for y in range(cone):
        half = y * dw / cone
        c.rect(round(cx - half), base - bh - dh - cone + y, round(cx + half), base - bh - dh - cone + y,
               SNOW if y < cone * 0.7 else SNOW_SHADE)
    top = base - bh - dh - cone
    c.rect(cx, top - 4, cx, top - 1, (230, 200, 120))
    c.rect(cx - 1, top - 3, cx + 1, top - 3, (230, 200, 120))


def tv_tower(c: Canvas, cx: int, base: int, height: int) -> None:
    """A tall red-and-white lattice tower with blinking-light platforms."""
    for y in range(height):
        yy = base - y
        half = max(1, int((1 - y / height) ** 1.6 * 9))
        band = (y // 6) % 2 == 0
        colour = (214, 50, 50) if band else (240, 236, 236)
        c.dot(cx - half, yy, colour)
        c.dot(cx + half, yy, colour)
        if y % 3 == 0:  # lattice
            for x in range(cx - half, cx + half + 1):
                if (x + y) % 2 == 0:
                    c.dot(x, yy, colour)
    for frac in (0.45, 0.7):
        y = base - int(height * frac)
        c.rect(cx - 4, y, cx + 4, y + 1, (240, 236, 236))
        c.dot(cx - 4, y - 1, (255, 80, 80))
        c.dot(cx + 4, y - 1, (255, 80, 80))
    c.rect(cx, base - height - 8, cx, base - height, (230, 230, 230))
    c.dot(cx, base - height - 9, (255, 60, 60))


def make_city_far() -> Canvas:
    c = city_layer(340, 84, 11, near=False)
    tv_tower(c, 286, 60, 58)  # on its hill on the right
    fill_ellipse(c, 286, 66, 28, 9, lambda x, y, r: (84, 70, 110) if y > 60 else None)
    church(c, 70, 56, 0.8, [mix(col, (120, 96, 140), 0.5) for col in TUFF[0]])
    church(c, 176, 58, 0.7, [mix(col, (120, 96, 140), 0.5) for col in TUFF[2]])
    return c


def make_city_near() -> Canvas:
    c = city_layer(340, 92, 23, near=True)
    church(c, 128, 60, 1.4, TUFF[1])
    for x in range(0, 340, 11):  # snowy trees along the boulevard
        if not 96 <= x <= 160:
            fill_ellipse(c, x + 4, 80, 5, 7, lambda px_, py, r: SNOW if py < 77 else ((44, 80, 70) if r < 0.8 else (30, 56, 50)))
            c.rect(x + 4, 86, x + 4, 91, (60, 44, 40))
    c.outline()
    return c


def pine(c: Canvas, cx: int, base: int, height: int) -> None:
    for y in range(height):
        half = int((y / height) * height * 0.32) + 1
        yy = base - height + y
        for x in range(cx - half, cx + half + 1):
            edge = abs(x - cx) >= half - 1
            snowy = (y % 6 < 2 and edge) or (y < 3)
            c.dot(x, yy, SNOW if snowy else ((36, 76, 60) if x < cx else (24, 54, 46)))
    c.rect(cx - 1, base, cx + 1, base + 4, (70, 50, 40))


def make_terrace() -> Canvas:
    """The high ground the camera stands on: a snowy stone terrace with a balustrade and pines."""
    W, H = 340, 74
    c = Canvas(W, H)
    stone, stone_shade, stone_light = (224, 206, 180), (182, 162, 138), (244, 232, 214)
    rail_y = 40
    c.rect(0, rail_y + 9, W - 1, H - 1, SNOW)  # snowy terrace floor
    for x in range(0, W, 2):
        c.dot(x, rail_y + 10 + (x // 2) % 3, SNOW_SHADE)
    c.rect(0, rail_y, W - 1, rail_y + 2, stone_light)  # handrail with snow on top
    c.rect(0, rail_y - 1, W - 1, rail_y - 1, SNOW)
    c.rect(0, rail_y + 8, W - 1, rail_y + 9, stone_shade)
    for x in range(2, W, 6):  # balusters
        c.rect(x, rail_y + 3, x + 2, rail_y + 7, stone)
        c.rect(x + 2, rail_y + 3, x + 2, rail_y + 7, stone_shade)
        c.dot(x + 1, rail_y + 5, stone_shade)
    # stairs going down in the middle (the balustrade opens there)
    c.rect(150, rail_y - 1, 190, rail_y + 9, (0, 0, 0, 0))
    for i, y in enumerate(range(rail_y, H)):
        c.rect(150 - i // 2, y, 190 + i // 2, y, stone_light if i % 3 else stone_shade)
        if i % 3 == 0:
            c.rect(150 - i // 2, y, 190 + i // 2, y, SNOW)
    for px_ in (146, 192):  # posts with lanterns
        c.rect(px_, rail_y - 10, px_ + 1, rail_y + 8, (52, 52, 66))
        c.rect(px_ - 1, rail_y - 13, px_ + 2, rail_y - 11, (255, 226, 150))
    pine(c, 18, rail_y + 8, 46)
    pine(c, 40, rail_y + 10, 34)
    pine(c, 310, rail_y + 9, 48)
    pine(c, 288, rail_y + 11, 30)
    c.outline()
    return c


def make_intro() -> None:
    save(make_mountain(), "assets/intro/mountain.png")
    save(make_city_far(), "assets/intro/city_far.png")
    save(make_city_near(), "assets/intro/city_near.png")
    save(make_terrace(), "assets/intro/terrace.png")


# ----------------------------------------------------------------------------- metro (boss level)
# ORIGINAL metro art for the two-stage boss level: carriage interiors (cut-away side view, windows
# left transparent so the tunnel / city shows through), the tunnel wall, the rails, the snowy
# outskirts seen from the train roof, the roof itself, debris that flies past, and the blasted hole.
CAR_BODY, CAR_BODY_DARK, CAR_BODY_LIGHT = (86, 140, 196), (60, 104, 156), (130, 178, 222)
CAR_STRIPE = (238, 226, 190)
ROOF, ROOF_DARK, ROOF_LIGHT = (128, 138, 160), (92, 100, 122), (172, 182, 200)
WALL, WALL_DARK, WALL_LIGHT = (218, 204, 172), (184, 168, 138), (236, 226, 202)
SEAT, SEAT_DARK, SEAT_LIGHT = (152, 58, 50), (110, 38, 36), (186, 86, 70)
CHROME, CHROME_LIGHT = (176, 182, 196), (236, 240, 248)
RUBBER = (46, 46, 56)
GLASS = (170, 210, 255, 34)
IRON, IRON_DARK, IRON_LIGHT = (138, 92, 64), (96, 62, 44), (176, 124, 88)
SKY_TOP, SKY_LOW = (10, 14, 38), (38, 46, 92)

CAR_W, CAR_H = 384, 105
DOORS = [40, 136, 232, 328]  # left edge of each 26-px double door


def metro_car(end: str, seed: int) -> Canvas:
    """One carriage, 384x105 low-res (1536x420): roof shell, ceiling lights, ads, windows, doors,
    empty benches (the game seats the passengers on them), poles and straps, floor and bogies. `end` = "rear" draws the
    end wall on the left, "cab" the driver's cab wall on the right."""
    c = Canvas(CAR_W, CAR_H)
    rnd = random.Random(seed)
    W = CAR_W
    # roof shell (outside, seen in the cut-away) and the ceiling inside
    c.rect(0, 0, W - 1, 9, ROOF)
    c.rect(0, 0, W - 1, 0, ROOF_LIGHT)
    c.rect(0, 7, W - 1, 9, CAR_BODY)
    for x in range(4, W, 8):
        c.rect(x, 1, x, 6, ROOF_DARK)  # ribs
    for vx in (60, 180, 300):
        c.rect(vx, 1, vx + 18, 5, ROOF_DARK)  # roof vents
        c.rect(vx + 1, 2, vx + 17, 2, ROOF_LIGHT)
    c.rect(0, 10, W - 1, 16, (206, 206, 196))
    for lx in range(14, W - 20, 30):  # fluorescent tubes
        c.rect(lx, 12, lx + 18, 14, (255, 252, 230))
        c.rect(lx - 1, 15, lx + 19, 15, (180, 180, 170))
    # ad strip above the windows (route map in the middle)
    c.rect(0, 17, W - 1, 22, WALL_LIGHT)
    ad_colours = [(204, 60, 60), (60, 120, 200), (240, 190, 60), (70, 160, 100), (150, 80, 170)]
    for ax in range(6, W - 20, 24):
        if any(d - 2 <= ax <= d + 28 for d in DOORS):
            continue
        c.rect(ax, 18, ax + 18, 21, rnd.choice(ad_colours))
        for k in range(ax + 2, ax + 16, 3):
            c.dot(k, 19 + (k % 2), (250, 248, 236))
    c.rect(170, 18, 214, 21, (250, 250, 244))  # route map
    c.rect(172, 19, 212, 19, (220, 40, 40))
    for k in range(172, 213, 6):
        c.dot(k, 20, (40, 40, 60))
    # window band: wall panels with transparent windows
    c.rect(0, 23, W - 1, 54, WALL)
    for wx in range(8, W - 12, 24):
        if any(d - 6 <= wx <= d + 28 for d in DOORS):
            continue
        c.rect(wx - 1, 25, wx + 16, 50, RUBBER)
        c.rect(wx, 26, wx + 15, 49, GLASS)
        c.rect(wx, 37, wx + 15, 37, RUBBER)  # the window's top vent section
    c.rect(0, 51, W - 1, 54, WALL_LIGHT)
    c.rect(0, 55, W - 1, 64, WALL_DARK)
    # benches between the doors, with passengers sitting on some seats
    sections = [(0, DOORS[0] - 2)] + [(DOORS[i] + 28, DOORS[i + 1] - 2) for i in range(3)] + [(DOORS[3] + 28, W - 1)]
    for x0, x1 in sections:
        x0, x1 = x0 + 4, x1 - 4
        c.rect(x0, 62, x1, 72, SEAT)
        c.rect(x0, 62, x1, 62, SEAT_LIGHT)
        for k in range(x0 + 5, x1, 6):
            c.rect(k, 63, k, 71, SEAT_DARK)  # cushion seams
        c.rect(x0, 72, x1, 75, SEAT_LIGHT)
        c.rect(x0, 76, x1, 76, SEAT_DARK)
        c.rect(x0, 77, x1, 84, (92, 88, 94))
        for k in range(x0 + 2, x1 - 1, 3):
            c.rect(k, 79, k + 1, 82, (70, 66, 72))  # heater grille
        # seated passengers are detailed sprites placed by the game (tools/make_metro_people.py)
    # doors (full height) with windows, then poles and straps
    for d in DOORS:
        c.rect(d, 17, d + 26, 84, (196, 188, 170))
        c.rect(d + 13, 17, d + 13, 84, RUBBER)
        for leaf in (d + 2, d + 15):
            c.rect(leaf, 26, leaf + 9, 50, RUBBER)
            c.rect(leaf + 1, 27, leaf + 8, 49, GLASS)
        c.rect(d + 3, 60, d + 10, 61, (240, 196, 40))  # "mind the doors" stickers
        c.rect(d + 16, 60, d + 23, 61, (240, 196, 40))
        for px_ in (d - 4, d + 30):
            c.rect(px_, 17, px_ + 1, 84, CHROME)
            c.rect(px_, 17, px_, 84, CHROME_LIGHT)
    c.rect(0, 19, W - 1, 19, CHROME)  # handrail under the ceiling
    for sx in range(6, W, 8):
        if not any(d <= sx <= d + 26 for d in DOORS):
            c.rect(sx, 20, sx, 22, (60, 60, 70))
            c.rect(sx - 1, 23, sx + 1, 24, (230, 230, 220))  # strap handle
    # floor and the outside of the car under it
    c.rect(0, 85, W - 1, 90, (112, 112, 120))
    for x in range(0, W, 3):
        c.dot(x, 86, (132, 132, 140))
        c.dot(x + 1, 88, (96, 96, 104))
    c.rect(0, 91, W - 1, 96, CAR_BODY)
    c.rect(0, 93, W - 1, 93, CAR_STRIPE)
    c.rect(0, 96, W - 1, 96, CAR_BODY_DARK)
    for bx in (60, 324):  # bogies
        c.rect(bx - 26, 97, bx + 26, 99, (40, 40, 48))
        for wx in (bx - 16, bx + 16):
            fill_ellipse(c, wx + 0.5, 100.5, 4, 4, lambda x, y, r: (150, 150, 160) if r < 0.35 else (30, 30, 36))
    # ends of the train
    if end == "rear":
        c.rect(0, 10, 5, 84, WALL_DARK)
        c.rect(1, 28, 4, 50, GLASS)
    else:
        c.rect(W - 8, 10, W - 1, 84, (120, 128, 146))
        c.rect(W - 6, 26, W - 2, 46, RUBBER)
        c.rect(W - 5, 27, W - 3, 45, GLASS)
        c.rect(W - 7, 60, W - 2, 62, (220, 40, 40))  # emergency handle
    return c


def seated(c: Canvas, x: int, rnd: random.Random) -> None:
    """A passenger sitting on the bench (static), some of them grumpy."""
    coat = rnd.choice([(196, 40, 48), (40, 70, 150), (60, 120, 70), (120, 80, 50), (90, 60, 130), (60, 60, 70)])
    c.rect(x, 63, x + 5, 72, coat)
    c.rect(x + 1, 56, x + 4, 61, SKIN)
    c.dot(x + 3, 58, INK)
    if rnd.random() < 0.5:
        c.dot(x + 4, 59, ANGRY)
    hat = rnd.random()
    if hat < 0.4:
        c.rect(x, 55, x + 5, 56, (110, 76, 50))
    elif hat < 0.7:
        c.rect(x + 1, 55, x + 4, 56, (52, 36, 30))
    c.rect(x + 1, 73, x + 4, 80, (44, 46, 62))
    c.rect(x + 1, 81, x + 4, 81, (30, 26, 30))


def gangway() -> Canvas:
    """The rubber bellows between the two carriages (12x105 low-res)."""
    c = Canvas(12, CAR_H)
    c.rect(0, 2, 11, 9, ROOF_DARK)
    c.rect(0, 10, 11, 90, (64, 62, 70))
    for x in range(0, 12, 2):
        c.rect(x, 10, x, 90, (44, 42, 50))
    c.rect(0, 85, 11, 90, (112, 112, 120))
    return c


def tunnel() -> Canvas:
    """Concrete tunnel wall rushing past: ribs, cable bundles and lamps (tiles every 256 px)."""
    W, H = 256, 180
    c = Canvas(W, H)
    rnd = random.Random(31)
    for y in range(H):
        for x in range(W):
            base = 30 + (y * 7 // H)
            c.dot(x, y, (base + rnd.randint(0, 4), base + rnd.randint(0, 4), base + 10 + rnd.randint(0, 4)))
    for x in range(0, W, 32):  # segment ribs
        c.rect(x, 0, x + 2, H - 1, (54, 54, 66))
        c.rect(x + 3, 0, x + 3, H - 1, (24, 24, 32))
    for y in (30, 33, 36, 150, 153):  # cable bundles
        c.rect(0, y, W - 1, y, (16, 16, 22))
        c.rect(0, y + 1, W - 1, y + 1, (60, 58, 66))
    for lx in range(16, W, 64):  # lamps with a halo
        for ly in (44, 106):
            fill_ellipse(c, lx + 3, ly + 1, 10, 6, lambda x, y, r: (70, 66, 60) if r > 0.6 else (110, 102, 84))
            c.rect(lx, ly, lx + 6, ly + 2, (255, 244, 200))
    return c


def track() -> Canvas:
    """Rails and sleepers under the train (256x8 low-res, tiles)."""
    c = Canvas(256, 8)
    c.rect(0, 0, 255, 7, (40, 36, 40))
    for x in range(0, 256, 8):
        c.rect(x, 3, x + 4, 7, (86, 64, 50))
    c.rect(0, 2, 255, 3, (170, 170, 180))
    c.rect(0, 2, 255, 2, (220, 220, 230))
    return c


def roof_far() -> Canvas:
    """Distant snowy hills with village lights, seen from the speeding train (tiles every 256)."""
    W, H = 256, 64
    c = Canvas(W, H)
    rnd = random.Random(41)
    for x in range(W):
        top = 30 + 8 * math.sin(TAU_ * x / W) + 5 * math.sin(TAU_ * 3 * x / W + 1.0) + 2 * math.sin(TAU_ * 7 * x / W)
        for y in range(int(top), H):
            depth = (y - top) / (H - top)
            col = mix((150, 156, 196), (76, 80, 122), min(1.0, depth * 1.6))
            if y - top < 2:
                col = (210, 214, 240)  # snowy crest
            c.dot(x, y, col)
    for _ in range(90):  # village lights
        x, y = rnd.randrange(W), rnd.randint(40, H - 2)
        if c.px[x, y][3]:
            c.dot(x, y, rnd.choice([WIN_LIT, WIN_WARM, (255, 240, 200)]))
    return c


def roof_near() -> Canvas:
    """The snowy embankment right next to the track: fence, posts, pines (tiles every 256)."""
    W, H = 256, 40
    c = Canvas(W, H)
    c.rect(0, 22, W - 1, H - 1, SNOW)
    for x in range(W):
        c.dot(x, 22 + int(1.5 * math.sin(TAU_ * 4 * x / W)), SNOW_SHADE)
    for x in range(0, W, 16):  # fence posts and wires
        c.rect(x, 12, x + 1, 24, (60, 56, 64))
        c.dot(x, 11, SNOW)
    for y in (14, 18):
        c.rect(0, y, W - 1, y, (80, 76, 86))
    for px_ in (40, 150, 222):
        pine(c, px_, 24, 22)
    for lx in (96, 200):  # trackside lamp posts
        c.rect(lx, 2, lx, 24, (50, 50, 60))
        c.rect(lx, 2, lx + 3, 2, (50, 50, 60))
        c.rect(lx + 3, 3, lx + 4, 4, (255, 236, 170))
    return c


def train_roof() -> Canvas:
    """The roof you fight on (320x40 low-res = the arena width), with lit windows below it, the
    gap between two cars, and the hole you climbed out of."""
    W, H = 320, 40
    c = Canvas(W, H)
    c.rect(0, 0, W - 1, 3, ROOF)
    c.rect(0, 0, W - 1, 0, ROOF_LIGHT)
    for x in range(3, W, 7):
        c.dot(x, 1, ROOF_DARK)  # rivets
    c.rect(0, 4, W - 1, 7, ROOF_DARK)
    c.rect(0, 8, W - 1, H - 1, CAR_BODY)
    c.rect(0, 8, W - 1, 8, CAR_BODY_LIGHT)
    c.rect(0, 22, W - 1, 23, CAR_STRIPE)
    rnd = random.Random(7)
    for wx in range(6, W - 10, 16):
        c.rect(wx, 11, wx + 10, 19, RUBBER)
        c.rect(wx + 1, 12, wx + 9, 18, (255, 224, 150))
        for k in range(wx + 2, wx + 9, 3):  # passengers' heads in the lit windows
            if rnd.random() < 0.6:
                c.rect(k, 15, k + 1, 18, (60, 40, 50))
    c.rect(0, 30, W - 1, 30, CAR_BODY_DARK)
    gx = 196  # gap between the two cars: rubber bellows
    c.rect(gx, 2, gx + 7, H - 1, (54, 52, 60))
    for x in range(gx, gx + 8, 2):
        c.rect(x, 2, x, H - 1, (36, 34, 42))
    c.rect(gx, 0, gx + 7, 1, ROOF_DARK)
    hx = 55  # the hole the hero climbed out of: torn, glowing metal
    for x in range(hx - 6, hx + 7):
        depth = 4 - abs(x - hx) // 2
        c.rect(x, 0, x, max(0, depth), (255, 180, 90) if abs(x - hx) < 3 else (60, 40, 40))
    for x in (hx - 7, hx + 7):
        c.dot(x, 0, (255, 140, 60))
    return c


def girder() -> Canvas:
    """A rusty iron I-beam (48x10 low-res) with snow on top: a floating platform."""
    c = Canvas(50, 12)
    o = 1
    c.rect(o, o + 1, o + 47, o + 2, IRON_LIGHT)
    c.rect(o, o, o + 47, o, SNOW)
    c.rect(o + 2, o + 3, o + 45, o + 7, IRON)
    for x in range(o + 4, o + 45, 6):  # bracing and rivets
        c.dot(x, o + 4, IRON_DARK)
        c.dot(x + 1, o + 5, IRON_DARK)
        c.dot(x + 2, o + 6, IRON_DARK)
        c.dot(x + 3, o + 3, IRON_LIGHT)
    c.rect(o, o + 8, o + 47, o + 9, IRON_DARK)
    c.outline()
    return c


def lamp_fixture() -> Canvas:
    """A tunnel lamp hanging on two chains (32x20 low-res); its box is a small platform."""
    c = Canvas(34, 22)
    for cx in (5, 28):  # chains
        for y in range(0, 12, 2):
            c.dot(cx, y, (120, 124, 136))
            c.dot(cx, y + 1, (80, 84, 96))
    c.rect(1, 12, 32, 13, (150, 154, 170))
    c.rect(1, 12, 32, 12, SNOW)
    c.rect(1, 14, 32, 17, (80, 84, 96))
    c.rect(4, 18, 29, 20, (255, 240, 180))
    c.rect(6, 19, 27, 19, (255, 255, 236))
    c.outline()
    return c


def barrier() -> Canvas:
    """A low iron barrier with hazard stripes (14x20 low-res): it slides along the roof."""
    c = Canvas(16, 22)
    o = 1
    for x in (o, o + 12):
        c.rect(x, o + 2, x + 1, o + 19, IRON)
        c.rect(x, o + 2, x, o + 19, IRON_LIGHT)
    for i in range(12):  # cross bracing
        c.dot(o + 1 + i, o + 8 + i // 2, IRON_DARK)
        c.dot(o + 12 - i, o + 8 + i // 2, IRON_DARK)
    for x in range(o, o + 14):  # yellow-black band
        c.rect(x, o + 2, x, o + 5, (250, 200, 40) if (x // 2) % 2 == 0 else (30, 28, 30))
    c.rect(o, o + 1, o + 13, o + 1, SNOW)
    c.outline()
    return c


def ceiling_hole() -> Canvas:
    """The blasted hole in the carriage roof (36x17 low-res): night sky inside torn, glowing metal."""
    W, H = 38, 18
    c = Canvas(W, H)
    rnd = random.Random(3)
    edge = [rnd.uniform(0, 3) for _ in range(W)]
    for x in range(W):
        half = W / 2 - 1
        open_w = 1 - ((x - W / 2 + 0.5) / half) ** 2
        if open_w <= 0:
            continue
        for y in range(H):
            inside = 1 + edge[x] < y < H - 2 - edge[(x * 3) % W] * 0.6 and open_w > 0.12
            if inside:
                c.dot(x, y, mix(SKY_TOP, SKY_LOW, y / H))
            elif y < H - 1:
                c.dot(x, y, (255, 150, 60) if rnd.random() < 0.5 else (90, 60, 56))
    for _ in range(6):  # stars / snowflakes seen through it
        x, y = rnd.randint(8, W - 9), rnd.randint(5, H - 6)
        if c.px[x, y][:3] != (0, 0, 0):
            c.dot(x, y, (230, 236, 255))
    return c


def make_metro() -> None:
    save(metro_car("rear", 101), "assets/metro/car_rear.png")
    save(metro_car("cab", 202), "assets/metro/car_cab.png")
    save(gangway(), "assets/metro/gangway.png")
    save(tunnel(), "assets/metro/tunnel.png")
    save(track(), "assets/metro/track.png")
    save(roof_far(), "assets/metro/roof_far.png")
    save(roof_near(), "assets/metro/roof_near.png")
    save(train_roof(), "assets/metro/train_roof.png")
    save(girder(), "assets/metro/girder.png")
    save(lamp_fixture(), "assets/metro/lamp.png")
    save(barrier(), "assets/metro/barrier.png")
    save(ceiling_hole(), "assets/metro/hole.png")


if __name__ == "__main__":
    wanted = sys.argv[1:] or ["traffic", "intro", "metro"]
    if "traffic" in wanted:
        make_traffic()
    if "intro" in wanted:
        make_intro()
    if "metro" in wanted:
        make_metro()
    print("backdrops written under", ROOT / "assets")
