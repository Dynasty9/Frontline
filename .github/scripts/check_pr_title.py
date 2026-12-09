"""Check that a pull request's title says, in plain words, what changes.

The title is what a reader sees in the list of pull requests, so it should read
like a line in the changelog: a short sentence in a player's (or a maintainer's)
words, not a branch name, a commit-type tag or a code identifier.

Usage: PR_TITLE="..." python3 .github/scripts/check_pr_title.py
"""

import os
import re
import sys

MAX_LEN = 80
# The daily cleanup runs keep their kind in front ("Cleanup (simplify): ...").
CLEANUP = re.compile(r"^Cleanup \([a-z ]+\): ")
# The release workflow names its own pull request after the release's lead entry.
RELEASE = re.compile(r"^Release v\d+\.\d+\.\d+")

RULES = [
    (re.compile(r"^\S+/\S+$|^[\w.-]+$"),
     "looks like a branch name or a single word; describe the change in a sentence"),
    (re.compile(r"^(?:feat|fix|chore|docs|refactor|perf|test|ci|build|style)(?:\(.*?\))?!?:"),
     "drop the commit-type prefix; start with what changes"),
    (re.compile(r"^\s*(?:\[[^\]]*\]|wip\b|draft\b)", re.I),
     "drop the [tag], WIP or draft marker; draft status says that already"),
    (re.compile(r"`"),
     "no code in backticks; say what it does in plain words"),
    (re.compile(r"\b[A-Za-z]+_[A-Za-z0-9_]+\b"),
     "no snake_case or CONSTANT names; say what they do in plain words"),
    (re.compile(r"\b[A-Za-z_]\w*\.[a-z_]\w*\(|\b[A-Z][a-z]\w*\.[a-z_]\w+"),
     "no Class.method names; say what they do in plain words"),
    (re.compile(r"\.(?:gd|gdshader|py|rs|mjs|js|ts|tsx|json|yml|tscn|cfg)\b"),
     "no file names; say what the change does"),
    (re.compile(r"#\d+"),
     "no PR or issue numbers; link them in the description"),
]


def problems(title: str) -> list[str]:
    title = title.strip()
    if not title:
        return ["the title is empty"]
    if RELEASE.match(title):
        return []
    found = []
    if len(title) > MAX_LEN:
        found.append(f"{len(title)} characters; keep it to {MAX_LEN} (put the detail in the description)")
    body = CLEANUP.sub("", title)
    for pattern, why in RULES:
        if pattern.search(body):
            found.append(why)
    if title[:1].islower():
        found.append("start with a capital letter (sentence case)")
    if title.endswith("."):
        found.append("no full stop at the end")
    return found


def main() -> int:
    title = os.environ.get("PR_TITLE", "")
    found = problems(title)
    if not found:
        print(f"Title OK: {title}")
        return 0
    print(f"Pull request title: {title!r}")
    for why in found:
        print(f"::error title=Pull request title::{why}")
    print("Write a short sentence about what changes for players (or maintainers),")
    print("like 'Tanks reverse into cover to keep their front armour forward'. See AGENTS.md.")
    return 1


if __name__ == "__main__":
    sys.exit(main())
