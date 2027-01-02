"""Identify and compress the browser runtime shipped beside the website."""
import gzip
import json
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parents[2]
protocol = re.search(r"const NET_VERSION := (\d+)", (root / "scripts/autoload/net.gd").read_text())
assert protocol, "NET_VERSION missing"
destination = pathlib.Path(sys.argv[1])
assert (destination / "index.wasm").is_file() and (destination / "index.pck").is_file(), "Export the game first"
# (the engine's code is in index.side.wasm: index.wasm only loads it and the battle's sums)
assert (destination / "index.side.wasm").is_file() and (destination / "frontline_sim.wasm").is_file(), "The export has no native extension (tools/build_native.py --web)"


# Compress once during the build, rather than on every first visit to a model
# or battle. A file that hardly shrinks (most textures are compressed already)
# is served as it is: returns what a visit downloads.
def compress(source):
    raw = source.read_bytes()
    packed = gzip.compress(raw, mtime=0)
    if len(packed) > 0.9 * len(raw) and source.name != "index.pck" and source.suffix not in (".wasm", ".js"):
        return len(raw)
    source.with_suffix(source.suffix + ".gz").write_bytes(packed)
    return len(packed)


download = sum(compress(destination / filename) for filename in ("index.wasm", "index.side.wasm", "frontline_sim.wasm", "index.pck", "index.js"))
# The packs viewer_build.py put beside the game (the real textures, the
# characters): the page fetches the ones its address asks for (?packs=town,sky;
# all of them when it doesn't say, as a battle needs) and hands them to the
# game with its own pack, so they count in its loading bar and are there before
# its first script runs.
# A pack in LATER waits until the game asks for it itself (SeaDownload); the page
# only tells it the size to expect.
LATER = ("sea.pck",)
files = sorted(p for p in destination.iterdir() if p.suffix in (".pck", ".zip") and p.name != "index.pck")
packs = {p.stem: compress(p) for p in files}
if packs:
    page = destination / "index.html"
    html = page.read_text()
    anchor = "const engine = new Engine(GODOT_CONFIG);"
    assert html.count(anchor) == 1, "The export's page no longer starts the game the way the pack loader expects"
    loader = """
(function () {
	const sizes = %s;
	const asked = new URLSearchParams(location.search).get('packs');
	const wanted = Object.keys(sizes).filter((file) => asked === null || asked.split(',').includes(file.split('.')[0]));
	const init = engine.init.bind(engine);
	let fetched = null;
	engine.init = function (base) {
		const ready = init(base);
		fetched = fetched || Promise.all(wanted.map(function (file) {
			engine.config.fileSizes[file] = sizes[file];
			return engine.preloadFile(file, file);
		}));
		return Promise.all([ready, fetched]);
	};
}());
window.frontlineLaterPacks = %s;""" % tuple(
        json.dumps({p.name: p.stat().st_size for p in files if (p.name in LATER) == later}) for later in (False, True)
    )
    page.write_text(html.replace(anchor, anchor + loader))
# bytes: what a first visit downloads (compressed) before any pack, which the
# site says before it starts one; packs: what each of those adds
manifest = {"format": 1, "protocol": int(protocol[1]), "manual": 4, "bytes": download, "packs": packs}
(destination / "viewer.json").write_text(json.dumps(manifest) + "\n")
