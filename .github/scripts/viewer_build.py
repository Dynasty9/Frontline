"""Export the website's browser build as a small game and the packs it fetches when asked.

A browser downloads a whole pack before the game starts, and nearly all of the
game's is photographs: ground, town walls, foliage, explosion clouds, sky, waves,
the soldiers. One vehicle on the Field Manual's stage shows none of them but
its own body's, for which half the detail or less does. So
the website's build carries those folders' textures as thumbnails, which keeps
every script loading as it does, and the real ones go beside it as packs of
their own (tools/web_packs.gd) with the characters (infantry.zip). The page
fetches the ones its address asks for before the game starts
(viewer_manifest.py), and the game mounts them over the thumbnails
(InfantryAssets). The soundtrack is left out too, and served beside the game
as it is: the game fetches a piece when it first wants to play it (music.gd).
Sea Battles' ships are tables, not pictures: they're left out as well, and the
game fetches their pack when the player first opens it (SeaDownload).

    python3 .github/scripts/viewer_build.py OUT [--godot PATH] [--keep]

The project must be imported already. The thumbnails come from changing the
textures' import settings for the length of the export; they're put back
afterwards, and the project imported again unless --keep says not to bother
(a build that throws the checkout away).
"""
import argparse
import os
import pathlib
import re
import shutil
import subprocess
import sys

root = pathlib.Path(__file__).resolve().parents[2]
# the packs, and the folder each one's textures come from (InfantryAssets.WEB_PACKS)
PACKS = {"terrain": "assets/terrain", "town": "assets/town", "foliage": "assets/foliage", "vfx": "assets/vfx", "sky": "assets/sky", "vehicles": "assets/vehicles", "rooms": "assets/rooms", "water": "assets/water", "scans": "assets/scans", "gear": "assets/gear", "animals": "assets/animals"}
# the recordings the game fetches one at a time from music/ (music.gd)
MUSIC = "assets/audio/music"
# how wide a thumbnail is: enough to give a surface its colour
THUMBNAIL = 64
# Each blast atlas contains 16 columns of frames. Four pixels per frame leave
# rectangular smoke behind a ship's guns.
THUMBNAILS = {"vfx": 512}
# the vehicles' paint, metal, rubber and canvas, which repeat every metre or so
SURFACES = [picture.name for picture in (root / "assets/vehicles/surfaces").glob("*.png")]
# What the stage does show stays legible: the vehicles' own pictures and the
# ones they share (at half their width), the rooms behind windows
WIDTHS = {
    "vehicles": {"body_color.jpg": 512, "body_normal.png": 256, "body_surface.jpg": 256, "abrams-weathering.png": 1024, **dict.fromkeys(SURFACES, 256)},
    "rooms": {"rooms.jpg": 1024},
    # (each picture holds many things side by side, and smaller they'd run together)
    "scans": {"field_color.jpg": 512, "field_surface.png": 256, "stones_color.jpg": 256, "stones_surface.png": 128},
    "gear": {"gear_color.jpg": 512, "gear_surface.png": 256},
}
# what the site has no use for: nobody sits in a vehicle on the stage or fights
# from his own eyes, and VehicleInterior does without a cab it can't find (tools/web_packs.gd leaves
# the same folder out of the vehicles' pack)
# and what only the character it fetches later wears goes in that pack instead
LEFT_OUT = "assets/vehicles/cockpits/*, assets/arms/first_person/*, assets/gear/gear.res"
# a texture file this small (bytes) stays as it is
SMALL = 65536
# the tables the game fetches itself, once it needs them (SeaDownload), and leaves out
LATER = {"sea": ("assets/sea/sections", "assets/sea/plans")}
LEFT_OUT = ", ".join([LEFT_OUT, *(f"{folder}/*" for folders in LATER.values() for folder in folders)])

parser = argparse.ArgumentParser()
parser.add_argument("out", type=pathlib.Path)
parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
parser.add_argument("--keep", action="store_true", help="leave the project with the thumbnails imported")
options = parser.parse_args()
out = options.out.resolve()
out.mkdir(parents=True, exist_ok=True)


def godot(*arguments):
    subprocess.run([options.godot, "--headless", "--path", str(root), *arguments], check=True, stdout=subprocess.DEVNULL)


godot("-s", "tools/web_packs.gd", "--", str(out), *(f"{name}={folder}" for name, folder in PACKS.items()))
shutil.copyfile(root / "assets/infantry/infantry.zip", out / "infantry.zip")

(out / "music").mkdir(exist_ok=True)
for recording in (root / MUSIC).glob("*.mp3"):
    shutil.copyfile(recording, out / "music" / recording.name)

godot("-s", "tools/data_packs.gd", "--", str(out), *(f"{name}={'+'.join(folders)}" for name, folders in LATER.items()))

changed = {}
try:
    for name, folder in PACKS.items():
        for settings in (root / folder).rglob("*.import"):
            text = settings.read_text()
            width = WIDTHS[name].get(settings.stem) if name in WIDTHS else THUMBNAILS.get(name, THUMBNAIL)
            # (a small one is left alone: some are tables a shader reads, not pictures)
            if width and 'importer="texture"' in text and settings.with_suffix("").stat().st_size > SMALL:
                assert "process/size_limit=0" in text, f"{settings} already limits its size"
                changed[settings] = text
                settings.write_text(text.replace("process/size_limit=0", f"process/size_limit={width}"))
    # the characters and the soundtrack go beside the game, not in it
    presets = root / "export_presets.cfg"
    text = presets.read_text()
    web = re.search(r'name="Web".*?include_filter="assets/infantry/\*\.zip"', text, re.S)
    assert web and "[preset." not in web[0], "The Web preset no longer includes the characters by name"
    changed[presets] = text
    after = text[web.end() :]
    assert re.match(r'\s*exclude_filter="', after), "The Web preset no longer lists what it leaves out after what it adds"
    after = after.replace('exclude_filter="', f'exclude_filter="{LEFT_OUT}, {MUSIC}/*, ', 1)
    presets.write_text(text[: web.end() - len('assets/infantry/*.zip"')] + '"' + after)
    godot("--import")
    godot("--export-release", "Web", str(out / "index.html"))
finally:
    for path, text in changed.items():
        path.write_text(text)
    if not options.keep:
        godot("--import")
subprocess.run([sys.executable, str(root / ".github/scripts/viewer_manifest.py"), str(out)], check=True)
