"""Markdown that shows a changelog entry's clip and before and after in a pull request description.

    python3 tools/showcase/pr_media.py <entry-slug> [--ref COMMIT]

Prints a block to paste into the description: the clip's poster linked to the
WebM, and each before and after as a two-column table under Before and After.
Every link is pinned to a pushed commit (HEAD by default), not the branch, so the
pictures still load after the branch is merged or deleted. Before printing it
checks that the commit is on GitHub and that every file answers there, so a
missing push shows up here rather than as a broken picture.

GitHub plays a video inline only when it was uploaded into the description
(dragged into the editor). A raw WebM link opens the file, so the poster image
stands in for the player and links to the clip.

Write the description to a file and send it as a file, so nothing on the way
escapes its markup, then check the pictures rendered (changelog/README.md,
"Showing it in the pull request"):

    gh pr edit N --body-file body.md
"""

from __future__ import annotations

import argparse
import subprocess
import sys
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / ".github/scripts"))
import changelog  # noqa: E402


def url(ref: str, entry: dict, name: str) -> str:
    folder = entry["path"].parent.relative_to(changelog.ROOT).as_posix()
    return f"https://raw.githubusercontent.com/{changelog.REPO}/{ref}/{folder}/{entry['slug']}/{name}"


def answers(link: str) -> bool:
    try:
        with urllib.request.urlopen(
            urllib.request.Request(link, method="HEAD"), timeout=20
        ) as reply:
            return reply.status == 200
    except OSError:
        return False


def block(entry: dict, ref: str) -> str:
    out = []
    for v in entry["videos"]:
        out += [
            f"[![{v['caption']}]({url(ref, entry, v['poster'])})]({url(ref, entry, v['file'])})",
            "",
            f"**[Play the clip (WebM)]({url(ref, entry, v['file'])})**: {v['caption']}",
            "",
        ]
    for c in entry["comparisons"]:
        out += [
            "| Before | After |",
            "| --- | --- |",
            f"| ![Before: {c['caption']}]({url(ref, entry, c['before'])}) "
            f"| ![After: {c['caption']}]({url(ref, entry, c['after'])}) |",
            "",
            f"*{c['caption']}*",
            "",
        ]
    for s in entry["screenshots"]:
        out += [
            f"![{s['caption']}]({url(ref, entry, s['file'])})",
            "",
            f"*{s['caption']}*",
            "",
        ]
    return "\n".join(out).rstrip() + "\n"


def main() -> int:
    ap = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    ap.add_argument("slug")
    ap.add_argument(
        "--ref", default="HEAD", help="a commit that is pushed (default: HEAD)"
    )
    a = ap.parse_args()
    path = next(
        (
            p
            for p in [
                changelog.UNRELEASED / f"{a.slug}.md",
                *changelog.LOG.glob(f"v*/{a.slug}.md"),
            ]
            if p.is_file()
        ),
        None,
    )
    if not path:
        print(f"no changelog entry {a.slug}", file=sys.stderr)
        return 1
    entry = changelog.read_entry(path)
    if not (entry["videos"] or entry["comparisons"] or entry["screenshots"]):
        print(f"{a.slug} has no clip or pictures to show", file=sys.stderr)
        return 1
    ref = subprocess.run(
        ["git", "rev-parse", a.ref],
        cwd=changelog.ROOT,
        capture_output=True,
        text=True,
        check=True,
    ).stdout.strip()
    text = block(entry, ref)
    missing = [
        link
        for link in text.replace("(", " ").replace(")", " ").split()
        if link.startswith("https://") and not answers(link)
    ]
    if missing:
        print(
            "These don't load from GitHub yet: push the commit, then run this again.",
            file=sys.stderr,
        )
        print("\n".join(sorted(set(missing))), file=sys.stderr)
        return 1
    sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
