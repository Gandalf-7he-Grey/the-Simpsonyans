# The Simpsonyans – Christmas Special

A 2D pixel-art Christmas platformer made with Godot 4. Pick one of four heroes, fight your way
through a snowed-in city and a crowded shopping mall, then take on the boss on the roof of a
moving metro train.

> *Our pink friend (you know who)... a few weeks from now...*

## The story so far

It's Christmas in a snowy Yerevan. The streets are jammed with angry drivers, the mall is full of
cleaners, wet floors and a guy in sunglasses who spits water, and somewhere under the city
**Mr. Antranig Vartanian** waits in his battle cruiser with his sidekick **Mr. Xorowats**, who
grills khorovats to heal him whenever he's in trouble. Rumour says no one has ever beaten him the
honest way.

## Heroes

| Hero | Style |
|---|---|
| **Lomer** | The dad. Slow, but the strongest. |
| **Margo** | The mom. Calm and steady. |
| **Brat** | The son. The fastest of all. |
| **Silvik** | The daughter. Agile and clever. |

You pick your hero again before every level.

## Levels

1. **Snowy Street** – a traffic jam full of people shouting at each other, Lada Nivas, homeless
   guys with shopping carts and angry recycling bins.
2. **Christmas Mall** – icy floors you can't stop sliding on, cleaners leaving slippery puddles and
   a water-spitting guy in sunglasses.
3. **Yerevan Metro** – walk through the crowded carriages until the boss blasts a hole in the roof,
   then fight him on top of the moving train while girders and tunnel lamps fly by.

You have **3 lives**: losing one sends you back to the start of the level, and your score is kept.
At the end, your score goes up on the online scoreboard.

## Controls

| Key | Action |
|---|---|
| Arrows / A D | move |
| Space / Up / W | jump (hold for higher) |
| Down / S | drop through a platform; in the air, fall fast |
| X / J / Z / Ctrl | throw a snowball – hold for 3 s for a big one that rolls along the ground |
| P / Esc | pause |
| Enter | confirm |

## Download

Ready-to-play builds (Windows 10/11, Debian/Ubuntu, any 64-bit Linux) are on the
**Releases** page of the downloads repository. No install needed on Windows: download the `.exe`
and double-click it.

## Build it yourself

You need [Godot 4.7.2](https://godotengine.org) with its export templates.

```powershell
godot --headless --path . --import                                  # once, after cloning
godot --path .                                                       # play from source
godot --headless --path . -s res://tests/run_tests.gd               # run the tests
godot --headless --path . --export-release "Beginner Windows" build/TheSimpsonyans.exe
godot --headless --path . --export-release "Beginner Linux" build/TheSimpsonyans.x86_64
python tools/package_builds.py <build folder>                        # .deb / .tar.gz / renamed .exe
```

Developer notes (code map, tools, gotchas) are in [DEVELOPER_GUIDE.md](DEVELOPER_GUIDE.md).

## Credits

* Engine: [Godot](https://godotengine.org) (MIT).
* Hills, particles and the Kenney Pixel / Kenney Future fonts: **Kenney** (www.kenney.nl), CC0 –
  see `assets/KENNEY_LICENSE.txt`.
* Fonts: DejaVu Sans Mono Bold (`assets/fonts/DejaVu-LICENSE.txt`), Noto Serif Black and Comic Neue
  Bold (SIL OFL, licence files next to the fonts).
* Title lettering, tiles, enemies, backdrops, Christmas props and the boss ship are original art,
  drawn in code or by the scripts in `tools/`.
* All music and sound effects are original, synthesized by `tools/make_music.py` and
  `tools/make_sfx.py`. The title theme is an original arrangement of *Jingle Bells*
  (J. L. Pierpont, 1857 – public domain).
* The boss and Mr. Xorowats faces come from the authors' own photos.
