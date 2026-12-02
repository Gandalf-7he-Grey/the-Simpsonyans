"""Turn the exported game builds into release downloads.

Usage:  python -I tools/package_builds.py <build dir> [version]

<build dir> must hold windows/TheSimpsonyans.exe and linux/TheSimpsonyans.x86_64 (Godot exports of the
"Beginner Windows" and "Beginner Linux" presets). Writes into <build dir>/release/:

  TheSimpsonyans-<v>-Windows-10-11-x64.exe   the Windows build, renamed so the download says what it is
  the-simpsonyans_<v>_amd64.deb              Debian / Ubuntu package (sudo apt install ./that.deb)
  TheSimpsonyans-<v>-Linux-x86_64.tar.gz     any 64-bit Linux: unpack and run, executable bit already set

Standard library only, so it also works on Windows, where there is no dpkg-deb: a .deb is just an `ar`
archive holding debian-binary, control.tar.gz and data.tar.gz.
"""
import gzip
import hashlib
import io
import shutil
import sys
import tarfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACKAGE = "the-simpsonyans"
TITLE = "The Simpsonyans"
INSTALL_DIR = f"opt/{PACKAGE}"
BINARY = "TheSimpsonyans.x86_64"
ICON = ROOT / "assets" / "donut.svg"
NOW = int(time.time())

DESKTOP = f"""[Desktop Entry]
Type=Application
Name={TITLE}
Comment=Christmas Special - a 2D pixel-art platformer
Exec=/{INSTALL_DIR}/{BINARY}
Icon={PACKAGE}
Terminal=false
Categories=Game;ArcadeGame;
"""

README = f"""{TITLE} - Christmas Special

Run:      ./{BINARY}
          (if it does not start: chmod +x {BINARY})
Needs:    64-bit Linux with OpenGL 3.3 / OpenGL ES 3.0 graphics drivers.
Controls: arrows / WASD move, Space jump, X throw a snowball (hold 3 s for a big one), P pause.
"""


def tar_info(name: str, size: int = 0, mode: int = 0o644, kind: bytes = tarfile.REGTYPE, link: str = "") -> tarfile.TarInfo:
    info = tarfile.TarInfo(name)
    info.size, info.mode, info.type, info.linkname, info.mtime = size, mode, kind, link, NOW
    info.uid = info.gid = 0
    info.uname = info.gname = "root"
    return info


def make_tar_gz(entries: list) -> bytes:
    """entries: (path, bytes | None for a directory | ("link", target), mode)"""
    raw = io.BytesIO()
    with tarfile.open(fileobj=raw, mode="w", format=tarfile.GNU_FORMAT) as tar:
        for path, data, mode in entries:
            if data is None:
                tar.addfile(tar_info(path, mode=mode, kind=tarfile.DIRTYPE))
            elif isinstance(data, tuple):
                tar.addfile(tar_info(path, mode=0o777, kind=tarfile.SYMTYPE, link=data[1]))
            else:
                tar.addfile(tar_info(path, len(data), mode), io.BytesIO(data))
    return gzip.compress(raw.getvalue(), compresslevel=9, mtime=NOW)


def ar_member(name: str, data: bytes) -> bytes:
    header = f"{name:<16}{NOW:<12}{0:<6}{0:<6}{'100644':<8}{len(data):<10}`\n".encode("ascii")
    assert len(header) == 60
    return header + data + (b"\n" if len(data) % 2 else b"")


def build_deb(binary: bytes, version: str) -> bytes:
    files = {  # path inside the package -> (data, mode)
        f"{INSTALL_DIR}/{BINARY}": (binary, 0o755),
        f"usr/share/applications/{PACKAGE}.desktop": (DESKTOP.encode(), 0o644),
        f"usr/share/icons/hicolor/scalable/apps/{PACKAGE}.svg": (ICON.read_bytes(), 0o644),
        f"usr/share/doc/{PACKAGE}/README": (README.encode(), 0o644),
    }
    dirs = sorted({"/".join(p.split("/")[:i]) for p in files for i in range(1, p.count("/") + 1)} | {"usr/games"})
    entries = [("./", None, 0o755)] + [(f"./{d}/", None, 0o755) for d in dirs]
    entries += [(f"./{p}", data, mode) for p, (data, mode) in files.items()]
    entries.append((f"./usr/games/{PACKAGE}", ("link", f"/{INSTALL_DIR}/{BINARY}"), 0o777))
    installed_kb = sum(len(d) for d, _ in files.values()) // 1024 + 1
    control = (
        f"Package: {PACKAGE}\nVersion: {version}\nArchitecture: amd64\n"
        f"Maintainer: The Simpsonyans Team <noreply@localhost>\nInstalled-Size: {installed_kb}\n"
        "Depends: libc6 (>= 2.28), libgl1\nSection: games\nPriority: optional\n"
        f"Description: {TITLE} - Christmas Special\n"
        " A 2D pixel-art Christmas platformer: four heroes, a snowy city, a mall\n"
        " and a boss battle on top of a moving metro train.\n"
        f" Start it from the applications menu or with: {PACKAGE}\n"
    )
    md5sums = "".join(f"{hashlib.md5(d).hexdigest()}  {p}\n" for p, (d, _) in files.items())
    control_tar = make_tar_gz([("./", None, 0o755), ("./control", control.encode(), 0o644),
                               ("./md5sums", md5sums.encode(), 0o644)])
    data_tar = make_tar_gz(entries)
    return (b"!<arch>\n" + ar_member("debian-binary", b"2.0\n")
            + ar_member("control.tar.gz", control_tar) + ar_member("data.tar.gz", data_tar))


def main() -> None:
    build = Path(sys.argv[1])
    version = sys.argv[2] if len(sys.argv) > 2 else "1.0"
    out = build / "release"
    out.mkdir(exist_ok=True)
    binary = (build / "linux" / BINARY).read_bytes()

    win = out / f"TheSimpsonyans-{version}-Windows-10-11-x64.exe"
    shutil.copyfile(build / "windows" / "TheSimpsonyans.exe", win)

    deb = out / f"{PACKAGE}_{version}_amd64.deb"
    deb.write_bytes(build_deb(binary, version))

    folder = f"TheSimpsonyans-{version}-Linux-x86_64"
    tgz = out / f"{folder}.tar.gz"
    tgz.write_bytes(make_tar_gz([(f"{folder}/", None, 0o755), (f"{folder}/{BINARY}", binary, 0o755),
                                 (f"{folder}/README.txt", README.encode(), 0o644)]))

    sums = "".join(f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.name}\n" for p in (win, deb, tgz))
    (out / "SHA256SUMS.txt").write_text(sums, newline="\n")
    for p in (win, deb, tgz, out / "SHA256SUMS.txt"):
        print(f"{p.stat().st_size / 1e6:8.1f} MB  {p.name}")


if __name__ == "__main__":
    main()
