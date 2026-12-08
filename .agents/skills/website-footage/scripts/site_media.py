"""Keep the website's footage and game-derived copy up to date in one command.

    site_media.py status [--strict]       how far the game has moved since the site's footage was rendered
    site_media.py refresh                 re-render every clip and still the site uses, and install them
      [--if-changed] [--pr] [--jobs 3] [--godot PATH] [--work DIR]

`status` needs only git and Python, so it runs anywhere (the Website CI workflow
writes it into its job summary). It reads rendered.json, which `refresh` writes
next to shots.json: the game commit the site's footage was rendered from, and
when. It lists the game commits since then: anything outside the website, docs
and tooling that record.py copies into the game it films. With --strict it
fails (exit 1) when there are any, or when the footage was rendered from a
commit that isn't in this branch's history: the Release workflow runs it so a
release can't ship with footage of an older game.

`refresh` is the whole footage pass in one go, for a machine with a real GPU
(the High-quality movie writer times out on software rendering):

  1. check_intel.py --fix, so the counts follow the game;
  2. record.py --render <every clip and still in web/public/media> --install;
  3. rendered.json updated to this commit;
  4. check_intel.py again, which fails if any copy still needs a hand edit.

--if-changed skips everything when no game commit landed since rendered.json.
--pr then commits the result on a new branch (site-media/YYYY-MM-DD), pushes it
and opens a draft pull request with `gh`, so a scheduled run ends in something
to review rather than a dirty checkout. Run it from a checkout of main that has
nothing else in it (a worktree of its own is best).

Which clips and stills to render comes from what the site already has: every
output and still in shots.json whose file is in web/public/media. The
changelog's clips live elsewhere and are left alone.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
import time
from datetime import date
from pathlib import Path

HERE = Path(__file__).resolve().parent
SKILL = HERE.parent
REPO = SKILL.parents[2]
MEDIA = REPO / "web" / "public" / "media"
STAMP = SKILL / "rendered.json"
INTEL = REPO / "web" / "src" / "lib" / "intel.ts"

# what record.py leaves out of the game it films: changes here don't change the footage
NOT_GAME = [".github", ".agents", ".claude", "web", "matchmaker", "docs", "design", "changelog", "export", "build",
            "README.md", "CHANGELOG.md"]


def git(*args: str, check: bool = True) -> str:
    r = subprocess.run(["git", *args], cwd=REPO, capture_output=True, text=True)
    if check and r.returncode:
        sys.exit(f"git {' '.join(args)} failed:\n{r.stderr.strip()}")
    return r.stdout.strip()


def site_names(shots: dict) -> tuple[list[str], list[str]]:
    """The outputs and stills the website shows now (their files are in web/public/media)."""
    outputs = [n for n in shots["outputs"] if (MEDIA / f"{n}.mp4").exists()]
    stills = [n for n in shots.get("stills", {}) if (MEDIA / f"{n}.jpg").exists()]
    return outputs, stills


def stamp() -> dict:
    return json.loads(STAMP.read_text(encoding="utf-8")) if STAMP.exists() else {}


def on_branch(commit: str) -> bool:
    """Whether `commit` is in HEAD's history (a render from an unmerged branch isn't)."""
    return bool(commit) and subprocess.run(["git", "merge-base", "--is-ancestor", commit, "HEAD"], cwd=REPO,
                                           capture_output=True).returncode == 0


def game_commits_since(commit: str) -> list[str]:
    """Commits since `commit` that change the game record.py films (newest first)."""
    if not on_branch(commit):
        return []
    spec = ["--", "."] + [f":(exclude){p}" for p in NOT_GAME]
    out = git("log", "--format=%h %ad %s", "--date=short", f"{commit}..HEAD", *spec)
    return [line for line in out.splitlines() if line]


def status(summary: Path | None, strict: bool) -> int:
    s = stamp()
    lines: list[str] = []
    commits: list[str] = []
    stale = False
    if not s:
        lines.append("No rendered.json yet: nobody has run `site_media.py refresh`, so the footage's age is unknown.")
        stale = True
    elif not on_branch(s["commit"]):
        lines.append(f"The footage was rendered from {s['commit']}, which isn't in this branch's history "
                     "(rendered from an unmerged branch?), so what it shows is unknown.")
        stale = True
    else:
        commits = game_commits_since(s["commit"])
        days = (date.today() - date.fromisoformat(s["rendered"])).days
        lines.append(f"Site footage rendered {s['rendered']} ({days} day{'' if days == 1 else 's'} ago) from {s['commit']}.")
        if commits:
            lines.append(f"{len(commits)} game commit(s) since; the footage may not show them:")
            lines += [f"  {c}" for c in commits[:30]]
            if len(commits) > 30:
                lines.append(f"  ... and {len(commits) - 30} more")
            stale = True
        else:
            lines.append("No game changes since: the footage is current.")
    if stale:
        lines.append("Refresh it on a machine with a GPU, from an up-to-date main:")
        lines.append("  python .agents/skills/website-footage/scripts/site_media.py refresh --pr")
    print("\n".join(lines))
    if summary:
        with summary.open("a", encoding="utf-8") as f:
            f.write("### Website footage\n\n```\n" + "\n".join(lines) + "\n```\n")
    return 1 if strict and stale else 0


def run(cmd: list[str]) -> None:
    print("\n$ " + " ".join(cmd), flush=True)
    subprocess.run(cmd, cwd=REPO, check=True)


def refresh(a: argparse.Namespace) -> int:
    if a.if_changed:
        s = stamp()
        if s and not game_commits_since(s["commit"]):
            print(f"No game changes since the footage was rendered ({s['commit']}, {s['rendered']}): nothing to do.")
            return 0
    if a.pr and git("status", "--porcelain"):
        sys.exit("--pr needs a clean checkout (it commits what the refresh changes, and only that).")

    shots = json.loads((SKILL / "shots.json").read_text(encoding="utf-8"))
    outputs, stills = site_names(shots)
    py = sys.executable
    # it exits 1 on copy only a person can fix: carry on, and say so at the end
    subprocess.run([py, str(HERE / "check_intel.py"), "--fix"], cwd=REPO)

    cmd = [py, str(HERE / "record.py"), "--render", *dict.fromkeys(outputs + stills), "--install", "--jobs", str(a.jobs)]
    if a.godot:
        cmd += ["--godot", a.godot]
    if a.work:
        cmd += ["--work", a.work]
    t0 = time.time()
    run(cmd)

    head = git("rev-parse", "--short", "HEAD")
    STAMP.write_text(json.dumps({"commit": head, "rendered": time.strftime("%Y-%m-%d"),
                                 "outputs": outputs, "stills": stills}, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(f"\nrendered {len(outputs)} clips and {len(stills)} stills from {head} in {(time.time() - t0) / 60:.0f} min")

    intel = subprocess.run([py, str(HERE / "check_intel.py")], cwd=REPO, capture_output=True, text=True)
    print(intel.stdout)
    stale = [line for line in intel.stdout.splitlines() if line.startswith("STALE")]

    if a.pr:
        branch = f"site-media/{time.strftime('%Y-%m-%d')}"
        git("checkout", "-B", branch)
        git("add", str(MEDIA), str(INTEL), str(STAMP))
        if not git("diff", "--cached", "--name-only"):
            print("The renders came out the same as what's checked in: no pull request.")
            return 0
        changed = git("diff", "--cached", "--stat")
        git("commit", "-m", f"Refresh the website's footage from {head}")
        git("push", "-u", "origin", branch, "--force-with-lease")
        body = (f"Re-rendered every clip and still on the website from `{head}` "
                f"with `site_media.py refresh --pr`.\n\n```\n{changed}\n```\n\n"
                "Watch the clips before merging: a cut can land on a camera glide or empty ground "
                "when the game's timing changes (fix its `from`/`to` in shots.json and re-run).\n")
        if stale:
            body += "\n**The site's copy needs a hand edit** (`check_intel.py`):\n\n```\n" + "\n".join(stale) + "\n```\n"
        subprocess.run(["gh", "pr", "create", "--draft", "--base", "main", "--head", branch,
                        "--title", f"Refresh the website's footage ({time.strftime('%Y-%m-%d')})", "--body", body],
                       cwd=REPO, check=True)
    return 1 if stale else 0


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    st = sub.add_parser("status", help="how far the game has moved since the footage was rendered")
    st.add_argument("--summary", type=Path, help="also append it, as Markdown, to this file ($GITHUB_STEP_SUMMARY)")
    st.add_argument("--strict", action="store_true", help="exit 1 if the footage is older than the game")
    rf = sub.add_parser("refresh", help="re-render and install everything the site shows")
    rf.add_argument("--if-changed", action="store_true", help="do nothing when no game commit landed since the last render")
    rf.add_argument("--pr", action="store_true", help="commit on a new branch, push it and open a draft pull request")
    rf.add_argument("--jobs", type=int, default=3)
    rf.add_argument("--godot")
    rf.add_argument("--work")
    a = ap.parse_args()
    sys.exit(status(a.summary, a.strict) if a.cmd == "status" else refresh(a))


if __name__ == "__main__":
    main()
