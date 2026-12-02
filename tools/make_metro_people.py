#!/usr/bin/env python3
"""Draws the ORIGINAL detailed pixel-art metro passengers (needs Pillow).

    python tools/make_metro_people.py

Higher-resolution pixel art than the rest of the scenery: every passenger has about four times as
many pixels as the level-1 traffic-jam people, and the game shows them at 2x (2-px pixels, close
to the hero's own pixel size). Each part is outlined and shaded with 2-3 tones. Every sheet has
2 frames side by side (the shouting / gesturing animation):

* assets/metro/people/stand_N.png  - standing, side view facing right (the game mirrors some),
                                     frame 34x60, feet at (16, 58)
* assets/metro/people/seated_N.png - sitting on a bench facing you, frame 30x58, feet at (15, 56)
"""
from __future__ import annotations

import random
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/metro/people"
INK = (34, 24, 36, 255)
SKIN, SKIN_SHADE, SKIN_LIGHT = (255, 214, 38, 255), (222, 170, 16, 255), (255, 236, 120, 255)
ANGRY = (238, 96, 74, 255)
MOUTH, TONGUE, WHITE = (112, 24, 36, 255), (232, 104, 116, 255), (255, 255, 255, 255)
SHOE, SHOE_LIGHT = (40, 32, 34, 255), (92, 78, 76, 255)


def rgba(col):
    return col if len(col) == 4 else (*col, 255)


def tone(col, k):
    """k < 1 darker, k > 1 lighter."""
    if k < 1:
        return (int(col[0] * k), int(col[1] * k), int(col[2] * k), 255)
    return tuple(min(255, int(v + (255 - v) * (k - 1))) for v in col[:3]) + (255,)


class Px:
    """Pixel canvas with outlined ("bordered") shapes, drawn back to front."""

    def __init__(self, w: int, h: int) -> None:
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.px = self.im.load()

    def dot(self, x, y, col) -> None:
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = rgba(col)

    def rect(self, x0, y0, x1, y1, col, border=True, round_=1) -> None:
        if border:
            self._rect(x0 - 1, y0 - 1, x1 + 1, y1 + 1, INK, round_ + 1 if round_ else 0)
        self._rect(x0, y0, x1, y1, col, round_)

    def _rect(self, x0, y0, x1, y1, col, round_) -> None:
        for x in range(int(x0), int(x1) + 1):
            for y in range(int(y0), int(y1) + 1):
                if round_:  # clip the corners
                    dx = min(x - x0, x1 - x)
                    dy = min(y - y0, y1 - y)
                    if dx + dy < round_:
                        continue
                self.dot(x, y, col)

    def ellipse(self, cx, cy, rx, ry, col, border=True, shade=None) -> None:
        """`shade(x, y, nx, ny)` may return a colour per pixel (nx, ny: -1..1 inside the ellipse)."""
        if border:
            self._ellipse(cx, cy, rx + 1, ry + 1, lambda *a: INK)
        self._ellipse(cx, cy, rx, ry, shade or (lambda *a: col))

    def _ellipse(self, cx, cy, rx, ry, colour_at) -> None:
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            for y in range(int(cy - ry - 1), int(cy + ry + 2)):
                nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                if nx * nx + ny * ny <= 1.0:
                    self.dot(x, y, colour_at(x, y, nx, ny))

    def limb(self, pts, width, col, border=True) -> None:
        """A thick line through `pts` (an arm), outlined."""
        if border:
            self._stroke(pts, width + 2, INK)
        self._stroke(pts, width, col)

    def _stroke(self, pts, width, col) -> None:
        r = width / 2
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            steps = int(max(abs(x1 - x0), abs(y1 - y0)) * 3) + 1
            for k in range(steps + 1):
                t = k / steps
                cx, cy = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                for x in range(int(cx - r - 1), int(cx + r + 2)):
                    for y in range(int(cy - r - 1), int(cy + r + 2)):
                        if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r:
                            self.dot(x, y, col)


# ----------------------------------------------------------------------------- the passengers

COATS = [(196, 52, 56), (48, 84, 160), (62, 128, 80), (132, 90, 58), (100, 68, 140), (214, 128, 48), (70, 72, 84),
         (36, 128, 146), (156, 40, 96), (120, 122, 132), (204, 172, 64), (48, 48, 54), (170, 90, 60), (80, 140, 200)]
TROUSERS = [(44, 46, 62), (66, 56, 48), (36, 44, 74), (74, 74, 82), (52, 60, 44)]
SCARVES = [(236, 236, 230), (220, 60, 60), (60, 120, 200), (240, 196, 60), (60, 150, 90), (150, 70, 160)]
HAIR = [(56, 38, 30), (30, 26, 30), (124, 82, 44), (176, 176, 184), (206, 154, 70), (96, 50, 34)]
HATS = ["knit", "none", "ushanka", "cap", "none", "knit", "ushanka", "none", "cap", "knit", "none", "ushanka",
        "none", "knit"]
HAIRDOS = ["short", "long", "short", "bald", "curly", "short", "long", "bald", "short", "curly", "long", "short",
           "bald", "long"]
BUILDS = ["normal", "slim", "round", "normal", "slim", "round", "normal", "slim", "round", "normal", "slim",
          "round", "normal", "slim"]
POSES = ["fist", "point", "both", "fist", "shake", "point", "both", "fist", "point", "shake", "fist", "both",
         "point", "shake"]


def spec(i: int) -> dict:
    rnd = random.Random(500 + i)
    hairdo = HAIRDOS[i % len(HAIRDOS)]
    return {"coat": COATS[i % len(COATS)], "trousers": TROUSERS[i % len(TROUSERS)],
            "scarf": SCARVES[(i * 5) % len(SCARVES)], "scarf2": SCARVES[(i * 5 + 2) % len(SCARVES)],
            "hair": HAIR[(i * 3) % len(HAIR)], "hat": HATS[i % len(HATS)], "hairdo": hairdo,
            "build": BUILDS[i % len(BUILDS)], "pose": POSES[i % len(POSES)],
            "beard": hairdo != "long" and rnd.random() < 0.35, "glasses": rnd.random() < 0.3,
            "gloves": rnd.choice([None, None, (60, 60, 70), (150, 40, 40), (60, 90, 150)]),
            "hat_col": rnd.choice([(200, 50, 60), (60, 90, 170), (230, 180, 60), (90, 140, 80), (150, 60, 140)])}


def skin_shade(x, y, nx, ny):
    if nx < -0.55 or ny > 0.7:
        return SKIN_SHADE
    if nx < -0.1 and ny < -0.45:
        return SKIN_LIGHT
    return SKIN


def head_side(p: Px, s: dict, hx: int, hy: int, frame: int) -> None:
    """Side-view head facing right, 15x17 px, top-left at (hx, hy)."""
    hair = rgba(s["hair"])
    hair_dark = tone(hair, 0.7)
    cx, cy = hx + 7.5, hy + 8.5
    if s["hairdo"] == "long" and s["hat"] != "ushanka":  # hair falling behind to the shoulders
        p.rect(hx - 1, hy + 3, hx + 6, hy + 21, hair, round_=2)
        for y in range(hy + 5, hy + 21, 3):
            p.dot(hx + 2, y, hair_dark)
    p.ellipse(hx + 1, cy + 1, 2, 3, SKIN)  # ear
    p.dot(hx + 1, cy + 1, SKIN_SHADE)
    p.ellipse(cx, cy, 7.5, 8.5, SKIN, shade=skin_shade)
    if s["beard"]:
        for x in range(hx + 3, hx + 15):
            for y in range(hy + 11, hy + 18):
                nx, ny = (x + 0.5 - cx) / 7.5, (y + 0.5 - cy) / 8.5
                if nx * nx + ny * ny <= 1.0 and not (x >= hx + 9 and hy + 12 <= y <= hy + 14):
                    p.dot(x, y, hair if (x + y) % 3 else hair_dark)
    # eyes, brows, nose, cheek, mouth
    for ex in (hx + 8, hx + 12):
        p.rect(ex, hy + 6, ex + 1, hy + 7, WHITE, border=False, round_=0)
        p.dot(ex + 1, hy + 7, INK)
    for x, y in ((hx + 7, hy + 4), (hx + 8, hy + 4), (hx + 9, hy + 5), (hx + 10, hy + 5)):  # brows: angry slant
        p.dot(x, y, INK)
    for x, y in ((hx + 11, hy + 5), (hx + 12, hy + 4), (hx + 13, hy + 4)):
        p.dot(x, y, INK)
    if s["glasses"]:
        for ex in (hx + 8, hx + 12):
            for x in range(ex - 1, ex + 3):
                p.dot(x, hy + 5, INK)
                p.dot(x, hy + 8, INK)
            p.dot(ex - 1, hy + 6, INK)
            p.dot(ex - 1, hy + 7, INK)
        p.dot(hx + 15, hy + 6, INK)
    p.dot(hx + 15, hy + 9, SKIN)  # nose
    p.dot(hx + 16, hy + 9, INK)
    p.dot(hx + 15, hy + 10, SKIN_SHADE)
    p.dot(hx + 16, hy + 10, INK)
    p.dot(hx + 8, hy + 10, ANGRY)
    p.dot(hx + 9, hy + 10, ANGRY)
    if frame == 0:
        p.rect(hx + 11, hy + 12, hx + 13, hy + 13, MOUTH, border=False, round_=0)
        p.dot(hx + 12, hy + 12, WHITE)
        p.dot(hx + 13, hy + 12, WHITE)
    else:  # shouting: wide open, teeth on top, tongue below
        p.rect(hx + 10, hy + 11, hx + 14, hy + 15, MOUTH, border=False, round_=0)
        p.rect(hx + 11, hy + 11, hx + 14, hy + 11, WHITE, border=False, round_=0)
        p.rect(hx + 11, hy + 14, hx + 13, hy + 15, TONGUE, border=False, round_=0)
    # hair / hat on top
    hat = s["hat"]
    if hat == "none":
        if s["hairdo"] in ("short", "long"):
            for x in range(hx, hx + 15):
                top = hy - 1 + (1 if x > hx + 11 else 0)
                bottom = hy + (4 if x < hx + 5 else (3 if x < hx + 11 else 2))
                for y in range(top, bottom):
                    p.dot(x, y, hair if (x * 7 + y) % 5 else hair_dark)
                p.dot(x, top - 1, INK)
            p.dot(hx + 2, hy + 5, hair)  # sideburn
            p.dot(hx + 2, hy + 6, hair)
        elif s["hairdo"] == "curly":
            for k, (x, y) in enumerate([(hx + 1, hy + 1), (hx + 4, hy - 1), (hx + 7, hy - 2), (hx + 10, hy - 1),
                                        (hx + 13, hy + 1), (hx + 2, hy + 4)]):
                p.ellipse(x + 0.5, y + 0.5, 2.2, 2.2, hair, shade=lambda *a, c=hair: c if a[3] < 0.3 else hair_dark)
        else:  # bald with tufts above the ear
            p.ellipse(hx + 2.5, hy + 5.5, 2, 2, hair)
            p.dot(cx - 2, hy + 2, SKIN_LIGHT)
            p.dot(cx - 1, hy + 2, SKIN_LIGHT)
    elif hat == "knit":
        col = rgba(s["hat_col"])
        p.rect(hx, hy - 2, hx + 15, hy + 4, col, round_=3)
        for x in range(hx, hx + 16):  # ribbed band
            p.dot(x, hy + 3, tone(col, 0.7) if x % 2 else col)
            p.dot(x, hy + 4, tone(col, 0.7) if x % 2 else col)
        p.dot(hx + 3, hy - 1, tone(col, 1.3))
        p.ellipse(cx - 1, hy - 4, 2.2, 2.2, WHITE, shade=lambda *a: WHITE if a[3] < 0.3 else (210, 210, 220, 255))
    elif hat == "ushanka":
        fur, fur_dark = (126, 92, 62, 255), (92, 64, 42, 255)
        p.rect(hx - 1, hy + 2, hx + 3, hy + 11, fur, round_=2)  # ear flap
        p.rect(hx - 1, hy - 3, hx + 16, hy + 4, fur, round_=3)
        for x in range(hx - 1, hx + 17):
            for y in range(hy - 3, hy + 5):
                if (x * 3 + y * 5) % 7 == 0:
                    p.dot(x, y, fur_dark)
    elif hat == "cap":
        cap = (72, 74, 84, 255)
        p.rect(hx, hy - 2, hx + 14, hy + 3, cap, round_=3)
        p.rect(hx + 12, hy + 2, hx + 18, hy + 3, tone(cap, 0.8), round_=0)  # brim
        for x in range(hx + 1, hx + 13, 2):
            p.dot(x, hy, tone(cap, 1.25))


def hand(p: Px, s: dict, x, y) -> None:
    col = rgba(s["gloves"]) if s["gloves"] else SKIN
    p.rect(x - 1, y - 1, x + 1, y + 1, col, round_=0)
    p.dot(x - 1, y - 1, tone(col, 1.2))


def draw_standing(i: int, frame: int) -> Image.Image:
    s = spec(i)
    p = Px(34, 60)
    coat = rgba(s["coat"])
    dark, light = tone(coat, 0.7), tone(coat, 1.25)
    width = {"slim": 12, "normal": 15, "round": 18}[s["build"]]
    x0, x1 = 16 - width // 2, 16 - width // 2 + width
    top, hem = 24, 44
    pose = s["pose"]
    # back arm (behind everything)
    if pose == "both":
        hb = (6, 8) if frame == 0 else (4, 12)
        p.limb([(x0 + 2, top + 2), (x0 - 1, top - 6), hb], 3, dark)
        hand(p, s, hb[0], hb[1] - 2)
    else:
        p.limb([(x0 + 2, top + 2), (x0, top + 10), (x0 + 1, top + 16)], 3, dark)
        hand(p, s, x0 + 1, top + 18)
    # legs and shoes
    trousers = rgba(s["trousers"])
    p.rect(x0 + 1, hem - 1, x0 + 4, 55, tone(trousers, 0.8), round_=0)
    p.rect(x1 - 6, hem - 1, x1 - 3, 55, trousers, round_=0)
    p.rect(x1 - 5, hem + 1, x1 - 5, 54, tone(trousers, 1.25), border=False, round_=0)  # crease
    p.rect(x0, 55, x0 + 5, 57, SHOE, round_=1)
    p.rect(x1 - 6, 55, x1 + 1, 57, SHOE, round_=1)
    p.dot(x1 - 1, 55, SHOE_LIGHT)
    p.dot(x0 + 4, 55, SHOE_LIGHT)
    # coat
    if s["build"] == "round":
        p.ellipse(16.5, top + 10, width / 2 + 1, 11, coat,
                  shade=lambda x, y, nx, ny: dark if nx < -0.45 else (light if nx > 0.6 and ny < 0.2 else coat))
        p.rect(x0 + 1, top + 18, x1 - 1, hem, coat, round_=1)
        p.rect(x0 + 1, top + 18, x0 + 3, hem, dark, border=False, round_=0)
    else:
        p.rect(x0, top, x1, hem, coat, round_=2)
        p.rect(x0, top + 1, x0 + 2, hem - 1, dark, border=False, round_=0)
        p.rect(x1 - 1, top + 2, x1 - 1, hem - 2, light, border=False, round_=0)
    for y in range(top + 5, hem - 2, 4):  # buttons
        p.dot(x1 - 4, y, tone(coat, 0.45))
    p.rect(x0 + 3, top + 13, x0 + 6, top + 13, tone(coat, 0.55), border=False, round_=0)  # pocket
    for x in range(x0 + 1, x1):  # hem
        p.dot(x, hem, dark)
    # scarf with stripes and a hanging end
    scarf, scarf2 = rgba(s["scarf"]), rgba(s["scarf2"])
    p.rect(11, top - 2, 21, top + 1, scarf, round_=1)
    p.rect(18, top + 1, 20, top + 9, scarf, round_=0)
    for y in (top + 3, top + 6):
        p.rect(18, y, 20, y, scarf2, border=False, round_=0)
    for x in (18, 20):
        p.dot(x, top + 10, scarf)  # fringe
    # head
    head_side(p, s, 9, 5, frame)
    # front arm
    sleeve = coat
    if pose in ("fist", "both"):
        hf = (24, 3) if frame == 0 else (28, 6)
        p.limb([(x1 - 2, top + 2), (x1 + 2, top - 6), hf], 3, sleeve)
        hand(p, s, hf[0], hf[1] - 1)
    elif pose == "point":
        hf = (30, top + 3) if frame == 0 else (30, top - 1)
        p.limb([(x1 - 2, top + 2), (x1 + 4, top + 4), (hf[0] - 2, hf[1])], 3, sleeve)
        hand(p, s, hf[0] - 1, hf[1])
        p.dot(hf[0] + 1, hf[1] - 1, SKIN)  # pointing finger
        p.dot(hf[0] + 2, hf[1] - 1, INK)
    else:  # shake: a fist pumping in front of the chest
        hf = (x1 + 4, top + 8) if frame == 0 else (x1 + 5, top + 2)
        p.limb([(x1 - 2, top + 2), (x1, top + 10), hf], 3, sleeve)
        hand(p, s, hf[0], hf[1] - 1)
    return p.im


SEATED = ["angry", "newspaper", "angry", "phone", "angry", "sleep", "newspaper", "angry"]
SEATED_HATS = ["none", "knit", "none", "ushanka", "cap", "none", "knit", "none"]


def head_front(p: Px, s: dict, hx: int, hy: int, frame: int, asleep: bool = False) -> None:
    """Front-view head, 15x17 px, top-left at (hx, hy)."""
    hair = rgba(s["hair"])
    hair_dark = tone(hair, 0.7)
    cx, cy = hx + 7.5, hy + 8.5
    if s["hairdo"] == "long" and s["hat"] != "ushanka":
        p.rect(hx - 1, hy + 2, hx + 16, hy + 18, hair, round_=3)
    for ex in (hx, hx + 15):  # ears
        p.ellipse(ex + 0.5, cy + 1, 1.6, 2.6, SKIN)
    p.ellipse(cx, cy, 7.5, 8.5, SKIN, shade=skin_shade)
    if s["beard"]:
        for x in range(hx + 1, hx + 15):
            for y in range(hy + 11, hy + 18):
                nx, ny = (x + 0.5 - cx) / 7.5, (y + 0.5 - cy) / 8.5
                if nx * nx + ny * ny <= 1.0 and not (hx + 5 <= x <= hx + 10 and hy + 12 <= y <= hy + 14):
                    p.dot(x, y, hair if (x + y) % 3 else hair_dark)
    if asleep:
        for ex in (hx + 3, hx + 9):
            p.rect(ex, hy + 8, ex + 2, hy + 8, INK, border=False, round_=0)
        p.rect(hx + 6, hy + 13, hx + 9, hy + 13, tone(MOUTH, 1.2), border=False, round_=0)
    else:
        for ex in (hx + 4, hx + 10):
            p.rect(ex - 1, hy + 7, ex + 1, hy + 8, WHITE, border=False, round_=0)
            p.dot(ex, hy + 8, INK)
        for x, y in ((hx + 2, hy + 5), (hx + 3, hy + 5), (hx + 4, hy + 6), (hx + 5, hy + 6)):
            p.dot(x, y, INK)
        for x, y in ((hx + 9, hy + 6), (hx + 10, hy + 6), (hx + 11, hy + 5), (hx + 12, hy + 5)):
            p.dot(x, y, INK)
        if s["glasses"]:
            for ex in (hx + 4, hx + 10):
                for x in range(ex - 2, ex + 3):
                    p.dot(x, hy + 6, INK)
                    p.dot(x, hy + 9, INK)
        if frame == 0:
            p.rect(hx + 6, hy + 12, hx + 9, hy + 13, MOUTH, border=False, round_=0)
            p.rect(hx + 6, hy + 12, hx + 9, hy + 12, WHITE, border=False, round_=0)
        else:
            p.rect(hx + 5, hy + 11, hx + 10, hy + 15, MOUTH, border=False, round_=0)
            p.rect(hx + 6, hy + 11, hx + 9, hy + 11, WHITE, border=False, round_=0)
            p.rect(hx + 6, hy + 14, hx + 9, hy + 15, TONGUE, border=False, round_=0)
    p.dot(hx + 7, hy + 10, SKIN_SHADE)  # nose
    p.dot(hx + 8, hy + 10, SKIN_SHADE)
    p.dot(hx + 2, hy + 11, ANGRY)
    p.dot(hx + 13, hy + 11, ANGRY)
    hat = s["hat"]
    if hat == "none" and s["hairdo"] in ("short", "long", "curly"):
        for x in range(hx, hx + 16):
            for y in range(hy - 1, hy + 3 + (1 if x in (hx, hx + 15) else 0)):
                p.dot(x, y, hair if (x * 7 + y) % 5 else hair_dark)
            p.dot(x, hy - 2, INK)
    elif hat == "none":
        p.ellipse(hx + 1.5, hy + 5, 1.6, 2, hair)
        p.ellipse(hx + 14.5, hy + 5, 1.6, 2, hair)
    elif hat == "knit":
        col = rgba(s["hat_col"])
        p.rect(hx, hy - 2, hx + 15, hy + 4, col, round_=3)
        for x in range(hx, hx + 16):
            p.dot(x, hy + 3, tone(col, 0.7) if x % 2 else col)
            p.dot(x, hy + 4, tone(col, 0.7) if x % 2 else col)
        p.ellipse(cx, hy - 4, 2.2, 2.2, WHITE)
    elif hat == "ushanka":
        fur = (126, 92, 62, 255)
        for ex in (hx - 2, hx + 14):
            p.rect(ex, hy + 3, ex + 3, hy + 12, fur, round_=2)
        p.rect(hx - 1, hy - 3, hx + 16, hy + 4, fur, round_=3)
        for x in range(hx - 1, hx + 17):
            for y in range(hy - 3, hy + 5):
                if (x * 3 + y * 5) % 7 == 0:
                    p.dot(x, y, (92, 64, 42, 255))
    elif hat == "cap":
        cap = (72, 74, 84, 255)
        p.rect(hx, hy - 2, hx + 15, hy + 3, cap, round_=3)
        p.rect(hx + 2, hy + 3, hx + 13, hy + 4, tone(cap, 0.8), round_=0)


def draw_seated(i: int, frame: int) -> Image.Image:
    s = spec(i + 6)
    s["hat"] = SEATED_HATS[i % len(SEATED_HATS)]
    mood = SEATED[i % len(SEATED)]
    p = Px(30, 58)
    coat = rgba(s["coat"])
    dark, light = tone(coat, 0.7), tone(coat, 1.25)
    trousers = rgba(s["trousers"])
    # legs: knees towards you, shins down to the floor, shoes
    for lx in (7, 17):
        p.rect(lx, 34, lx + 6, 38, tone(trousers, 1.2), round_=2)
        p.rect(lx + 1, 38, lx + 5, 52, trousers, round_=0)
        p.rect(lx + 2, 39, lx + 2, 51, tone(trousers, 1.3), border=False, round_=0)
        p.rect(lx, 52, lx + 6, 55, SHOE, round_=1)
        p.dot(lx + 5, 52, SHOE_LIGHT)
    # body
    p.rect(5, 19, 24, 36, coat, round_=3)
    p.rect(5, 20, 7, 35, dark, border=False, round_=0)
    p.rect(22, 21, 22, 34, light, border=False, round_=0)
    p.rect(14, 21, 14, 35, tone(coat, 0.55), border=False, round_=0)  # zip
    scarf, scarf2 = rgba(s["scarf"]), rgba(s["scarf2"])
    p.rect(9, 17, 20, 20, scarf, round_=1)
    p.rect(11, 18, 13, 18, scarf2, border=False, round_=0)
    p.rect(16, 18, 18, 18, scarf2, border=False, round_=0)
    head_y = 2 + (1 if mood == "sleep" and frame else 0)
    if mood == "newspaper":  # hiding behind the paper: only the top of the head peeks out
        head_front(p, s, 7, head_y - 1 + frame, 0)
        paper, text = (238, 234, 222, 255), (150, 146, 136, 255)
        y0 = 10 + frame
        p.rect(1, y0, 28, y0 + 22, paper, round_=0)
        p.rect(14, y0, 14, y0 + 22, text, border=False, round_=0)
        p.rect(3, y0 + 2, 11, y0 + 4, (60, 60, 70, 255), border=False, round_=0)  # headline
        for y in range(y0 + 7, y0 + 21, 2):
            p.rect(3, y, 12, y, text, border=False, round_=0)
            p.rect(16, y, 26, y, text, border=False, round_=0)
        hand(p, s, 1, y0 + 12)
        hand(p, s, 28, y0 + 12)
        return p.im
    head_front(p, s, 7, head_y, frame, asleep=mood == "sleep")
    if mood == "sleep":
        z = frame * 2
        for x, y in ((24, 1 - z), (25, 1 - z), (26, 1 - z), (25, 2 - z), (24, 3 - z), (25, 3 - z), (26, 3 - z)):
            p.dot(x, y + 2, (220, 230, 255, 255))
        hand(p, s, 9, 34)
        hand(p, s, 20, 34)
    elif mood == "phone":
        p.limb([(22, 21), (24, 28), (19, 28)], 3, dark)
        p.rect(15, 24 + frame, 18, 30 + frame, (40, 44, 60, 255), round_=0)
        p.rect(16, 25 + frame, 17, 29 + frame, (140, 210, 255, 255), border=False, round_=0)
        hand(p, s, 18, 29 + frame)
        hand(p, s, 9, 34)
    else:  # angry: fist up and down
        hf = (27, 6) if frame else (27, 16)
        p.limb([(22, 21), (26, 20), hf], 3, coat)
        hand(p, s, hf[0], hf[1] - 1)
        hand(p, s, 9, 34)
    return p.im


def sheet(frames: list[Image.Image]) -> Image.Image:
    out = Image.new("RGBA", (sum(f.width for f in frames), max(f.height for f in frames)), (0, 0, 0, 0))
    x = 0
    for f in frames:
        out.alpha_composite(f, (x, 0))
        x += f.width
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.png"):  # replace whatever was there (e.g. older art)
        old.unlink()
    for i in range(len(COATS)):
        sheet([draw_standing(i, 0), draw_standing(i, 1)]).save(OUT / f"stand_{i}.png")
    for i in range(len(SEATED)):
        sheet([draw_seated(i, 0), draw_seated(i, 1)]).save(OUT / f"seated_{i}.png")
    print(f"{len(COATS)} standing + {len(SEATED)} seated passengers written to {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
