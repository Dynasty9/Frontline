#!/usr/bin/env python3
"""gdlint (gdtoolkit) over every GDScript file, held to a baseline.

The rules are in gdlintrc at the root. The scripts already break some of them
(a name out of the GDScript style, an argument no one reads), so
.github/lint/gdlint-baseline.json holds each file's count per rule, and the
counts may only fall: a file with more than its baseline fails here, naming
the lines. A new file starts at zero, so it has to be clean throughout.

When a change clears some of them, lower the baseline to match:
    python3 .github/scripts/lint_gdscript.py --write

gdtoolkit's parser lags Godot's grammar a little, so a few scripts that Godot
reads fine it can't parse. Those are in the baseline under "unparsed" and
skipped; a script that newly can't be parsed fails, since it may be a real
syntax error (check it with Godot's --import, and if it's fine, --write).

Needs gdtoolkit 4 (pip install "gdtoolkit==4.5.0", the version CI uses).
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from collections import Counter
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import lark
import yaml
from gdtoolkit.linter import DEFAULT_CONFIG, lint_code

ROOT = Path(__file__).resolve().parents[2]
CONFIG = ROOT / "gdlintrc"
BASELINE = ROOT / ".github" / "lint" / "gdlint-baseline.json"
UNPARSED = "unparsed"


def load_config() -> dict:
    config = dict(DEFAULT_CONFIG)
    with open(CONFIG, encoding="utf-8") as handle:
        config.update(yaml.load(handle.read(), Loader=yaml.Loader) or {})
    return config


def scripts() -> list[str]:
    out = subprocess.run(
        ["git", "ls-files", "-z", "--", "*.gd"], cwd=ROOT, capture_output=True, check=True
    ).stdout.decode()
    return sorted(p for p in out.split("\0") if p)


def lint_one(args: tuple[str, dict]) -> tuple[str, list[tuple[str, int, str]]]:
    rel, config = args
    text = (ROOT / rel).read_text(encoding="utf-8")
    try:
        problems = lint_code(text, config)
    except (lark.exceptions.UnexpectedInput, lark.indenter.DedentError) as err:
        line = getattr(err, "line", 0) or 0
        return rel, [(UNPARSED, line, f"gdtoolkit can't parse it: {str(err).splitlines()[0]}")]
    return rel, [(p.name, p.line, p.description) for p in problems]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--write", action="store_true", help="rewrite the baseline to the counts found now")
    args = parser.parse_args()

    config = load_config()
    files = scripts()
    # (gdtoolkit builds its parser cache on first use, creating its folder
    # without allowing for another process doing the same: build it here once,
    # before the workers start, or on a cold machine they race and one fails)
    lint_code("var warm = 1\n", config)
    with ProcessPoolExecutor() as pool:
        results = dict(pool.map(lint_one, [(f, config) for f in files], chunksize=8))

    found: dict[str, dict[str, int]] = {}
    for rel, problems in results.items():
        counts = Counter(name for name, _, _ in problems)
        if counts:
            found[rel] = dict(sorted(counts.items()))

    if args.write:
        BASELINE.parent.mkdir(parents=True, exist_ok=True)
        BASELINE.write_text(json.dumps(dict(sorted(found.items())), indent=2) + "\n", encoding="utf-8")
        total = sum(sum(c.values()) for c in found.values())
        print(f"baseline written: {total} findings in {len(found)} of {len(files)} scripts")
        return 0

    baseline: dict[str, dict[str, int]] = json.loads(BASELINE.read_text(encoding="utf-8"))
    worse: list[str] = []
    better: list[str] = []
    for rel in files:
        now = found.get(rel, {})
        was = baseline.get(rel, {})
        if was.get(UNPARSED) and now.get(UNPARSED):
            continue  # gdtoolkit couldn't read it before either: nothing to compare
        for rule in sorted(set(now) | set(was)):
            if now.get(rule, 0) > was.get(rule, 0):
                worse.append(f"{rel}: {now[rule]} x {rule} (baseline {was.get(rule, 0)})")
                worse += [f"  {rel}:{line}: {desc} ({rule})" for name, line, desc in results[rel] if name == rule]
            elif now.get(rule, 0) < was.get(rule, 0):
                better.append(rel)

    print(f"gdlint: {len(files)} scripts, {sum(sum(c.values()) for c in found.values())} findings in the baseline's rules")
    if better:
        print(
            f"{len(set(better))} scripts are below their baseline; lower it with"
            f" `python3 .github/scripts/lint_gdscript.py --write`: {', '.join(sorted(set(better)))}"
        )
    if worse:
        print("\nScripts with more gdlint findings than their baseline (.github/lint/gdlint-baseline.json):")
        print("\n".join(worse))
        print("\nFix them (the rules are in gdlintrc), or if a finding is wrong, say why in a comment and disable it on that line")
        print("with `# gdlint:ignore = rule-name` above it.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
