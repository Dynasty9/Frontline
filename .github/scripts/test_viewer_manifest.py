"""viewer_manifest.py: what it writes beside an exported browser build."""
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).with_name("viewer_manifest.py")
PAGE = "<script>\nconst engine = new Engine(GODOT_CONFIG);\nengine.startGame({});\n</script>\n"


def build(files):
    out = pathlib.Path(tempfile.mkdtemp())
    for name, data in {"index.wasm": b"\0asm" * 64, "index.side.wasm": b"\0asm" * 64, "frontline_sim.wasm": b"\0asm" * 64, "index.pck": b"GDPC" * 64, "index.js": b"//" * 64, **files}.items():
        (out / name).write_bytes(data)
    (out / "index.html").write_text(PAGE)
    subprocess.run([sys.executable, str(SCRIPT), str(out)], check=True)
    return out, json.loads((out / "viewer.json").read_text())


class ViewerManifest(unittest.TestCase):
    def test_a_whole_export_has_no_packs_and_its_page_is_left_alone(self):
        out, manifest = build({})
        self.assertEqual(manifest["packs"], {})
        self.assertEqual((out / "index.html").read_text(), PAGE)
        self.assertEqual(manifest["bytes"], sum((out / f"{name}.gz").stat().st_size for name in ("index.wasm", "index.side.wasm", "frontline_sim.wasm", "index.pck", "index.js")))

    def test_packs_are_listed_with_what_each_downloads_and_the_page_fetches_them(self):
        noise = os.urandom(4096)
        out, manifest = build({"vfx.pck": b"GDPC" * 1024, "infantry.zip": noise})
        # one that shrinks is served compressed; one that doesn't, as it is
        self.assertEqual(manifest["packs"]["vfx"], (out / "vfx.pck.gz").stat().st_size)
        self.assertEqual(manifest["packs"]["infantry"], len(noise))
        self.assertFalse((out / "infantry.zip.gz").exists())
        # the game's own files aren't a pack, and its size doesn't count them
        self.assertNotIn("index", manifest["packs"])
        page = (out / "index.html").read_text()
        self.assertIn('{"infantry.zip": 4096, "vfx.pck": 4096}', page)
        self.assertIn("engine.preloadFile(file, file)", page)
        self.assertLess(page.index("engine.init = "), page.index("engine.startGame"))

    def test_the_ships_wait_until_the_game_asks_for_them(self):
        out, manifest = build({"vfx.pck": b"GDPC" * 1024, "sea.pck": b"GDPC" * 512})
        page = (out / "index.html").read_text()
        self.assertIn('const sizes = {"vfx.pck": 4096};', page)
        self.assertIn('window.frontlineLaterPacks = {"sea.pck": 2048};', page)
        self.assertEqual(manifest["packs"]["sea"], (out / "sea.pck.gz").stat().st_size)


if __name__ == "__main__":
    unittest.main()
