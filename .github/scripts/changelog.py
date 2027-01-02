"""Frontline's changelog: one entry per change, gathered into releases.

Every pull request that changes the game adds an entry for players to
changelog/unreleased/ (changelog/README.md says how). Merging it releases
nothing: entries wait there until someone runs the release workflow (Actions >
Release > Run workflow). That files every waiting entry under changelog/vX.Y.Z/,
names the release after its headline change, and this script writes everything
that shows the changelog:

    web/src/changelog.json    the website's Changelog page and What's new
    CHANGELOG.md              the whole history, readable on GitHub
    (stdout of `notes`)       the GitHub release's notes

    changelog.py check [--base REF] [--require]   validate entries; with --require,
                                                  fail if the game changed but no entry was added
    changelog.py pending                          the entries waiting for the next release
    changelog.py release VERSION                  file every waiting entry under VERSION, then build
    changelog.py build                            regenerate the outputs from changelog/v*/
    changelog.py name VERSION                     the release's name
    changelog.py notes VERSION                    the release's notes (markdown)

Python 3.11+ (tomllib), standard library only.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tomllib
from datetime import date, datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LOG = ROOT / "changelog"
UNRELEASED = LOG / "unreleased"
WEB_JSON = ROOT / "web" / "src" / "changelog.json"
CHANGELOG_MD = ROOT / "CHANGELOG.md"
REPO = os.environ.get("GITHUB_REPOSITORY", "Dynasty9/Frontline")
WEBSITE = "https://web-production-5a4c1.up.railway.app"

KINDS = {"new": "New", "improved": "Improved", "fixed": "Fixed"}
KIND_ORDER = list(KINDS)
IMAGE_EXT = {".jpg", ".jpeg", ".png", ".webp"}
MAX_IMAGE = 1_500_000
MAX_VIDEO = 15_000_000
# what one change may lead with (changelog/README.md, "Pictures and clips")
MAX_VIDEOS = 1
MAX_COMPARISONS = 2
MAX_SCREENSHOTS = 1
# what the game is made of: the same list as the release workflow's
GAME = re.compile(r"^(scripts/|assets/|project\.godot$|main\.tscn$|export_presets\.cfg$|icon\.svg$)")
SLUG = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
VERSION_DIR = re.compile(r"^v(\d+)\.(\d+)\.(\d+)$")


class EntryError(Exception):
    pass


# --- reading -----------------------------------------------------------------------------

def read_entry(path: Path) -> dict:
    """An entry: TOML between +++ lines, then markdown details."""
    text = path.read_text(encoding="utf-8").replace("\r\n", "\n")
    m = re.match(r"\+\+\+\n(.*?)\n\+\+\+\n?(.*)", text, re.S)
    if not m:
        raise EntryError(f"{rel(path)}: must start with a +++ block (see changelog/README.md)")
    try:
        meta = tomllib.loads(m.group(1))
    except tomllib.TOMLDecodeError as e:
        raise EntryError(f"{rel(path)}: the +++ block isn't valid TOML: {e}") from e
    slug = path.stem
    entry = {
        "slug": slug,
        "title": str(meta.get("title", "")).strip(),
        "summary": " ".join(str(meta.get("summary", "")).split()),
        "kind": str(meta.get("kind", "")).strip(),
        "headline": bool(meta.get("headline", False)),
        "release_name": str(meta.get("release_name", "")).strip(),
        "screenshots": [],
        "videos": [],
        "comparisons": [],
        "body": m.group(2).strip(),
        "layout_comparison": None,
        "path": path,
    }
    problems = _field_problems(entry, slug)
    entry["screenshots"] = _screenshots(meta, path, slug, problems)
    entry["videos"] = _videos(meta, path, slug, problems)
    entry["comparisons"] = _comparisons(meta, path, slug, problems)
    unreleased = path.parent.resolve() == UNRELEASED.resolve()
    if unreleased and "layout_comparison" in meta:
        problems.append("layout_comparison is no longer shown to players: put changelog layout reviews in the pull request")
    entry["layout_comparison"] = _layout_comparison(meta, path, slug, problems)
    if unreleased:
        problems += lead_problems(entry, unreleased)
    if problems:
        raise EntryError(f"{rel(path)}:\n  - " + "\n  - ".join(problems))
    return entry


def _field_problems(entry: dict, slug: str) -> list[str]:
    """What is wrong with an entry's file name, title, summary and kind."""
    problems = []
    if not SLUG.match(slug):
        problems.append("the file name must be lower-case words joined by hyphens, like fire-and-smoke.md")
    if not entry["title"] or len(entry["title"]) > 80:
        problems.append("title is required, at most 80 characters")
    if not entry["summary"] or len(entry["summary"]) > 320:
        problems.append("summary is required, at most 320 characters")
    if entry["kind"] not in KINDS:
        problems.append(f"kind must be one of {', '.join(KINDS)}")
    return problems


def _screenshots(meta: dict, path: Path, slug: str, problems: list[str]) -> list[dict]:
    """The entry's screenshots; what is wrong with them goes in problems."""
    screenshots = []
    for s in meta.get("screenshots", []):
        f = path.parent / slug / str(s.get("file", ""))
        if not s.get("file") or not f.is_file():
            problems.append(f"screenshot {s.get('file')!r} isn't in {rel(path.parent / slug)}/")
            continue
        if f.suffix.lower() not in IMAGE_EXT:
            problems.append(f"{f.name}: screenshots are .jpg, .png or .webp")
        if f.stat().st_size > MAX_IMAGE:
            problems.append(f"{f.name} is {f.stat().st_size // 1000} KB: keep screenshots under {MAX_IMAGE // 1000} KB (a JPEG at quality 80)")
        screenshots.append({"file": f.name, "caption": str(s.get("caption", "")).strip()})
    return screenshots


def _videos(meta: dict, path: Path, slug: str, problems: list[str]) -> list[dict]:
    """The entry's clips, each with its poster and caption."""
    out = []
    videos = meta.get("videos", [])
    if not isinstance(videos, list) or any(not isinstance(v, dict) for v in videos):
        problems.append("videos must use [[videos]] tables")
        videos = []
    for v in videos:
        media = {}
        for key, extensions, limit in [("file", {".mp4", ".webm", ".gif"}, MAX_VIDEO), ("poster", IMAGE_EXT, MAX_IMAGE)]:
            name = str(v.get(key, ""))
            f = path.parent / slug / name
            if not name or any(c in name for c in "/\\:") or not f.is_file():
                problems.append(f"video {key} {name!r} must be a file in {rel(path.parent / slug)}/")
            elif f.suffix.lower() not in extensions:
                problems.append(f"{name}: video {key} must be one of {', '.join(sorted(extensions))}")
            elif f.stat().st_size > limit:
                problems.append(f"{name}: keep video {key} under {limit // 1000} KB")
            media[key] = name
        media["caption"] = str(v.get("caption", "")).strip()
        if not media["caption"]:
            problems.append("videos need a caption describing what the clip shows")
        out.append(media)
    return out


def _comparisons(meta: dict, path: Path, slug: str, problems: list[str]) -> list[dict]:
    """The entry's before and after picture pairs."""
    out = []
    comparisons = meta.get("comparisons", [])
    if not isinstance(comparisons, list) or any(not isinstance(c, dict) for c in comparisons):
        problems.append("comparisons must use [[comparisons]] tables")
        comparisons = []
    for c in comparisons:
        pair = {}
        for key in ["before", "after"]:
            name = c.get(key, "")
            if not isinstance(name, str) or not name or any(ch in name for ch in "/\\:"):
                problems.append(f"comparison {key} must be a file in {rel(path.parent / slug)}/")
                name = ""
            else:
                image = path.parent / slug / name
                if not image.is_file():
                    problems.append(f"comparison {key} {name!r} isn't in {rel(path.parent / slug)}/")
                elif image.suffix.lower() not in IMAGE_EXT:
                    problems.append(f"{name}: comparison pictures are .jpg, .png or .webp")
                elif image.stat().st_size > MAX_IMAGE:
                    problems.append(f"{name}: keep comparison pictures under {MAX_IMAGE // 1000} KB")
            pair[key] = name
        if pair["before"] and pair["before"] == pair["after"]:
            problems.append("a comparison needs two different pictures")
        pair["caption"] = str(c.get("caption", "")).strip()
        if not pair["caption"]:
            problems.append("comparisons need a caption saying what changed between the two pictures")
        out.append(pair)
    return out


def _layout_comparison(meta: dict, path: Path, slug: str, problems: list[str]) -> dict | None:
    """An older entry's layout review pictures (new entries may not have them)."""
    layout = meta.get("layout_comparison")
    if layout is None:
        return None
    if not isinstance(layout, dict):
        problems.append("layout_comparison must be a table")
        return None
    for key in ["before", "after"]:
        name = layout.get(key, "")
        if not isinstance(name, str) or not name or any(c in name for c in "/\\:"):
            problems.append(f"layout_comparison {key} must be a local image filename")
            continue
        image = path.parent / slug / name
        if not image.is_file() or image.suffix.lower() not in IMAGE_EXT or image.stat().st_size > MAX_IMAGE:
            problems.append(f"layout_comparison {key} is missing, unsupported or oversized")
    if layout.get("before") == layout.get("after"):
        problems.append("layout_comparison needs two distinct images")
    if not str(layout.get("caption", "")).strip():
        problems.append("layout_comparison needs an explanatory caption")
    return {key: str(layout.get(key, "")) for key in ["before", "after", "caption"]}


def lead_problems(entry: dict, unreleased: bool) -> list[str]:
    """A change leads with one piece of evidence a player can follow (changelog/README.md, "Pictures and clips"):
    one clip, or a before and after (two at most), or, for a still change with nothing to compare, one picture."""
    problems = []
    videos, comparisons, shots = entry["videos"], entry["comparisons"], entry["screenshots"]
    if len(videos) > MAX_VIDEOS:
        problems.append("one clip per change: keep the [[videos]] block that shows the change best and cut the rest")
    if len(comparisons) > MAX_COMPARISONS:
        problems.append(f"at most {MAX_COMPARISONS} [[comparisons]]: keep the before and after that teaches the change best")
    if len(shots) > MAX_SCREENSHOTS:
        problems.append("one picture per change: a gallery of screenshots doesn't show a player what changed; "
                        "use a clip or a before and after instead")
    if shots and (videos or comparisons):
        problems.append("a [[screenshots]] picture is only for a change with no clip and no before and after: cut it")
    if unreleased:
        for v in videos:
            if Path(v.get("file", "")).suffix.lower() != ".webm":
                problems.append(f"{v.get('file')}: new clips are WebM (VP9), recorded on a real graphics card")
    return problems


def read_dir(d: Path) -> list[dict]:
    return sort_entries([read_entry(p) for p in sorted(d.glob("*.md")) if p.name.lower() != "readme.md"])


def sort_entries(entries: list[dict]) -> list[dict]:
    return sorted(entries, key=lambda e: (not e["headline"], KIND_ORDER.index(e["kind"]) if e["kind"] in KINDS else 9, e["slug"]))


def release_name(entries: list[dict]) -> str:
    for e in entries:
        if e["release_name"]:
            return e["release_name"]
    return entries[0]["title"] if entries else "Maintenance"


def releases() -> list[dict]:
    """Every published release, newest first."""
    out = []
    for d in LOG.iterdir() if LOG.is_dir() else []:
        m = VERSION_DIR.match(d.name)
        if not (m and d.is_dir()):
            continue
        meta = tomllib.loads((d / "release.toml").read_text(encoding="utf-8")) if (d / "release.toml").is_file() else {}
        entries = read_dir(d)
        version = d.name[1:]
        out.append({
            "key": tuple(int(x) for x in m.groups()),
            "version": version,
            "tag": d.name,
            "name": str(meta.get("name") or release_name(entries)),
            "date": str(meta.get("date", "")),
            "summary": str(meta.get("summary") or (entries[0]["summary"] if entries else "")),
            "pull_requests": list(meta.get("pull_requests", [])),
            "entries": entries,
            "dir": d,
        })
    return sorted(out, key=lambda r: r["key"], reverse=True)


def rel(p: Path) -> str:
    try:
        return p.resolve().relative_to(ROOT).as_posix()
    except ValueError:
        return str(p)


def own_summary(r: dict) -> str:
    """The release's summary, unless it only repeats one of its entries'."""
    return "" if r["summary"] in {e["summary"] for e in r["entries"]} else r["summary"]


def image_url(r: dict, e: dict, s: dict) -> str:
    # served by GitHub from main, where release filed it: no copies of the
    # screenshots in the website's own files
    ref = os.environ.get("CHANGELOG_IMAGE_REF", "main")  # another branch, to preview the site before merging
    return f"https://raw.githubusercontent.com/{REPO}/{ref}/changelog/{r['tag']}/{e['slug']}/{s['file']}"


def video_links(r: dict, e: dict, video: dict) -> str:
    format_name = Path(video["file"]).suffix[1:].upper()
    return (f"[Watch: {video['caption']}]({WEBSITE}/changelog/#{r['tag']}) "
            f"([Direct {format_name}]({image_url(r, e, video)}))")


def comparison_table(c: dict, url) -> list[str]:
    """A before and after pair where there's no slider to drag: side by side under the same two headings."""
    return ["| Before | After |", "| --- | --- |",
            f"| ![Before: {c['caption']}]({url(c['before'])}) | ![After: {c['caption']}]({url(c['after'])}) |", "",
            f"*{c['caption']}*", ""]


def release_url(r: dict) -> str:
    return f"https://github.com/{REPO}/releases/tag/{r['tag']}"


def nice_date(iso: str) -> str:
    try:
        d = date.fromisoformat(iso)
    except ValueError:
        return iso
    return f"{d.day} {d.strftime('%B %Y')}"


# --- writing ------------------------------------------------------------------------------

def build() -> None:
    rs = releases()
    data = {
        "releases": [
            {
                "version": r["version"],
                "tag": r["tag"],
                "name": r["name"],
                "date": r["date"],
                "summary": r["summary"],
                "url": release_url(r),
                "pull_requests": r["pull_requests"],
                "entries": [
                    {
                        "slug": e["slug"],
                        "title": e["title"],
                        "kind": e["kind"],
                        "summary": e["summary"],
                        "body": e["body"],
                        "layoutComparison": ({key: value if key == "caption" else image_url(r, e, {"file": value}) for key, value in e["layout_comparison"].items()} if e["layout_comparison"] else None),
                        "screenshots": [{"url": image_url(r, e, s), "caption": s["caption"]} for s in e["screenshots"]],
                        "videos": [{"url": image_url(r, e, v), "poster": image_url(r, e, {"file": v["poster"]}),
                                    "caption": v["caption"]} for v in e["videos"]],
                        # only where an entry has them, so the releases before them read as they always did
                        **({"comparisons": [{"before": image_url(r, e, {"file": c["before"]}),
                                             "after": image_url(r, e, {"file": c["after"]}),
                                             "caption": c["caption"]} for c in e["comparisons"]]}
                           if e["comparisons"] else {}),
                    }
                    for e in r["entries"]
                ],
            }
            for r in rs
        ]
    }
    WEB_JSON.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")

    md = [
        "# Changelog",
        "",
        "Every release of Frontline, newest first. The game updates itself; downloads, and this changelog with pictures,",
        f"are on [the website]({WEBSITE}/changelog/). Each change is written up in [`changelog/`](changelog/) as part of",
        "the pull request that makes it.",
        "",
    ]
    for r in rs:
        md += [f"## {r['tag']}: {r['name']}", "", f"*{nice_date(r['date'])}* · [Release on GitHub]({release_url(r)})", ""]
        if own_summary(r):
            md += [own_summary(r), ""]
        for kind, label in KINDS.items():
            group = [e for e in r["entries"] if e["kind"] == kind]
            if not group:
                continue
            md += [f"### {label}", ""]
            for e in group:
                md += [f"#### {e['title']}", "", e["summary"], ""]
                lead_shots = [] if e["videos"] else e["screenshots"][:1]
                for shot in lead_shots:
                    md += [f"![{shot['caption']}](changelog/{r['tag']}/{e['slug']}/{shot['file']})", ""]
                for video in e["videos"][:1]:
                    md += [video_links(r, e, video), ""]
                extra_shots = e["screenshots"] if e["videos"] else e["screenshots"][1:]
                for c in e["comparisons"]:
                    md += comparison_table(c, lambda name: f"changelog/{r['tag']}/{e['slug']}/{name}")
                if e["body"] or extra_shots or len(e["videos"]) > 1:
                    md += ["<details>", "<summary>Explore this change</summary>", "", e["body"], ""]
                    for shot in extra_shots:
                        md += [f"![{shot['caption']}](changelog/{r['tag']}/{e['slug']}/{shot['file']})", ""]
                    for video in e["videos"][1:]:
                        md += [video_links(r, e, video), ""]
                    md += ["</details>", ""]
                if e["layout_comparison"]:
                    layout = e["layout_comparison"]
                    md += ["<details>", "<summary>Compare changelog layouts</summary>", "", layout["caption"], "",
                           f"![Before: old changelog layout](changelog/{r['tag']}/{e['slug']}/{layout['before']})", "",
                           f"![After: new changelog layout](changelog/{r['tag']}/{e['slug']}/{layout['after']})", "", "</details>", ""]
    CHANGELOG_MD.write_text("\n".join(md).rstrip() + "\n", encoding="utf-8", newline="\n")


def notes(version: str) -> str:
    r = next((x for x in releases() if x["version"] == version), None)
    if not r:
        raise SystemExit(f"no changelog for v{version}")
    out = []
    if own_summary(r):
        out += [own_summary(r), ""]
    for kind, label in KINDS.items():
        group = [e for e in r["entries"] if e["kind"] == kind]
        if not group:
            continue
        out += [f"## {label}", ""]
        for e in group:
            out += [f"### {e['title']}", "", e["summary"], ""]
            for shot in ([] if e["videos"] else e["screenshots"][:1]):
                out += [f"![{shot['caption']}]({image_url(r, e, shot)})", ""]
            for video in e["videos"][:1]:
                out += [video_links(r, e, video), ""]
            extra_shots = e["screenshots"] if e["videos"] else e["screenshots"][1:]
            for c in e["comparisons"]:
                out += comparison_table(c, lambda name: image_url(r, e, {"file": name}))
            if e["body"] or extra_shots or len(e["videos"]) > 1:
                out += ["<details>", "<summary>Explore this change</summary>", "", e["body"], ""]
                for shot in extra_shots:
                    out += [f"![{shot['caption']}]({image_url(r, e, shot)})", ""]
                for video in e["videos"][1:]:
                    out += [video_links(r, e, video), ""]
                out += ["</details>", ""]
            if e["layout_comparison"]:
                layout = e["layout_comparison"]
                out += ["<details>", "<summary>Compare changelog layouts</summary>", "", layout["caption"], "",
                        f"![Before: old changelog layout]({image_url(r, e, {'file': layout['before']})})", "",
                        f"![After: new changelog layout]({image_url(r, e, {'file': layout['after']})})", "", "</details>", ""]
    out += [
        "## Get it",
        "",
        f"Download the [Windows installer](https://github.com/{REPO}/releases/download/{r['tag']}/Frontline-windows-setup.exe)"
        f" or [Mac disk image](https://github.com/{REPO}/releases/download/{r['tag']}/Frontline-macos.dmg)."
        " On Mac, drag Frontline into a writable Applications folder before opening it; don't run it from the disk image.",
        "",
        "Installed copies keep themselves up to date. The game downloads and verifies the update, then offers a restart;"
        " you don't need to run the installer again.",
        "",
        f"On Linux, download [Frontline-linux.zip](https://github.com/{REPO}/releases/download/{r['tag']}/Frontline-linux.zip)"
        f" and unzip it. Windows and Mac ZIPs remain available below for portable installs. [All downloads]({WEBSITE}/play#download).",
        "",
        f"The whole history, with pictures: [Changelog]({WEBSITE}/changelog/#{r['tag']}).",
    ]
    return "\n".join(out).rstrip() + "\n"


def pending() -> list[dict]:
    """The entries waiting in changelog/unreleased/ for the next release."""
    return read_dir(UNRELEASED) if UNRELEASED.is_dir() else []


def pr_of(path: Path) -> int | None:
    """The pull request that added an entry: a squash merge's subject ends
    with "(#123)"."""
    subjects = subprocess.run(["git", "log", "--diff-filter=A", "--format=%s", "--", rel(path)], cwd=ROOT,
                              capture_output=True, text=True).stdout.splitlines()
    m = re.search(r"\(#(\d+)\)\s*$", subjects[-1]) if subjects else None
    return int(m.group(1)) if m else None


def release(version: str, name: str = "") -> None:
    """File every waiting entry under changelog/vVERSION/: everything merged
    since the last release, which is what the workflow has just built. The
    release is called `name`, or else after its headline entry."""
    waiting = pending()
    if not waiting:
        raise SystemExit("nothing to release: there are no entries in changelog/unreleased/")
    dest = LOG / f"v{version}"
    if dest.exists():
        raise SystemExit(f"{rel(dest)} already exists")
    dest.mkdir(parents=True)
    prs = sorted({n for e in waiting if (n := pr_of(e["path"]))})
    for e in waiting:
        md = e["path"]
        shutil.move(str(md), dest / md.name)
        pics = UNRELEASED / md.stem
        if pics.is_dir():
            shutil.move(str(pics), dest / md.stem)
    entries = read_dir(dest)
    name = name.strip() or release_name(entries)
    toml_lines = [
        f'version = "{version}"',
        f"name = {json.dumps(name)}",
        f'date = "{datetime.now(timezone.utc).date().isoformat()}"',
    ]
    if prs:
        toml_lines.append(f"pull_requests = [{', '.join(str(n) for n in prs)}]")
    (dest / "release.toml").write_text("\n".join(toml_lines) + "\n", encoding="utf-8", newline="\n")
    print(f"v{version}: {name} ({len(entries)} entries: {', '.join(e['slug'] for e in entries)})", file=sys.stderr)
    build()


def check(base: str | None, require: bool) -> int:
    problems = []
    for d in [UNRELEASED] + [r["dir"] for r in releases_safe(problems)]:
        if not d.is_dir():
            continue
        for p in sorted(d.glob("*.md")):
            if p.name.lower() == "readme.md":
                continue
            try:
                read_entry(p)
            except EntryError as e:
                problems.append(str(e))
            # (an entry's presentation record follows it into its release by
            # name: two of one name and it can't tell which is its own)
            used = [rel(q) for q in LOG.glob(f"v*/{p.name}")] if d == UNRELEASED else []
            if used:
                problems.append(f"{rel(p)}: {used[0]} already has that name. Give this entry another (its folder and tools/showcase/entries record too)")
    if require and base:
        changed = subprocess.run(["git", "diff", "--name-only", f"{base}...HEAD"], cwd=ROOT, capture_output=True, text=True).stdout.split()
        game = [f for f in changed if GAME.match(f)]
        entries = [f for f in changed if f.startswith("changelog/unreleased/") and f.endswith(".md") and not f.lower().endswith("readme.md")]
        if game and not entries:
            problems.append(
                "This pull request changes the game but adds no changelog entry.\n"
                "  Add changelog/unreleased/<what-changed>.md (changelog/README.md shows how), or label the pull\n"
                "  request 'no changelog' if players needn't hear about it."
            )
    for p in problems:
        print(f"::error::{p}" if os.environ.get("GITHUB_ACTIONS") else p, file=sys.stderr)
    if not problems:
        print("changelog entries are fine")
    return 1 if problems else 0


def releases_safe(problems: list) -> list:
    try:
        return releases()
    except EntryError as e:
        problems.append(str(e))
        return []


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("check")
    c.add_argument("--base")
    c.add_argument("--require", action="store_true")
    sub.add_parser("pending")
    r = sub.add_parser("release")
    r.add_argument("version")
    r.add_argument("--name", default="", help="what to call the release (default: after its headline entry)")
    sub.add_parser("build")
    n = sub.add_parser("notes")
    n.add_argument("version")
    nm = sub.add_parser("name")
    nm.add_argument("version")
    a = ap.parse_args()
    if a.cmd == "check":
        sys.exit(check(a.base, a.require))
    if a.cmd == "pending":
        for e in pending():
            print(f"{e['kind']:<9}{e['slug']}: {e['title']}")
    elif a.cmd == "release":
        release(a.version, a.name)
    elif a.cmd == "build":
        build()
    elif a.cmd == "notes":
        sys.stdout.write(notes(a.version))
    elif a.cmd == "name":
        r = next((x for x in releases() if x["version"] == a.version), None)
        print(r["name"] if r else "")


if __name__ == "__main__":
    try:
        main()
    except EntryError as e:
        print(e, file=sys.stderr)
        sys.exit(1)
