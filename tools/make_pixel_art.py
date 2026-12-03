"""Generate the game's pixel art (dev tool; needs Pillow and Godot for rasterising SVGs).

    python3 godot_game/tools/make_pixel_art.py

* heroes  - four ORIGINAL characters (Gus, Rosa, Milo, Ivy) drawn pixel by pixel at 24x32,
            every animation pose, saved at 4x (96x128) for crisp nearest-neighbour rendering
* tiles   - snow / mall / track tile sets, spikes, goal flag and exit sign at 16x16 (saved 4x)
* pixelate - props, backdrops, donut/skewer/hat, enemies and the boss faces are reduced to a
            1/4-resolution limited palette and scaled back up 4x, so they match the pixel style
* spaceship - the boss's battle cruiser (dome interior, hull + glass + FreeBSD sticker, 3 frames), 4x
"""
from __future__ import annotations

import math
import os
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SCALE = 4
INK = (40, 24, 32, 255)
SKIN, SKIN_SHADE = (255, 214, 38), (226, 176, 14)
WHITE, DARK = (250, 250, 250), (40, 24, 32)


def rgba(c):
    return c if len(c) == 4 else (*c, 255)


class Canvas:
    def __init__(self, w: int, h: int) -> None:
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.px = self.im.load()

    def rect(self, x0, y0, x1, y1, color) -> None:
        for x in range(min(x0, x1), max(x0, x1) + 1):
            for y in range(min(y0, y1), max(y0, y1) + 1):
                if 0 <= x < self.w and 0 <= y < self.h:
                    self.px[x, y] = rgba(color)

    def dot(self, x, y, color) -> None:
        self.rect(x, y, x, y, color)

    def clear(self, x, y) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = (0, 0, 0, 0)

    def outline(self) -> None:
        src = self.im.copy().load()
        for x in range(self.w):
            for y in range(self.h):
                if src[x, y][3]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < self.w and 0 <= ny < self.h and src[nx, ny][3] and src[nx, ny] != INK:
                        self.px[x, y] = INK
                        break

    def save(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        self.im.resize((self.w * SCALE, self.h * SCALE), Image.NEAREST).save(path)


# --------------------------------------------------------------------------- heroes
HEROES = {
    "gus": {"adult": True, "coat": (52, 132, 60), "coat_dark": (30, 86, 38), "pants": (78, 60, 46),
            "boots": (96, 60, 32), "hair": (196, 64, 40), "hair_light": (236, 112, 62), "cap": (112, 82, 52),
            "hand": SKIN},
    "rosa": {"adult": True, "coat": (128, 70, 196), "coat_dark": (90, 44, 146), "pants": (52, 52, 84),
             "boots": (70, 40, 44), "hair": (255, 120, 180), "hair_light": (255, 176, 214), "hand": SKIN},
    "milo": {"adult": False, "coat": (58, 170, 120), "coat_dark": (34, 120, 84), "pants": (62, 92, 172),
             "boots": (214, 54, 54), "hair": (122, 74, 40), "beanie": (48, 112, 216), "hand": SKIN},
    "ivy": {"adult": False, "coat": (32, 168, 162), "coat_dark": (20, 118, 114), "pants": (84, 62, 112),
            "boots": (96, 54, 40), "hair": (112, 64, 32), "muff": (255, 142, 192), "hand": (214, 52, 52)},
}
POSES = {
    "idle": {"bob": 0, "legs": ("stand", 0), "arms": ("side", 0), "face": "normal"},
    "jump": {"bob": -1, "legs": ("tuck", 0), "arms": ("up", 0), "face": "normal"},
    "fall": {"bob": 0, "legs": ("spread", 0), "arms": ("out", 0), "face": "open"},
    "hurt": {"bob": 0, "legs": ("stand", 0), "arms": ("out", 0), "face": "x"},
    "cheer0": {"bob": 0, "legs": ("stand", 0), "arms": ("up", 0), "face": "open"},
    "cheer1": {"bob": -1, "legs": ("stand", 0), "arms": ("up", 0), "face": "open"},
    "attack1": {"bob": 0, "legs": ("stand", 0), "arms": ("throw", 0), "face": "normal"},
}
for i in range(8):
    phase = i / 8 * math.tau
    POSES[f"walk{i}"] = {"bob": -1 if i % 4 in (1, 2) else 0, "legs": ("walk", phase), "arms": ("swing", phase),
                         "face": "normal"}


def draw_hero(spec: dict, pose: dict) -> Canvas:
    c = Canvas(24, 32)
    bob = pose["bob"]
    adult = spec["adult"]
    hy0 = (4 if adult else 8) + bob
    hy1 = hy0 + 8
    bx0, bx1 = (7, 16) if adult else (8, 15)
    by0, by1 = hy1 + 1, (23 if adult else 24) + bob
    ey = hy0 + 4
    legs_mode, phase = pose["legs"]
    arms_mode, _ = pose["arms"]

    def arm(x0, x1, y0, y1, color, hand_at):
        c.rect(x0, y0, x1, y1, color)
        hx, hy = hand_at
        c.rect(hx, hy, hx + (x1 - x0), hy, spec["hand"])

    # back arm (behind the body)
    swing = round(math.sin(phase)) if arms_mode == "swing" else 0
    if arms_mode in ("side", "swing", "throw"):
        arm(bx0 - 2, bx0 - 1, by0 + 1 - swing, by0 + 6 - swing, spec["coat_dark"], (bx0 - 2, by0 + 7 - swing))
    elif arms_mode == "up":
        arm(bx0 - 1, bx0, hy0 + 1, by0 + 1, spec["coat_dark"], (bx0 - 1, hy0))
    elif arms_mode == "out":
        arm(bx0 - 5, bx0 - 1, by0 + 1, by0 + 2, spec["coat_dark"], (bx0 - 6, by0 + 1))

    # legs and boots
    ly0 = by1 + 1
    offsets = {"stand": (0, 0), "walk": (-round(2 * math.sin(phase)), round(2 * math.sin(phase))),
               "tuck": (-1, 1), "spread": (-2, 2)}[legs_mode]
    leg_bottom = 27 if legs_mode == "tuck" else 29
    for base, dx in ((8, offsets[0]), (13, offsets[1])):
        c.rect(base + dx, ly0, base + dx + 2, leg_bottom, spec["pants"])
        c.rect(base + dx, leg_bottom + 1, base + dx + 3, leg_bottom + 2, spec["boots"])

    # body / coat with a pattern per character
    c.rect(bx0, by0, bx1, by1, spec["coat"])
    c.rect(bx0, by0, bx0, by1, spec["coat_dark"])
    if "cap" in spec:                       # Gus: plaid
        for y in range(by0 + 2, by1 + 1, 3):
            c.rect(bx0, y, bx1, y, spec["coat_dark"])
        c.rect(bx0 + 4, by0, bx0 + 4, by1, spec["coat_dark"])
    elif adult:                             # Rosa: quilted puffer
        for y in range(by0 + 3, by1 + 1, 3):
            c.rect(bx0 + 1, y, bx1, y, spec["coat_dark"])
    elif "beanie" in spec:                  # Milo: hoodie pocket
        c.rect(bx0 + 2, by1 - 2, bx1 - 2, by1 - 1, spec["coat_dark"])
        c.dot(bx0 + 4, by0 + 1, WHITE)
        c.dot(bx0 + 6, by0 + 1, WHITE)
    else:                                   # Ivy: buttons and belt
        c.dot(bx1 - 3, by0 + 2, WHITE)
        c.dot(bx1 - 3, by0 + 5, WHITE)
        c.rect(bx0, by1 - 2, bx1, by1 - 2, spec["coat_dark"])

    # head
    c.rect(8, hy0, 15, hy1, SKIN)
    c.rect(8, hy0, 8, hy1, SKIN_SHADE)
    for corner in ((8, hy0), (15, hy0), (8, hy1), (15, hy1)):
        c.clear(*corner)
    c.dot(16, ey + 1, SKIN)
    c.dot(16, ey + 2, SKIN_SHADE)
    c.dot(9, ey + 1, SKIN_SHADE)
    face = pose["face"]
    if face == "x":
        for x in (12, 14):
            c.dot(x, ey, DARK)
            c.dot(x - 1, ey - 1, DARK)
    else:
        for white, pupil in ((11, 12), (13, 14)):
            c.dot(white, ey, WHITE)
            c.dot(pupil, ey, DARK)
    if face == "normal":
        c.rect(13, ey + 3, 14, ey + 3, DARK)
    else:
        c.rect(13, ey + 3, 14, ey + 4, DARK)
        c.dot(14, ey + 4, (214, 60, 60))

    # character details
    if "cap" in spec:                       # Gus: flat cap + big curly red beard
        c.rect(7, hy0 - 1, 15, hy0 + 1, spec["cap"])
        c.rect(15, hy0 + 1, 18, hy0 + 1, (84, 60, 38))
        c.rect(9, hy0 + 2, 9, ey + 1, spec["hair"])
        c.rect(9, ey + 2, 16, hy1 + 2, spec["hair"])
        for x in range(9, 17):
            for y in range(ey + 2, hy1 + 3):
                if (x + y) % 3 == 0:
                    c.dot(x, y, spec["hair_light"])
        c.rect(13, ey + 3, 15, ey + 3, DARK if face == "normal" else (214, 60, 60))
    elif adult:                             # Rosa: pink bob + striped scarf
        c.rect(7, hy0 - 1, 15, hy0 + 1, spec["hair"])
        c.rect(7, hy0 + 2, 9, hy1 - 1, spec["hair"])
        c.rect(12, hy0 + 2, 16, hy0 + 2, spec["hair"])
        c.dot(11, hy0, spec["hair_light"])
        c.dot(13, hy0, spec["hair_light"])
        for x in range(bx0 + 1, bx1):
            c.rect(x, by0, x, by0 + 1, (220, 50, 50) if x % 2 else WHITE)
        for y in range(by0 + 2, by0 + 9):
            c.rect(bx0 + 2, y, bx0 + 3, y, (220, 50, 50) if y % 2 else WHITE)
    elif "beanie" in spec:                  # Milo: beanie with pom-pom + freckles
        c.rect(7, hy0 - 1, 16, hy0 + 1, spec["beanie"])
        c.rect(7, hy0 + 2, 16, hy0 + 2, (120, 170, 240))
        c.rect(11, hy0 - 3, 12, hy0 - 2, WHITE)
        c.rect(8, hy0 + 3, 8, hy0 + 4, spec["hair"])
        c.dot(13, ey + 2, (230, 120, 50))
        c.dot(15, ey + 2, (230, 120, 50))
    else:                                   # Ivy: braids + earmuffs
        c.rect(8, hy0 - 1, 15, hy0 + 1, spec["hair"])
        c.rect(6, hy0 + 2, 7, hy1 + 5, spec["hair"])
        c.rect(6, hy1 + 2, 7, hy1 + 2, spec["muff"])
        c.rect(8, ey - 1, 9, ey + 1, spec["muff"])
        c.rect(9, hy0 - 2, 14, hy0 - 2, spec["muff"])

    # front arm (over the body)
    if arms_mode in ("side", "swing"):
        arm(bx1 + 1, bx1 + 2, by0 + 1 + swing, by0 + 6 + swing, spec["coat"], (bx1 + 1, by0 + 7 + swing))
    elif arms_mode == "up":
        arm(bx1, bx1 + 1, hy0 + 1, by0 + 1, spec["coat"], (bx1, hy0))
    elif arms_mode == "out":
        arm(bx1 + 1, bx1 + 5, by0 + 1, by0 + 2, spec["coat"], (bx1 + 6, by0 + 1))
    elif arms_mode == "throw":
        arm(bx1 + 1, bx1 + 6, by0 + 2, by0 + 3, spec["coat"], (bx1 + 7, by0 + 2))
    c.outline()
    return c


def make_heroes() -> None:
    for hero, spec in HEROES.items():
        for pose_name, pose in POSES.items():
            draw_hero(spec, pose).save(ROOT / "assets" / "heroes" / hero / f"{pose_name}.png")


# --------------------------------------------------------------------------- tiles
TILE_SETS = {
    "psnow": {"top": (244, 248, 255), "top_shade": (190, 210, 236), "body": (88, 104, 138), "dark": (66, 78, 108),
              "spot": (118, 136, 168)},
    "pmall": {"top": (196, 160, 112), "top_shade": (158, 124, 84), "body": (240, 226, 200), "dark": (214, 192, 156),
              "spot": (226, 206, 172)},
    "ptrack": {"top": (226, 186, 132), "top_shade": (188, 140, 90), "body": (140, 92, 56), "dark": (108, 70, 42),
               "spot": (164, 114, 72)},
}


def tile_body(c: Canvas, s: dict, y0: int, y1: int, name: str) -> None:
    c.rect(0, y0, 15, y1, s["body"])
    for y in range(y0, y1 + 1):
        for x in range(16):
            if name == "pmall":
                if ((x // 4) + (y // 4)) % 2:
                    c.dot(x, y, s["dark"])
            elif (x * 7 + y * 13) % 11 == 0:
                c.dot(x, y, s["spot"])
            elif (x * 5 + y * 3) % 17 == 0:
                c.dot(x, y, s["dark"])


def tile_top(c: Canvas, s: dict, name: str) -> None:
    c.rect(0, 0, 15, 3, s["top"])
    c.rect(0, 4, 15, 4, s["top_shade"])
    if name == "psnow":                     # snow drips
        for x in (2, 3, 9, 13):
            c.dot(x, 5, s["top"])
        c.dot(9, 6, s["top"])
    if name == "ptrack":
        for x in (3, 10):
            c.dot(x, 1, (250, 250, 250))


def make_tile(name: str, part: str) -> Canvas:
    s = TILE_SETS[name]
    c = Canvas(16, 16)
    if part.startswith("horizontal"):
        tile_body(c, s, 0, 9, name)
        tile_top(c, s, name)
        c.rect(0, 10, 15, 10, DARK)
        if part.endswith("left"):
            c.rect(0, 0, 0, 10, DARK)
            c.clear(0, 0)
        if part.endswith("right"):
            c.rect(15, 0, 15, 10, DARK)
            c.clear(15, 0)
        return c
    tile_body(c, s, 0, 15, name)
    if part.startswith("block_top"):
        tile_top(c, s, name)
    if part.endswith("left"):
        c.rect(0, 0, 0, 15, DARK)
        if part.startswith("block_top"):
            c.clear(0, 0)
    if part.endswith("right"):
        c.rect(15, 0, 15, 15, DARK)
        if part.startswith("block_top"):
            c.clear(15, 0)
    return c


def make_tiles() -> None:
    out = ROOT / "assets" / "tiles"
    parts = ["block_top_left", "block_top", "block_top_right", "block_left", "block_center", "block_right",
             "horizontal_left", "horizontal_middle", "horizontal_right"]
    for name in TILE_SETS:
        for part in parts:
            make_tile(name, part).save(out / f"{name}_{part}.png")
    spikes = Canvas(16, 16)
    for x0 in (0, 5, 10):
        for row in range(6):
            spikes.rect(x0 + row // 2, 15 - row, x0 + 5 - row // 2, 15 - row, (206, 214, 230))
        spikes.dot(x0 + 2, 11, WHITE)
    spikes.outline()
    spikes.save(out / "spikes.png")
    for frame, wave in (("a", 0), ("b", 1)):
        flag = Canvas(16, 16)
        flag.rect(3, 1, 3, 15, (190, 196, 210))
        flag.dot(3, 0, (255, 217, 59))
        for x in range(4, 13):
            dy = wave if (x // 3) % 2 else 0
            flag.rect(x, 2 + dy, x, 8 - (x - 4) // 2 + dy, (214, 42, 42) if x < 9 else (48, 158, 80))
        flag.dot(6, 4 + wave, (255, 217, 59))
        flag.outline()
        flag.save(out / f"flag_green_{frame}.png")
    sign = Canvas(16, 16)
    sign.rect(7, 8, 8, 15, (120, 80, 48))
    sign.rect(1, 2, 14, 8, (48, 158, 80))
    sign.rect(4, 5, 10, 5, WHITE)
    sign.rect(9, 4, 9, 6, WHITE)
    sign.dot(10, 5, WHITE)
    sign.dot(11, 5, WHITE)
    sign.outline()
    sign.save(out / "sign_exit.png")


# --------------------------------------------------------------------------- pixelate existing art
def pixelate(img: Image.Image, colors: int, factor: int = SCALE) -> Image.Image:
    img = img.convert("RGBA")
    small = img.resize((max(1, img.width // factor), max(1, img.height // factor)), Image.BOX)
    alpha = small.getchannel("A").point(lambda a: 255 if a >= 110 else 0)
    rgb = small.convert("RGB").quantize(colors=colors, method=Image.Quantize.MEDIANCUT).convert("RGB")
    out = Image.merge("RGBA", (*rgb.split(), alpha))
    return out.resize((out.width * factor, out.height * factor), Image.NEAREST)


def rasterize_svgs(svgs: list[Path], out_dir: Path) -> None:
    """Godot can rasterise SVG headlessly; use it so no extra Python packages are needed."""
    godot = os.environ.get("GODOT", str(Path.home() / ".local/bin/godot4"))
    script = out_dir / "rasterize.gd"
    lines = ["extends SceneTree", "func _initialize() -> void:"]
    for svg in svgs:
        lines.append(f'\tvar img_{svg.stem} := Image.new()')
        lines.append(f'\timg_{svg.stem}.load_svg_from_buffer(FileAccess.get_file_as_bytes("{svg}"), 1.0)')
        lines.append(f'\timg_{svg.stem}.save_png("{out_dir / (svg.stem + ".png")}")')
    lines.append("\tquit()")
    script.write_text("\n".join(lines) + "\n")
    subprocess.run([godot, "--headless", "-s", str(script)], check=True, capture_output=True)


def make_pixelated() -> None:
    assets = ROOT / "assets"
    svgs = sorted((assets / "xmas").glob("*.svg")) + [assets / n for n in ("donut.svg", "skewer.svg", "chef_hat.svg")]
    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        rasterize_svgs(svgs, tmp_dir)
        for svg in svgs:
            raster = Image.open(tmp_dir / f"{svg.stem}.png")
            pixelate(raster, 28, 3 if svg.stem in ("donut", "skewer") else SCALE).save(svg.with_suffix(".png"))
    for face in ("boss_a_yellow", "boss_b_yellow", "xorowats_sticker"):
        source = assets / "faces" / f"{face}.png"
        pixelate(Image.open(source), 20).save(assets / "faces" / f"{face}_pixel.png")
    for enemy in ("mouse_walk_a", "mouse_walk_b", "slime_block_walk_a", "slime_block_walk_b"):
        source = assets / "enemies" / f"{enemy}.png"
        pixelate(Image.open(source), 12).save(assets / "enemies" / f"{enemy}_pixel.png")


# --------------------------------------------------------------------------- boss spaceship
# An ORIGINAL armoured battle cruiser seen from the front: dark gunmetal hull with spiked wings and
# red trim, cannon turrets on both sides, glowing cyan window strips, a horned cockpit dome, orange
# hover thrusters underneath and a FreeBSD sticker on the front armour plate. The boss's yellow head
# (a separate sprite) sits between ship_back (dome interior) and ship_front_N (everything else;
# N = thruster flicker / window-light frame). All layers share one canvas, so in the game they are
# simply drawn centred on the same point.
SHIP_W, SHIP_H = 128, 96
GUN_DARK, GUNMETAL, GUN_MID, GUN_LIGHT = (34, 36, 50), (58, 62, 82), (84, 90, 116), (138, 146, 178)
PANEL_LINE = (44, 47, 64)
TRIM_RED, TRIM_RED_LIT = (196, 40, 44), (255, 96, 90)
CYAN, CYAN_DIM = (110, 245, 255), (40, 110, 140)
FLAME_CORE, FLAME, FLAME_EDGE = (255, 250, 220), (255, 170, 60), (230, 70, 30)
STICKER, STICKER_EDGE = (246, 246, 240), (196, 196, 190)
BSD_RED, BSD_RED_DARK, BSD_RED_LIT = (200, 30, 40), (130, 12, 24), (255, 110, 110)
HULL = [(14, 46), (46, 44), (82, 44), (114, 46), (126, 56), (118, 67), (96, 81), (32, 81), (10, 67), (2, 56)]
LEFT_SPIKE = [(2, 57), (3, 34), (17, 47)]
RIGHT_SPIKE = [(126, 57), (125, 34), (111, 47)]
PLATE = [(45, 51), (83, 51), (83, 73), (76, 80), (52, 80), (45, 73)]
LEFT_HORN = [(47, 42), (39, 18), (51, 32)]
RIGHT_HORN = [(81, 42), (89, 18), (77, 32)]
DOME = (64, 28, 19, 23)  # centre x, centre y, radius x, radius y (cut off at the collar)
DOME_BASE = 46
GLYPHS = {  # 3x5 pixel font for the sticker text
    "F": ["111", "100", "110", "100", "100"], "r": ["000", "101", "110", "100", "100"],
    "e": ["000", "011", "111", "100", "011"], "B": ["110", "101", "110", "101", "110"],
    "S": ["011", "100", "010", "001", "110"], "D": ["110", "101", "101", "101", "110"],
}


def mix(a: tuple, b: tuple, t: float) -> tuple:
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def fill_ellipse(c: Canvas, cx: float, cy: float, rx: float, ry: float, colour_at) -> None:
    """Paint every pixel inside the ellipse with colour_at(x, y, r); r is the normalised radius."""
    for x in range(c.w):
        for y in range(c.h):
            r = math.hypot((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry)
            if r <= 1.0:
                colour = colour_at(x, y, r)
                if colour:
                    c.dot(x, y, colour)


def inside(poly: list, x: float, y: float) -> bool:
    hit = False
    for (x0, y0), (x1, y1) in zip(poly, poly[1:] + poly[:1]):
        if (y0 > y) != (y1 > y) and x < x0 + (y - y0) * (x1 - x0) / (y1 - y0):
            hit = not hit
    return hit


def fill_poly(c: Canvas, poly: list, colour_at) -> None:
    for x in range(c.w):
        for y in range(c.h):
            if inside(poly, x + 0.5, y + 0.5):
                colour = colour_at(x, y)
                if colour:
                    c.dot(x, y, colour)


def poly_edge(poly: list, x: int, y: int) -> bool:
    """True on the polygon's outer ring of pixels."""
    return any(not inside(poly, x + 0.5 + dx, y + 0.5 + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))


def draw_text(c: Canvas, text: str, x: int, y: int, colour) -> None:
    for ch in text:
        for row, bits in enumerate(GLYPHS[ch]):
            for col, bit in enumerate(bits):
                if bit == "1":
                    c.dot(x + col, y + row, colour)
        x += 4


def draw_bsd_sticker(c: Canvas, x0: int, y0: int) -> None:
    """A white sticker (with a peeling corner): FreeBSD's red horned orb and the word FreeBSD."""
    x1, y1 = x0 + 30, y0 + 23
    c.rect(x0, y0 + 1, x1, y1 - 1, STICKER)
    c.rect(x0 + 1, y0, x1 - 1, y1, STICKER)
    for x in range(x0 + 1, x1):  # soft edge so it reads as a sticker, not a hull panel
        c.dot(x, y0, STICKER_EDGE)
        c.dot(x, y1, STICKER_EDGE)
    for y in range(y0 + 1, y1):
        c.dot(x0, y, STICKER_EDGE)
        c.dot(x1, y, STICKER_EDGE)
    for i in range(4):  # top-right corner peeling up
        for j in range(4 - i):
            c.dot(x1 - j, y0 + i, STICKER_EDGE if j == 3 - i else GUN_MID)
    cx, cy = x0 + 15, y0 + 10
    for hx in (-1, 1):  # horns first so the orb overlaps their roots
        for i, (dx, dy) in enumerate([(4, -3), (5, -4), (6, -5), (6, -6), (5, -7)]):
            c.dot(cx + hx * dx, cy + dy, BSD_RED if i < 3 else BSD_RED_DARK)
    fill_ellipse(c, cx + 0.5, cy + 0.5, 5.2, 5.2,
                 lambda x, y, r: BSD_RED_DARK if r > 0.82 or (x - cx) + (y - cy) > 4 else BSD_RED)
    for dx, dy in [(-3, -1), (-2, -2), (-1, -3), (-2, -1)]:
        c.dot(cx + dx, cy + dy, BSD_RED_LIT)
    draw_text(c, "FreeBSD", x0 + 2, y0 + 17, (30, 30, 36))


def ship_back() -> Canvas:
    c = Canvas(SHIP_W, SHIP_H)
    cx, cy, rx, ry = DOME
    fill_ellipse(c, cx, cy, rx, ry, lambda x, y, r: mix((50, 24, 40), (14, 10, 24), y / DOME_BASE) if y < DOME_BASE else None)
    return c


def ship_front(phase: int) -> Canvas:
    c = Canvas(SHIP_W, SHIP_H)
    # hover thrusters: orange flames under the hull, flickering per frame
    length = [9, 6, 8][phase]
    for nx in (40, 88):
        for i in range(length):
            half = max(0, 3 - (i * 4) // length)
            for dx in range(-half - 1, half + 2):
                edge = abs(dx) > half or i >= length - 1
                core = abs(dx) <= 1 and i < 3
                c.dot(nx + dx, 84 + i, FLAME_EDGE if edge else (FLAME_CORE if core else FLAME))
    # spiked wing tips and horns (behind the hull and dome)
    for spike in (LEFT_SPIKE, RIGHT_SPIKE):
        fill_poly(c, spike, lambda x, y, s=spike: GUN_DARK if poly_edge(s, x, y) else GUN_MID)
    for horn in (LEFT_HORN, RIGHT_HORN):
        fill_poly(c, horn, lambda x, y, h=horn: TRIM_RED if poly_edge(h, x, y) else GUNMETAL)

    def hull(x: int, y: int) -> tuple:
        if poly_edge(HULL, x, y):
            return GUN_LIGHT if y < 48 else GUN_DARK
        if x in (30, 98) or (y == 59 and (x < 44 or x > 84)):
            return PANEL_LINE
        if y < 49:
            return GUN_LIGHT
        if y < 56:
            return GUN_MID
        if y < 70:
            return GUNMETAL
        return GUN_DARK

    fill_poly(c, HULL, hull)
    for x in range(16, 113, 6):  # rivets along the top band
        if not 44 <= x <= 84:
            c.dot(x, 47, GUN_DARK)
    for x in range(6, 123):  # red trim just inside the lower edges
        for y in range(60, 82):
            if inside(HULL, x + 0.5, y + 0.5) and not inside(HULL, x + 0.5, y + 2.5) and not 44 <= x <= 84:
                c.dot(x, y, TRIM_RED)
                break
    # side turrets with cannons pointing out and down
    for cx, sign in ((16, -1), (112, 1)):
        x0, x1 = (0, 9) if sign < 0 else (119, 127)
        c.rect(x0, 67, x1, 69, GUN_DARK)
        c.rect(x0, 67, x1, 67, GUN_LIGHT)
        c.rect(x0 if sign < 0 else x1 - 1, 66, x0 + 1 if sign < 0 else x1, 70, GUN_DARK)  # muzzle
        fill_ellipse(c, cx + 0.5, 64.5, 8, 7, lambda x, y, r: GUN_DARK if r > 0.82 else (GUN_LIGHT if y < 61 else GUN_MID))
        fill_ellipse(c, cx + 0.5, 64.5, 3.2, 3.2, lambda x, y, r: CYAN if r < 0.75 else CYAN_DIM)
        c.dot(cx - 1, 63, (255, 255, 255))  # lens glint
    # glowing window strips; the lit window chases along each frame
    for i, x in enumerate(list(range(21, 42, 4)) + list(range(87, 108, 4))):
        lit = (i + phase) % 3 != 0
        c.rect(x, 51, x + 1, 52, CYAN if lit else CYAN_DIM)
    # front armour plate with the sticker
    fill_poly(c, PLATE, lambda x, y: GUN_DARK if poly_edge(PLATE, x, y) else (GUN_MID if y < 60 else GUNMETAL))
    # the FreeBSD sticker goes on top as a separate, higher-resolution sprite (make_bsd_sticker_hd)
    # thruster nozzles and the beam emitter
    for nx in (40, 88):
        c.rect(nx - 4, 80, nx + 4, 83, GUN_DARK)
        c.rect(nx - 3, 83, nx + 3, 83, FLAME)
    fill_ellipse(c, 64, 82, 9, 3, lambda x, y, r: (255, 236, 200) if r < 0.5 else (255, 150, 80))

    # cockpit dome: tinted glass, light frame, shine, collar with red lights
    cx, cy, rx, ry = DOME

    def glass(x: int, y: int, r: float) -> tuple | None:
        if y >= DOME_BASE:
            return None
        if r > 0.93:
            return GUN_LIGHT
        if 0.7 <= r <= 0.8 and x < cx - 6 and y < cy - 4:
            return (255, 255, 255, 160)  # shine
        return (255, 170, 190, 30)  # faint red tint: the yellow head stays yellow

    fill_ellipse(c, cx, cy, rx, ry, glass)
    c.rect(41, 45, 87, 48, GUN_MID)
    c.rect(41, 45, 87, 45, GUN_LIGHT)
    for x in (45, 53, 75, 83):
        c.rect(x, 46, x + 1, 47, TRIM_RED_LIT if phase != 1 else TRIM_RED)
    c.outline()
    return c


# --------------------------------------------------------------------------- level enemies
# Original characters, drawn facing LEFT (the game flips them when they walk right).
# "aper": a squatting street guy - black tee and trousers, grey jacket over the shoulders, gold
# chain with a cross, sunglasses, cigarette, red loafers; yellow cartoon skin like everyone else.
# "bin": a green wheelie recycling bin with an angry face whose lid flaps open as it rolls.
APER_BLACK, APER_BLACK_LIT = (34, 30, 40), (58, 52, 66)
JACKET, JACKET_DARK = (156, 158, 168), (104, 106, 118)
GOLD, GOLD_DARK = (246, 204, 64), (190, 140, 30)
LOAFER, LOAFER_DARK = (222, 40, 52), (120, 18, 32)
SHADES, SHADES_GLINT = (18, 18, 26), (130, 150, 190)
CIG, CIG_TIP = (245, 245, 240), (255, 120, 40)


def draw_aper(frame: int) -> Canvas:
    c = Canvas(22, 22)
    bob = frame  # frame 1 sits a pixel lower: a bouncy duck-walk
    # back foot + back shin (the far leg)
    back_x = 12 if frame == 0 else 11
    c.rect(back_x, 17 + bob, back_x + 2, 19, APER_BLACK)
    c.rect(back_x - 1, 20, back_x + 3, 20, LOAFER)
    c.rect(back_x - 1, 21, back_x + 3, 21, LOAFER_DARK)
    # grey jacket hanging off the back
    c.rect(12, 8 + bob, 17, 17 + bob, JACKET)
    c.rect(17, 9 + bob, 17, 17 + bob, JACKET_DARK)
    c.rect(12, 17 + bob, 17, 17 + bob, JACKET_DARK)
    c.rect(14, 11 + bob, 14, 16 + bob, JACKET_DARK)  # empty sleeve crease
    # hips and thigh: squatting low, knee pointing forward (left)
    c.rect(9, 14 + bob, 15, 17 + bob, APER_BLACK)
    c.rect(4, 13 + bob, 10, 15 + bob, APER_BLACK)
    c.rect(4, 13 + bob, 9, 13 + bob, APER_BLACK_LIT)
    # front shin down to the front loafer
    front_x = 5 if frame == 0 else 6
    c.rect(front_x, 16 + bob, front_x + 2, 19, APER_BLACK)
    lift = 1 if frame == 1 else 0
    c.rect(front_x - 2, 20 - lift, front_x + 2, 20 - lift, LOAFER)
    c.rect(front_x - 2, 21 - lift, front_x + 2, 21 - lift, LOAFER_DARK)
    # black tee
    c.rect(6, 8 + bob, 12, 14 + bob, APER_BLACK)
    c.rect(6, 8 + bob, 7, 13 + bob, APER_BLACK_LIT)
    # gold chain (a V) with a cross
    for x, y in ((7, 8), (8, 9), (9, 10), (10, 9), (11, 8)):
        c.dot(x, y + bob, GOLD)
    c.rect(9, 11 + bob, 9, 13 + bob, GOLD)
    c.dot(8, 12 + bob, GOLD_DARK)
    c.dot(10, 12 + bob, GOLD_DARK)
    # arm resting on the knee, hand dangling in front
    c.rect(5, 9 + bob, 6, 10 + bob, APER_BLACK)  # sleeve
    c.rect(4, 11 + bob, 5, 12 + bob, SKIN)
    c.rect(3, 13 + bob, 4, 13 + bob, SKIN)
    c.rect(2, 14 + bob, 3, 15 + bob, SKIN)
    c.dot(2, 16 + bob, SKIN_SHADE)
    # head: yellow skin, short black hair, sunglasses, stubble
    hy = bob
    c.rect(5, 1 + hy, 12, 7 + hy, SKIN)
    c.rect(5, 0 + hy, 12, 1 + hy, APER_BLACK)
    c.rect(11, 2 + hy, 12, 3 + hy, APER_BLACK)  # hair at the back of the head
    c.dot(12, 4 + hy, SKIN_SHADE)  # ear
    c.rect(5, 3 + hy, 9, 3 + hy, SHADES)  # sunglasses
    c.rect(5, 4 + hy, 6, 4 + hy, SHADES)
    c.rect(8, 4 + hy, 9, 4 + hy, SHADES)
    c.dot(5, 3 + hy, SHADES_GLINT)
    c.dot(8, 3 + hy, SHADES_GLINT)
    c.rect(6, 7 + hy, 11, 7 + hy, SKIN_SHADE)  # stubble along the jaw
    c.dot(6, 6 + hy, DARK)  # mouth
    c.rect(2, 6 + hy, 5, 6 + hy, CIG)  # cigarette
    c.dot(1, 6 + hy, CIG_TIP)
    c.rect(9, 7 + hy, 10, 7 + hy, SKIN)  # neck
    c.outline()
    return c


BIN_GREEN, BIN_LIGHT, BIN_DARK, BIN_LID = (44, 132, 68), (78, 172, 98), (30, 96, 50), (28, 86, 44)


def draw_bin(frame: int) -> Canvas:
    c = Canvas(18, 22)
    # body: a slightly tapered box with ribs
    for y in range(6, 19):
        inset = (y - 6) // 6
        c.rect(2 + inset, y, 15 - inset, y, BIN_GREEN)
        c.dot(2 + inset, y, BIN_LIGHT)
        c.dot(15 - inset, y, BIN_DARK)
    for x in (6, 11):
        c.rect(x, 7, x, 17, BIN_DARK)
    # angry face: slanted brows, white eyes, jagged mouth
    c.rect(4, 8, 6, 8, DARK)
    c.dot(6, 9, DARK)
    c.rect(11, 8, 13, 8, DARK)
    c.dot(11, 9, DARK)
    c.rect(4, 10, 6, 11, WHITE)
    c.rect(11, 10, 13, 11, WHITE)
    c.dot(5 if frame == 0 else 4, 11, DARK)
    c.dot(12 if frame == 0 else 11, 11, DARK)
    c.rect(5, 13, 12, 15, (22, 34, 26))
    for x in range(5, 13, 2):
        c.dot(x, 13, WHITE)
        c.dot(x + 1, 15, WHITE)
    # small recycling triangle
    for x, y in ((8, 16), (9, 16), (7, 17), (10, 17), (7, 18), (8, 18), (9, 18), (10, 18)):
        c.dot(x, y, WHITE)
    # wheels
    for wx in (3, 12):
        c.rect(wx, 19, wx + 2, 21, DARK)
        c.dot(wx + 1, 20, (150, 150, 160) if frame == 0 else (90, 90, 100))
    # lid: shut on frame 0, flipped open with rubbish peeking out on frame 1
    if frame == 0:
        c.rect(1, 4, 16, 5, BIN_LID)
        c.rect(13, 3, 15, 3, BIN_LID)  # handle
    else:
        c.rect(3, 4, 6, 5, (240, 210, 60))   # banana peel
        c.rect(8, 4, 10, 5, WHITE)           # paper
        c.rect(12, 4, 13, 5, (210, 60, 60))  # can
        c.rect(1, 1, 16, 2, BIN_LID)         # lid lifted up
        c.rect(1, 3, 1, 5, BIN_LID)          # hinge side
    c.outline()
    return c


# --------------------------------------------------------------------------- new level enemies
# More ORIGINAL characters (drawn facing LEFT; the game mirrors them):
# * "niva"     - a small 3-door Soviet-style 4x4 (no badge or lettering), white or all black
# * "cart_guy" - a scruffy guy in a long coat and beanie pushing a shopping cart full of bags
# * "cleaner"  - a mall cleaner in a blue uniform and cap, swinging a mop
# plus the spitter's mouth-open frame, its water drop, the cleaner's wet-floor puddle and sign,
# and the ice surface for slippery floors and platforms.
NIVA, NIVA_DARK, NIVA_LIGHT = (126, 140, 76), (88, 98, 50), (166, 180, 108)
TYRE, HUB = (30, 28, 34), (150, 152, 162)
GLASS_DARK = (64, 84, 112)
COAT_BROWN, COAT_BROWN_DARK = (112, 84, 56), (78, 56, 38)
BEARD = (120, 96, 72)
CART, CART_DARK = (176, 182, 196), (110, 116, 130)
UNIFORM, UNIFORM_DARK = (54, 104, 186), (34, 70, 132)
MOP_HANDLE, MOP_HEAD = (172, 128, 80), (236, 236, 226)
WATER, WATER_LIGHT, WATER_DARK = (110, 190, 255), (210, 240, 255), (60, 130, 220)
ICE, ICE_LIGHT, ICE_DARK = (168, 222, 248), (236, 250, 255), (116, 180, 222)


NIVA_PALETTES = {
    "cream": {"body": (244, 244, 240), "shade": (206, 210, 210), "light": (255, 255, 255), "trim": (30, 30, 34)},
    "black": {"body": (40, 40, 46), "shade": (24, 24, 28), "light": (92, 94, 106), "trim": (66, 68, 74)},
}
## the body's top edge per column at the back (x >= 41): a rounded roof corner, then a rear that
## leans forward at the top and is fullest at the bottom
NIVA_REAR_TOP = {41: 3, 42: 4, 43: 5, 44: 6, 45: 8, 46: 10, 47: 12}


def draw_niva(frame: int, colour: str = "cream") -> Canvas:
    """A small 3-door Soviet-style 4x4 in side view, facing left (no badge or lettering): long,
    nearly flat bonnet, strongly raked windscreen, long flat roof that rounds off at the back into a
    rear that leans forward at the top; one long door window, a black pillar, a big rear side
    window whose back edge slants forward, two angled vent slits on the rear pillar; big rounded
    wheel arches over large 5-spoke wheels; round headlight, tall tail light, black bumpers and sill."""
    p = NIVA_PALETTES[colour]
    body, shade, light, trim = p["body"], p["shade"], p["light"], p["trim"]
    glass, glass_lit = (40, 46, 58), (96, 112, 132)
    W, H = 49, 23
    c = Canvas(W, H)
    wheels = (10, 36)
    wy = 18.5  # wheel centre height
    # side of the body: from the nose to the tail, bonnet line at y 9, sill at y 17
    for x in range(1, 48):
        if x < 4:
            top = 10
        elif x < 16:
            top = 9
        elif x < 23:  # the raked windscreen rises from the bonnet to the roof
            top = 9 - round((x - 16) * 0.85)
        else:
            top = NIVA_REAR_TOP.get(x, 3)
        c.rect(x, top, x, 17, body)
    c.rect(4, 9, 15, 9, light)          # bonnet edge catches the light
    c.rect(23, 3, 41, 3, light)         # roof edge
    for x, y in NIVA_REAR_TOP.items():  # the rounded corner and the leaning rear catch the light too
        c.dot(x, y, light)
    c.rect(23, 2, 41, 2, SNOW)          # snow on the roof
    c.dot(42, 3, SNOW)
    c.rect(1, 16, 47, 17, shade)        # lower body in shadow
    c.rect(2, 13, 46, 13, shade)        # crease along the whole side
    # windows: windscreen, long door window, black pillar, big rear side window
    for x in range(17, 23):
        c.rect(x, 9 - round((x - 16) * 0.85) + 1, x, 8, glass)
    c.dot(19, 7, glass_lit)
    c.rect(23, 4, 31, 8, glass)
    c.rect(24, 4, 25, 4, glass_lit)
    c.rect(32, 4, 33, 8, trim)          # B-pillar
    for y in range(4, 9):               # rear side window: its back edge slants forward at the top
        c.rect(34, y, 38 + (y - 4) // 2, y, glass)
    c.rect(35, 4, 36, 4, glass_lit)
    for x0 in (41, 43):                 # two angled vent slits on the rear pillar, parallel to it
        for k in range(4):
            c.dot(x0 + k // 2, 5 + k, trim)
    c.rect(25, 5, 27, 8, SKIN)          # the angry driver
    c.dot(25, 6, DARK)
    c.dot(26, 7, (230, 90, 70))
    # door shut lines, handle, mirror, fuel flap, side indicator
    c.rect(22, 9, 22, 16, shade)
    c.rect(33, 9, 33, 16, shade)
    c.rect(29, 10, 31, 10, trim)
    c.rect(21, 8, 22, 9, trim)          # side mirror
    c.rect(37, 11, 38, 12, shade)       # fuel flap
    c.dot(8, 11, (240, 150, 40))        # side indicator
    # front: round headlight in a black surround, bumper
    c.rect(0, 10, 2, 13, trim)
    c.rect(1, 10, 2, 12, (255, 248, 210))
    c.dot(1, 10, (255, 255, 255))
    c.rect(0, 14, 5, 15, trim)          # front bumper
    # back: tall tail light low on the rear corner, black bumper, mud flap behind the rear wheel
    c.rect(46, 12, 47, 14, (220, 40, 40))
    c.dot(46, 12, (255, 120, 110))
    c.rect(43, 15, 48, 16, trim)        # rear bumper
    c.rect(43, 17, 44, 20, trim)        # mud flap
    c.rect(4, 17, 42, 17, trim)         # black sill between the arches
    # big rounded wheel arches: carve the dark arch, then a body-coloured lip around it
    for wx in wheels:
        for x in range(wx - 8, wx + 9):
            for y in range(10, H):
                if not (0 <= x < W):
                    continue
                d = math.hypot(x + 0.5 - (wx + 0.5), y + 0.5 - wy)
                if d <= 6.0 and y >= 12:
                    c.dot(x, y, (18, 18, 22))
                elif d <= 7.0 and y >= 11 and c.px[x, y][3]:
                    c.dot(x, y, shade)  # the arch lip
    # large wheels: chunky tyres, dark rims with five light spokes that turn between frames
    for wx in wheels:
        fill_ellipse(c, wx + 0.5, wy, 5.0, 5.0, lambda x, y, r: (24, 22, 26) if r > 0.68 else (52, 54, 60))
        for k in range(5):
            ang = 2 * math.pi * k / 5 + (math.pi / 5 if frame else 0)
            for t in (1.0, 2.0, 3.0):
                c.dot(round(wx + 0.5 + math.cos(ang) * t - 0.5), round(wy + math.sin(ang) * t - 0.5), (226, 226, 232))
        c.dot(wx, round(wy - 0.5), (150, 152, 160))  # hub
    c.outline()
    return c


def draw_cart_guy(frame: int) -> Canvas:
    c = Canvas(28, 24)
    # shopping cart in front (left), full of bags
    for x in range(1, 13):
        c.dot(x, 9, CART)
        c.dot(x, 17, CART)
    for y in range(9, 18):
        for x in range(1, 13, 3):
            c.dot(x + (y - 9) // 6, y, CART_DARK)
    c.rect(1, 9, 12, 9, CART)
    c.rect(3, 5, 6, 9, (200, 60, 60))     # bags poking out
    c.rect(7, 4, 11, 9, (80, 120, 180))
    c.rect(4, 6, 5, 6, (240, 240, 230))
    c.rect(12, 9, 15, 10, CART_DARK)      # handle
    for wx in (3, 11):
        c.rect(wx, 19, wx + 1, 20, TYRE)
    c.rect(2, 18, 13, 18, CART_DARK)
    # the man, leaning on the handle
    lx = 19 if frame == 0 else 18
    c.rect(lx, 18, lx + 1, 21, (60, 54, 60))   # legs
    c.rect(22, 18, 23, 21, (60, 54, 60))
    c.rect(lx - 1, 22, lx + 2, 22, (40, 34, 30))  # worn boots
    c.rect(21, 22, 24, 22, (40, 34, 30))
    c.rect(16, 8, 25, 19, COAT_BROWN)      # long coat with patches
    c.rect(23, 9, 25, 19, COAT_BROWN_DARK)
    c.rect(18, 14, 19, 15, (150, 120, 70))
    c.rect(22, 11, 23, 12, (90, 110, 80))
    c.rect(14, 10, 17, 11, COAT_BROWN)     # arm on the handle
    c.rect(13, 10, 14, 11, SKIN)
    c.rect(17, 2, 24, 8, SKIN)             # head
    c.rect(17, 1, 24, 3, (90, 60, 140))    # knit beanie
    c.dot(20, 0, (200, 200, 210))
    c.dot(18, 4, DARK)                     # eye, a tired brow
    c.dot(19, 3, DARK)  # tired brow
    c.rect(16, 5, 22, 9, BEARD)            # big beard
    c.dot(17, 6, DARK)                     # mouth in the beard
    c.dot(24, 5, SKIN_SHADE)               # ear
    c.outline()
    return c


def draw_cleaner(frame: int) -> Canvas:
    c = Canvas(24, 24)
    # mop held out in front (left), swinging between frames
    head_x = 1 if frame == 0 else 3
    for k in range(9):
        c.dot(head_x + 3 + k, round(20 - k * 1.2), MOP_HANDLE)
    c.rect(head_x, 20, head_x + 5, 22, MOP_HEAD)
    for x in range(head_x, head_x + 6, 2):
        c.dot(x, 22, (200, 200, 190))
    # body in a blue uniform
    lx = 13 if frame == 0 else 12
    c.rect(lx, 17, lx + 1, 21, UNIFORM_DARK)
    c.rect(16, 17, 17, 21, UNIFORM_DARK)
    c.rect(lx - 1, 22, lx + 2, 22, DARK)
    c.rect(15, 22, 18, 22, DARK)
    c.rect(11, 8, 19, 17, UNIFORM)
    c.rect(17, 9, 19, 16, UNIFORM_DARK)
    c.rect(13, 10, 15, 11, (250, 220, 60))  # name badge
    c.rect(9, 10, 12, 11, UNIFORM)          # arms on the mop
    c.rect(8, 10, 9, 12, SKIN)
    c.rect(11, 2, 18, 8, SKIN)              # head
    c.rect(11, 1, 18, 2, UNIFORM_DARK)      # cap
    c.rect(8, 2, 11, 2, UNIFORM_DARK)       # visor
    c.dot(12, 4, DARK)                      # eye
    c.rect(12, 6, 13, 6, DARK)              # grumpy mouth
    c.dot(18, 4, SKIN_SHADE)
    c.outline()
    return c


def draw_aper_spit() -> Canvas:
    """The sunglasses guy, mouth wide open, spitting (his cigarette dangles)."""
    c = draw_aper(0)
    c.rect(2, 6, 5, 6, (0, 0, 0, 0))   # cigarette out of the mouth...
    c.rect(4, 8, 6, 8, CIG)            # ...dangling lower
    c.dot(3, 8, CIG_TIP)
    c.rect(5, 5, 7, 6, DARK)           # wide open mouth
    c.dot(4, 5, WATER)
    c.dot(3, 5, WATER_LIGHT)
    c.dot(2, 5, WATER)
    c.outline()
    return c


def water_drop() -> Canvas:
    c = Canvas(7, 5)
    fill_ellipse(c, 3.5, 2.5, 3.2, 2.0, lambda x, y, r: WATER_LIGHT if r < 0.4 and x < 3 else WATER)
    c.dot(6, 2, WATER_DARK)
    return c


def puddle() -> Canvas:
    c = Canvas(26, 4)
    fill_ellipse(c, 13, 2, 12.5, 2, lambda x, y, r: WATER_LIGHT if r < 0.35 else (WATER if r < 0.8 else WATER_DARK))
    for x in (6, 15, 19):
        c.dot(x, 1, (255, 255, 255))
    return c


def wet_sign() -> Canvas:
    c = Canvas(9, 12)
    for y in range(1, 11):  # yellow A-frame
        half = 1 + y // 3
        c.rect(4 - half, y, 4 + half, y, (250, 210, 40))
    c.rect(4, 3, 4, 6, DARK)  # "!"
    c.dot(4, 8, DARK)
    c.rect(0, 11, 8, 11, (180, 150, 30))
    c.outline()
    return c


def ice_top() -> Canvas:
    """A glossy ice skin over one 64-px floor tile (16x6, saved 4x = 64x24)."""
    c = Canvas(16, 6)
    c.rect(0, 0, 15, 5, ICE)
    c.rect(0, 0, 15, 0, ICE_LIGHT)
    c.rect(0, 5, 15, 5, ICE_DARK)
    for x, y in ((2, 2), (3, 2), (4, 3), (9, 1), (10, 2), (13, 3)):  # shiny streaks
        c.dot(x, y, ICE_LIGHT)
    c.dot(7, 4, ICE_DARK)
    return c


def make_new_enemies() -> None:
    out = ROOT / "assets/enemies"
    for frame, suffix in enumerate("ab"):
        draw_niva(frame, "cream").save(out / f"niva_walk_{suffix}_pixel.png")
        draw_niva(frame, "black").save(out / f"niva_black_walk_{suffix}_pixel.png")
        draw_cart_guy(frame).save(out / f"cart_guy_walk_{suffix}_pixel.png")
        draw_cleaner(frame).save(out / f"cleaner_walk_{suffix}_pixel.png")
    draw_aper_spit().save(out / "aper_spit_pixel.png")
    water_drop().save(out / "water_drop.png")
    puddle().save(out / "puddle.png")
    wet_sign().save(out / "wet_sign.png")
    ice_top().save(ROOT / "assets/tiles/ice_top.png")


def make_level_enemies() -> None:
    out = ROOT / "assets/enemies"
    for frame, suffix in enumerate("ab"):
        draw_aper(frame).save(out / f"aper_walk_{suffix}_pixel.png")
        draw_bin(frame).save(out / f"bin_walk_{suffix}_pixel.png")
    make_new_enemies()


HEART = [  # 9x9 pickup heart: o = outline, r = red, p = pink shine, d = dark red
    ".oo...oo.",
    "orro.orro",
    "orpprrrro",
    "orprrrrro",
    "orrrrrrro",
    ".orrrrdo.",
    "..orrdo..",
    "...odo...",
    "....o....",
]
HEART_COLOURS = {"o": INK, "r": (232, 52, 82), "p": (255, 170, 190), "d": (168, 28, 56)}


def make_heart() -> None:
    c = Canvas(len(HEART[0]), len(HEART))
    for y, row in enumerate(HEART):
        for x, ch in enumerate(row):
            if ch in HEART_COLOURS:
                c.dot(x, y, HEART_COLOURS[ch])
    c.save(ROOT / "assets/heart.png")


# --------------------------------------------------------------------------- snowballs
SNOW_LIT, SNOW, SNOW_MID, SNOW_SHADE = (255, 255, 255), (232, 242, 255), (196, 214, 238), (150, 172, 210)


def draw_snowball(size: int, seed: int) -> Canvas:
    """A packed snowball, lit from the upper left, with a few lumpy specks so it reads as snow."""
    import random
    rnd = random.Random(seed)
    c = Canvas(size + 2, size + 2)
    r = size / 2
    centre = r + 1

    def shade(x: int, y: int, d: float) -> tuple:
        light = ((x + 0.5 - centre) * -0.7 + (y + 0.5 - centre) * -0.7) / r  # -1 (dark) .. 1 (lit)
        if d > 0.86 and light < 0.2:
            return SNOW_SHADE
        if light > 0.55 and d < 0.7:
            return SNOW_LIT
        if light < -0.35:
            return SNOW_MID
        return SNOW

    fill_ellipse(c, centre, centre, r, r, shade)
    for _ in range(size // 2):  # lumps
        x, y = rnd.randint(2, size - 1), rnd.randint(2, size - 1)
        if (x + 0.5 - centre) ** 2 + (y + 0.5 - centre) ** 2 < (r - 1.5) ** 2:
            c.dot(x, y, SNOW_MID if rnd.random() < 0.6 else SNOW_LIT)
    c.outline()
    return c


def make_snowballs() -> None:
    draw_snowball(7, 1).save(ROOT / "assets/snowball.png")       # thrown: 36x36
    draw_snowball(20, 2).save(ROOT / "assets/snowball_big.png")  # rolled: 88x88


# --------------------------------------------------------------------------- FreeBSD sticker (HD)
# The sticker on the battle cruiser's front plate, drawn smooth at full resolution (see below).
STICKER_W, STICKER_H = 62, 48
STICKER_PAPER, STICKER_SHADOW, STICKER_EDGE_HD = (248, 248, 242), (222, 222, 214), (176, 176, 170)
ORB, ORB_DARK, ORB_DEEP, ORB_LIGHT, ORB_SHINE = (210, 34, 44), (162, 18, 32), (112, 8, 22), (246, 96, 96), (255, 214, 214)
STICKER_INK = (40, 38, 46)


def make_bsd_sticker_hd() -> None:
    """The FreeBSD sticker on the battle cruiser's front plate, drawn smooth at full resolution
    (124x96 px - the plate area of the ship sprite; the game lays it over the ship in BossRig).
    Our own glossy rendering in the spirit of the FreeBSD mark: a red sphere with horns, a lighter
    swoosh and a shine, and the word underneath. Super-sampled 4x for smooth edges.
    To use the official logo instead, put a 124x96 PNG at assets/boss/bsd_sticker.png (running
    this tool again would overwrite it)."""
    from PIL import ImageDraw, ImageFilter, ImageFont
    W, H, S = 124, 96, 4

    def box(*v):
        return [x * S for x in v]

    img = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # paper: rounded white sticker with a soft edge, and a peeling top-right corner
    d.rounded_rectangle(box(1, 1, W - 2, H - 2), radius=9 * S, fill=(176, 176, 170, 255))
    d.rounded_rectangle(box(2, 2, W - 3, H - 3), radius=8 * S, fill=(250, 250, 245, 255))
    d.rounded_rectangle(box(4, H - 9, W - 5, H - 4), radius=3 * S, fill=(236, 236, 230, 255))
    peel = 13
    d.polygon([(x * S, y * S) for x, y in ((W - 2 - peel, 1), (W - 1, 1), (W - 1, 2 + peel))], fill=(0, 0, 0, 0))
    d.polygon([(x * S, y * S) for x, y in ((W - 2 - peel, 2), (W - 3, 2 + peel), (W - 4 - peel, 3 + peel))],
              fill=(206, 206, 198, 255), outline=(160, 160, 152, 255), width=S)

    cx, cy, r = 62.0, 39.0, 25.0
    # horns behind the sphere: cones curving outward and up, shaded
    for side in (-1, 1):
        def horn_pt(t, edge):
            # centre line from the sphere's shoulder out to the tip, bulging outward
            bx = cx + side * (14 + 11 * t + 5 * math.sin(math.pi * t))
            by = cy - 15 - 23 * t + 3 * t * t
            width = 8.5 * (1 - t) ** 0.75
            nx, ny = (1 if side > 0 else -1) * 0.85, 0.5  # roughly perpendicular to the curve
            return (bx + edge * width * nx, by + edge * width * ny)
        outline = [horn_pt(t / 20, -1) for t in range(21)] + [horn_pt(t / 20, 1) for t in range(20, -1, -1)]
        d.polygon([(x * S, y * S) for x, y in outline], fill=(150, 14, 26, 255))
        inner = [horn_pt(t / 20, -0.55) for t in range(19)] + [horn_pt(t / 20, 0.35) for t in range(18, -1, -1)]
        d.polygon([(x * S, y * S) for x, y in inner], fill=(214, 40, 44, 255))
        hl = [horn_pt(t / 20, -0.45) for t in range(4, 15)]
        d.line([(x * S, y * S) for x, y in hl], fill=(255, 140, 120, 255), width=int(1.6 * S))
    # the sphere: dark rim, red body, then a lighter swoosh on the lower right
    d.ellipse(box(cx - r - 1.2, cy - r - 1.2, cx + r + 1.2, cy + r + 1.2), fill=(104, 6, 18, 255))
    sphere = Image.new("RGBA", img.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(sphere)
    for k in range(40):  # radial shading: darker towards the lower right
        t = k / 39
        col = (int(150 + 80 * (1 - t)), int(14 + 26 * (1 - t)), int(26 + 18 * (1 - t)), 255)
        rr = r * (1 - 0.55 * t)
        ox, oy = -7 * t, -7 * t
        sd.ellipse(box(cx + ox - rr, cy + oy - rr, cx + ox + rr, cy + oy + rr), fill=col)
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).ellipse(box(cx - r, cy - r, cx + r, cy + r), fill=255)
    swoosh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(swoosh).ellipse(box(cx - 6, cy - 14, cx + r + 22, cy + r + 18), fill=(244, 92, 70, 150))
    ImageDraw.Draw(swoosh).ellipse(box(cx + 1, cy - 9, cx + r + 26, cy + r + 24), fill=(0, 0, 0, 0))
    sphere.alpha_composite(swoosh)
    img.paste(sphere, (0, 0), Image.composite(sphere, Image.new("RGBA", img.size), mask).getchannel("A"))
    # glossy shine: a soft white oval on the upper left plus a small bright spot
    shine = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(shine).ellipse(box(cx - 19, cy - 20, cx + 1, cy - 6), fill=(255, 255, 255, 120))
    shine = shine.filter(ImageFilter.GaussianBlur(2.2 * S))
    img.alpha_composite(shine)
    d = ImageDraw.Draw(img)
    d.ellipse(box(cx - 15, cy - 17, cx - 9, cy - 12), fill=(255, 255, 255, 230))
    # the word underneath
    font = ImageFont.truetype(str(ROOT / "assets/fonts/DejaVuSansMono-Bold.ttf"), 18 * S)
    text = "FreeBSD"
    tw = d.textlength(text, font=font)
    d.text(((W * S - tw) / 2, 69 * S), text, font=font, fill=(32, 30, 38, 255))
    img.resize((W, H), Image.LANCZOS).save(ROOT / "assets/boss/bsd_sticker.png")


def make_spaceship() -> None:
    out = ROOT / "assets/boss"
    ship_back().save(out / "ship_back.png")
    for phase in range(3):
        ship_front(phase).save(out / f"ship_front_{phase}.png")
    make_bsd_sticker_hd()


# --------------------------------------------------------------------------- Snowy Street extras
# ORIGINAL art for the longer level 1 (python tools/make_pixel_art.py street):
# * "pigeon"     - a city pigeon flapping along (enemy; 2 frames, facing LEFT)
# * bus stop     - a 4x3-tile snowy shelter: solid left side panel and roof, open on the right
# * terminal     - the orange ticket terminal inside it (ready, and used with a green tick)
PIGEON, PIGEON_DARK, PIGEON_LIGHT = (150, 158, 178), (98, 104, 124), (196, 202, 218)
NECK_GREEN, NECK_PURPLE = (82, 166, 128), (150, 96, 176)
SHELTER, SHELTER_DARK, SHELTER_LIGHT = (46, 108, 124), (28, 70, 82), (88, 156, 170)
SHELTER_GLASS = (150, 206, 230, 110)
SNOW, SNOW_SHADE = (244, 248, 255), (200, 214, 236)
BENCH, BENCH_DARK = (160, 108, 62), (112, 72, 40)
TERMINAL, TERMINAL_DARK, TERMINAL_LIGHT = (255, 138, 28), (196, 90, 10), (255, 190, 110)


def draw_pigeon(frame: int) -> Canvas:
    c = Canvas(18, 13)
    fill_ellipse(c, 10, 7.5, 5.5, 3.2, lambda x, y, r: PIGEON_LIGHT if y < 6 else PIGEON)   # body
    c.rect(15, 6, 17, 8, PIGEON_DARK)                                                       # tail
    c.rect(17, 6, 17, 8, DARK)
    fill_ellipse(c, 4.5, 4.5, 2.6, 2.6, lambda x, y, r: PIGEON)                            # head
    c.rect(5, 6, 7, 7, NECK_GREEN)
    c.dot(6, 7, NECK_PURPLE)
    c.dot(7, 6, NECK_PURPLE)
    c.rect(1, 4, 2, 4, (70, 66, 76))                                                       # beak
    c.dot(2, 3, WHITE)
    c.dot(4, 3, (255, 140, 40))                                                            # eye
    if frame == 0:  # wings up
        fill_poly(c, [(8, 6), (14, 6), (13, 0), (10, 1)], lambda x, y: PIGEON_DARK if y < 2 else PIGEON)
        c.rect(11, 2, 12, 2, DARK)
        c.rect(11, 4, 13, 4, DARK)
    else:  # wings down
        fill_poly(c, [(8, 8), (14, 8), (14, 13), (10, 12)], lambda x, y: PIGEON_DARK if y > 11 else PIGEON)
        c.rect(11, 9, 13, 9, DARK)
        c.rect(11, 11, 13, 11, DARK)
    c.dot(9, 11, (232, 124, 136))  # tucked feet
    c.dot(11, 11, (232, 124, 136))
    c.outline()
    return c


IRON, IRON_LIGHT, ROOF_RED = (30, 32, 36), (84, 88, 96), (150, 38, 44)


def bus_stop() -> Canvas:
    """64x48 (4x3 tiles at 16 px). The left 4 px are the solid side panel, the top 5 rows the roof.
    Styled after Yerevan's wrought-iron shelters: arched lace fascia with a rosette, red underside,
    ornate iron columns, poster glass and a bench."""
    c = Canvas(64, 48)
    c.rect(6, 11, 59, 40, SHELTER_GLASS)                   # back wall glass
    c.rect(8, 14, 20, 34, (40, 110, 200))                  # posters: blue, yellow (no text)
    c.rect(9, 16, 19, 20, (220, 60, 70))
    c.rect(22, 14, 34, 34, (240, 196, 60))
    c.rect(24, 18, 32, 28, (196, 140, 40))
    for x in (6, 21, 35, 59):
        c.rect(x, 9, x, 40, IRON)                          # mullions
    c.rect(6, 40, 59, 40, IRON)
    c.rect(26, 36, 56, 37, BENCH)                          # bench
    c.rect(26, 38, 56, 38, BENCH_DARK)
    for x in (28, 54):
        c.rect(x, 39, x + 1, 47, IRON)
    for x in (0, 60):                                      # ornate iron columns
        c.rect(x, 6, x + 3, 47, IRON)
        c.rect(x + 1, 6, x + 1, 47, IRON_LIGHT)
        for y in range(12, 44, 5):
            c.rect(x, y, x + 3, y, IRON_LIGHT)             # rings on the column
        c.rect(x - (1 if x else 0), 45, x + 3 + (1 if x else 0), 47, IRON)  # foot
    c.rect(4, 9, 59, 10, ROOF_RED)                         # red roof underside
    for x in range(64):                                    # arched lace fascia (rows 1-8)
        top = 1 + round(3 * ((x - 31.5) / 31.5) ** 2)
        c.rect(x, top, x, 8, IRON)
        c.dot(x, top, IRON_LIGHT)
        for y in range(top + 2, 8):
            if (x + y) % 4 == 0 or (x - y) % 4 == 0:
                c.dot(x, y, IRON_LIGHT)                    # lacework: a diamond lattice
        c.dot(x, top - 1, SNOW)                            # snow on the arch
        if x % 7 == 3:
            c.dot(x, top - 2 if top > 1 else top - 1, SNOW_SHADE)
    fill_ellipse(c, 31.5, 4.5, 3.6, 3.6, lambda x, y, r: IRON_LIGHT if r > 0.7 else IRON)  # rosette
    c.rect(31, 4, 32, 5, (210, 170, 70))
    c.rect(0, 8, 63, 8, IRON_LIGHT)                        # fascia bottom rail
    return c


def terminal(used: bool) -> Canvas:
    c = Canvas(10, 20)
    c.rect(4, 11, 5, 19, (120, 124, 136))                  # post
    c.rect(3, 19, 6, 19, (90, 94, 106))
    c.rect(1, 1, 8, 11, TERMINAL)                          # orange box
    c.rect(1, 1, 8, 1, TERMINAL_LIGHT)
    c.rect(8, 2, 8, 11, TERMINAL_DARK)
    c.rect(2, 3, 7, 6, (30, 36, 48))                       # screen
    if used:
        for x, y in ((3, 5), (4, 6), (5, 5), (6, 4)):
            c.dot(x, y, (90, 230, 120))                     # green tick
    else:
        c.rect(3, 4, 6, 5, (90, 200, 255))
    c.rect(3, 8, 6, 8, DARK)                               # card slot
    c.dot(7, 9, (90, 230, 120) if used else (255, 60, 60))  # little light
    c.outline()
    return c


# "scrubber": a ride-on mall floor-scrubbing machine with a cleaner (blue uniform) driving it -
# spinning brush in front, squeegee and a wet trail behind, amber beacon on a pole. Facing LEFT.
SCRUBBER, SCRUBBER_DARK, SCRUBBER_LIGHT = (250, 196, 40), (196, 144, 20), (255, 230, 120)


def draw_scrubber(frame: int) -> Canvas:
    c = Canvas(36, 25)
    c.rect(4, 12, 31, 20, SCRUBBER)                        # body
    c.rect(4, 12, 31, 12, SCRUBBER_LIGHT)
    c.rect(4, 19, 31, 20, SCRUBBER_DARK)
    c.rect(2, 14, 3, 20, SCRUBBER)                         # rounded nose
    c.rect(26, 14, 30, 17, (110, 170, 230))                # clean-water tank window
    c.rect(22, 6, 24, 12, (60, 62, 72))                    # seat back
    c.rect(17, 6, 21, 11, UNIFORM)                         # driver
    c.rect(17, 11, 21, 11, UNIFORM_DARK)
    fill_ellipse(c, 19.5, 3.5, 2.6, 2.6, lambda x, y, r: SKIN)
    c.rect(17, 0, 22, 1, UNIFORM_DARK)                     # cap
    c.rect(15, 1, 16, 1, UNIFORM_DARK)                     # peak
    c.dot(18, 3, DARK)                                     # eye
    c.rect(12, 7, 16, 8, UNIFORM)                          # arms on the wheel
    c.rect(9, 6, 10, 12, (60, 62, 72))                     # steering column
    c.rect(8, 5, 12, 5, DARK)
    c.rect(30, 2, 30, 11, (60, 62, 72))                    # beacon pole
    c.rect(29, 0, 31, 1, (255, 170, 30) if frame == 0 else (150, 90, 20))
    fill_ellipse(c, 8, 22, 4.5, 2.2, lambda x, y, r: (70, 72, 84))  # brush
    for x in range(4, 13, 2):
        c.dot(x + frame, 23, (190, 190, 200))
    fill_ellipse(c, 26, 21.5, 3, 3, lambda x, y, r: TYRE if r > 0.45 else HUB)  # rear wheel
    c.rect(31, 22, 33, 22, (60, 62, 72))                   # squeegee
    c.outline()
    c.rect(33, 24, 35, 24, WATER)                          # wet trail
    return c


def make_street_extras() -> None:
    out = ROOT / "assets/enemies"
    for frame, suffix in enumerate("ab"):
        draw_pigeon(frame).save(out / f"pigeon_walk_{suffix}_pixel.png")
        draw_scrubber(frame).save(out / f"scrubber_walk_{suffix}_pixel.png")
    bus_stop().save(ROOT / "assets/xmas/bus_stop.png")
    terminal(False).save(ROOT / "assets/xmas/terminal.png")
    terminal(True).save(ROOT / "assets/xmas/terminal_used.png")


# --------------------------------------------------------------------------- level 4 (the station)
# `python tools/make_pixel_art.py matrix` - only these. All ORIGINAL designs:
# * "robot"    - an AI-driven chrome combat robot (red visor, glowing red core, arm blaster), facing
#                LEFT, two walk frames and a firing frame; and its red laser bolt
# * "pstation" - metro platform tiles (concrete edge, yellow safety line, green-grey wall tiles)
# * the missing-texture checker, a ringing payphone (the level's exit), the station wall strip
#   (with holes: unbuilt wall) and a two-car metro train seen from the platform
CHROME, CHROME_LIGHT, CHROME_DARK = (184, 190, 202), (236, 240, 246), (104, 110, 124)
JOINT, CORE = (56, 60, 72), (255, 48, 40)
RED_GLOW = (255, 150, 120)
TILE_SETS["pstation"] = {"top": (198, 204, 196), "top_shade": (150, 158, 150), "body": (72, 90, 80),
                         "dark": (50, 64, 56), "spot": (86, 106, 94)}
MISSING = (255, 0, 220)


def draw_robot(frame: int, firing: bool = False) -> Canvas:
    c = Canvas(22, 28)
    # legs: hydraulic shins, stepping on the walk frames
    stride = 0 if firing else (2 if frame == 0 else -2)
    for x0, dx in ((8, -stride), (12, stride)):
        c.rect(x0 + dx // 2, 19, x0 + 2 + dx // 2, 22, CHROME_DARK)   # thigh
        c.rect(x0 + dx, 23, x0 + 2 + dx, 26, CHROME)                  # shin
        c.dot(x0 + 1 + dx, 23, JOINT)                                 # knee
        c.rect(x0 - 1 + dx, 27, x0 + 2 + dx, 27, JOINT)               # foot
    c.rect(8, 17, 14, 18, JOINT)                                      # pelvis
    # torso: chrome plates, ribs and the glowing red AI core
    c.rect(7, 9, 15, 16, CHROME)
    c.rect(7, 9, 15, 9, CHROME_LIGHT)
    c.rect(15, 10, 15, 16, CHROME_DARK)
    for y in (12, 14):
        c.rect(8, y, 10, y, CHROME_DARK)
    fill_ellipse(c, 12.5, 12.5, 1.8, 1.8, lambda x, y, r: CORE if r > 0.5 else RED_GLOW)
    c.rect(10, 8, 12, 8, JOINT)                                        # neck pistons
    # head: a narrow chrome skull with a red visor slit, facing left
    c.rect(7, 1, 13, 7, CHROME)
    c.rect(8, 0, 12, 0, CHROME_LIGHT)
    c.rect(13, 2, 13, 7, CHROME_DARK)
    c.rect(6, 3, 11, 4, (30, 10, 14))                                  # visor
    c.rect(6, 3, 9, 3, CORE)
    c.dot(6, 4, RED_GLOW)
    c.rect(7, 6, 10, 6, JOINT)                                          # jaw vents
    c.dot(8, 7, CHROME_DARK)
    # arms: the blaster arm points forward when firing, swings when walking
    if firing:
        c.rect(3, 10, 7, 11, CHROME_DARK)                               # upper arm, forearm
        c.rect(0, 10, 3, 12, JOINT)                                     # blaster
        c.dot(0, 11, RED_GLOW)
    else:
        swing = 1 if frame == 0 else -1
        c.rect(5, 10, 6, 14, CHROME_DARK)
        c.rect(5 - swing, 15, 6 - swing, 17, JOINT)                     # blaster hand
    c.rect(16, 10, 17, 15, CHROME_DARK)                                 # far arm
    c.rect(16 + (1 if frame else 0), 16, 17 + (1 if frame else 0), 17, JOINT)
    c.outline()
    if firing:                                                          # muzzle flash
        for x, y in ((0, 9), (0, 13), (1, 8), (1, 14)):
            c.dot(x, y, RED_GLOW)
    return c


def laser_bolt() -> Canvas:
    c = Canvas(14, 3)
    c.rect(0, 0, 13, 2, CORE)
    c.rect(1, 1, 12, 1, (255, 230, 220))
    c.clear(0, 0)
    c.clear(0, 2)
    c.clear(13, 0)
    c.clear(13, 2)
    return c


def station_tile(part: str) -> Canvas:
    c = make_tile("pstation", part)
    if part.startswith("block_top") or part.startswith("horizontal"):
        c.rect(0, 2, 15, 3, (236, 196, 40))                            # yellow safety line
        for x in range(1, 16, 3):
            c.dot(x, 2, (190, 150, 20))                                # tactile bumps
    if part.startswith("block"):
        for y in range(5, 16):                                          # wall-tile grout
            for x in range(16):
                if x % 8 == 0 or (y - 5) % 6 == 0:
                    c.dot(x, y, TILE_SETS["pstation"]["dark"])
    return c


def missing_texture() -> Canvas:
    c = Canvas(16, 16)
    for x in range(16):
        for y in range(16):
            c.dot(x, y, MISSING if (x // 8 + y // 8) % 2 == 0 else (12, 12, 12))
    return c


def payphone() -> Canvas:
    c = Canvas(14, 30)
    c.rect(6, 16, 7, 29, (70, 74, 84))                                  # post
    c.rect(2, 2, 11, 16, (150, 156, 168))                               # box
    c.rect(2, 2, 11, 3, (196, 200, 210))
    c.rect(4, 5, 9, 6, (40, 200, 90))                                   # little green screen
    for y in (8, 10, 12):
        for x in (5, 7, 9):
            c.dot(x, y, (50, 54, 62))                                   # keypad
    c.rect(0, 4, 1, 13, (30, 30, 36))                                   # handset
    c.rect(1, 7, 2, 10, (30, 30, 36))                                   # cord
    c.outline()
    return c


def station_strip() -> Canvas:
    """The platform's back wall, 256x105 (saved 1024x420): tiles, pillars, a blank name board,
    tube lights - and holes where the wall was never built (the code rain shows through)."""
    c = Canvas(256, 105)
    tile, grout = (176, 194, 168), (138, 158, 132)
    c.rect(0, 0, 255, 104, tile)
    for x in range(256):
        for y in range(10, 105):
            if x % 6 == 0 or y % 5 == 0:
                c.dot(x, y, grout)
            elif (x * 13 + y * 7) % 37 == 0:
                c.dot(x, y, (156, 172, 146))                            # grime
    c.rect(0, 0, 255, 9, (40, 46, 44))                                  # ceiling beam
    for x0 in range(10, 256, 64):
        c.rect(x0, 10, x0 + 30, 11, (230, 255, 230))                    # tube light
        c.rect(x0 + 2, 12, x0 + 28, 12, (190, 220, 190))
    for x0 in range(0, 256, 64):                                        # pillars
        c.rect(x0 + 52, 10, x0 + 61, 104, (78, 96, 86))
        c.rect(x0 + 52, 10, x0 + 52, 104, (104, 124, 112))
        c.rect(x0 + 61, 10, x0 + 61, 104, (56, 70, 62))
    c.rect(70, 34, 160, 46, (26, 34, 30))                               # name board (blank)
    c.rect(72, 36, 158, 44, (36, 46, 40))
    for x0, w in ((80, 22), (108, 30), (144, 8)):
        c.rect(x0, 39, x0 + w, 41, (220, 230, 220))
    for x0 in (20, 180):                                                # benches
        c.rect(x0, 92, x0 + 26, 93, (60, 64, 70))
        c.rect(x0 + 2, 94, x0 + 3, 99, (60, 64, 70))
        c.rect(x0 + 23, 94, x0 + 24, 99, (60, 64, 70))
    c.rect(0, 100, 255, 104, (54, 66, 60))
    for x in range(196, 236):                                           # unbuilt: a missing-texture patch
        for y in range(52, 80):
            c.dot(x, y, MISSING if ((x - 196) // 4 + (y - 52) // 4) % 2 == 0 else (12, 12, 12))
    for cx, cy, r in ((30, 40, 3.2), (122, 72, 3.6), (238, 26, 2.4)):  # holes: whole wall tiles missing
        for tx in range(0, 256, 6):
            for ty in range(10, 105, 5):
                d = math.hypot((tx + 3 - cx) / 6, (ty + 2.5 - cy) / 5)
                if d < r - ((tx * 7 + ty * 3) % 5) * 0.25:
                    c.rect(tx, ty, tx + 5, ty + 4, (0, 0, 0, 0))
    return c


TRAIN, TRAIN_DARK, TRAIN_LIGHT = (176, 184, 192), (120, 128, 138), (222, 228, 234)
TRAIN_STRIPE, GLASS = (52, 150, 92), (24, 34, 42)
TRAIN_DOORS = (34, 96, 158)  ## door left edges in each car (canvas px); the hero gets off at car 1's first


def metro_train() -> Canvas:
    """Two metro cars from the platform, 404x56 (saved 1616x224), facing RIGHT (it arrives from the
    left): silver body, green stripe, dark windows, sliding doors, bogies."""
    c = Canvas(404, 56)
    for car in range(2):
        x0 = car * 202
        c.rect(x0, 4, x0 + 197, 47, TRAIN)
        c.rect(x0 + 2, 1, x0 + 195, 3, TRAIN_DARK)                    # roof
        c.rect(x0, 4, x0 + 197, 5, TRAIN_LIGHT)
        c.rect(x0, 40, x0 + 197, 47, TRAIN_DARK)                      # skirt
        c.rect(x0, 30, x0 + 197, 32, TRAIN_STRIPE)
        for wx in range(x0 + 6, x0 + 192, 16):                        # windows (not behind the doors)
            if any(x0 + dx - 12 < wx < x0 + dx + 14 for dx in TRAIN_DOORS):
                continue
            c.rect(wx, 11, wx + 11, 25, GLASS)
            c.rect(wx + 1, 12, wx + 3, 13, (70, 90, 100))
        for dx in TRAIN_DOORS:                                         # doors over the windows
            c.rect(x0 + dx, 8, x0 + dx + 13, 45, TRAIN_DARK)
            c.rect(x0 + dx + 1, 9, x0 + dx + 12, 44, (160, 168, 178))
            c.rect(x0 + dx + 2, 12, x0 + dx + 5, 25, GLASS)
            c.rect(x0 + dx + 8, 12, x0 + dx + 11, 25, GLASS)
            c.rect(x0 + dx + 6, 9, x0 + dx + 7, 44, TRAIN_DARK)
        for bx in (x0 + 20, x0 + 160):                                # bogies
            c.rect(bx, 48, bx + 20, 51, (40, 42, 48))
            for wx in (bx + 4, bx + 16):
                fill_ellipse(c, wx, 52, 3.2, 3.2, lambda x, y, r: (30, 30, 34) if r > 0.4 else (130, 134, 144))
        if car == 0:
            c.dot(x0 + 1, 36, (255, 60, 60))                          # tail light
        else:
            c.rect(x0 + 196, 8, x0 + 197, 38, TRAIN_DARK)             # cab nose
            c.rect(x0 + 194, 34, x0 + 195, 35, (255, 250, 200))       # headlight
    c.rect(198, 30, 201, 40, (50, 52, 58))                              # coupling
    c.outline()
    return c


def make_station() -> None:
    out = ROOT / "assets/enemies"
    for frame, suffix in enumerate("ab"):
        draw_robot(frame).save(out / f"robot_walk_{suffix}_pixel.png")
    draw_robot(0, True).save(out / "robot_spit_pixel.png")
    laser_bolt().save(out / "laser_bolt.png")
    tiles = ROOT / "assets/tiles"
    for part in ["block_top_left", "block_top", "block_top_right", "block_left", "block_center", "block_right",
                 "horizontal_left", "horizontal_middle", "horizontal_right"]:
        station_tile(part).save(tiles / f"pstation_{part}.png")
    missing_texture().save(tiles / "missing_texture.png")
    level4 = ROOT / "assets/level4"
    payphone().save(level4 / "payphone.png")
    station_strip().save(level4 / "station_strip.png")
    metro_train().save(level4 / "train.png")


if __name__ == "__main__":
    import sys
    if sys.argv[1:] == ["street"]:
        make_street_extras()
        raise SystemExit(0)
    if sys.argv[1:] == ["matrix"]:
        make_station()
        raise SystemExit(0)
    make_heroes()
    make_tiles()
    make_pixelated()
    make_spaceship()
    make_heart()
    make_level_enemies()
    make_snowballs()
    make_street_extras()
    print("pixel art written under", ROOT / "assets")
