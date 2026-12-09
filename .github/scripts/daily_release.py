"""Release every day there's something to release.

A daily scheduled run calls `daily_release.py run`, which does what a person
would: if changelog entries are waiting in changelog/unreleased/, it presses Release (release.yml) on main, waits for the
build, merges the release's pull request and runs Publish release
(publish.yml), so the release goes out to the website, the matchmaker and every
copy of the game.

    daily_release.py plan                 what today's run would do, and why (no changes)
    daily_release.py run [--prepare]      release; with --prepare, stop at the open pull
                                          request and leave the merge to a person

The step is chosen from what's waiting: minor when any entry is a new feature
(kind = "new"), patch otherwise. Never major: a milestone is pressed by hand.

It doesn't release, and says why, when:
  - nothing is waiting: a quiet day, and the run passes;
  - the website's footage or copy is older than the game (site_media.py status
    --strict, check_intel.py, the same gate Release has). It exits non-zero
    without pressing Release, and nothing is bypassed: refresh the footage (site_media.py refresh --pr on a machine with a GPU) and merge it,
    and the next day's run releases. Release by hand with "Release with
    out-of-date website footage" ticked for a hotfix.
Anything else that stops Release (a release merged but not published, say)
fails the day's run with a link to the Release run that says why.

After the merge it runs Publish release itself too, so the release goes out
whichever token merged (a merge with a workflow's own token starts no other
workflow); if the merge already started Publish, the second run finds the
release out and only moves `production` to it again, which changes nothing.
It takes up to two hours (the build, then publishing), so run it in the
background.

Python 3.11+, standard library only; gh signed in.
"""

from __future__ import annotations

import argparse
import subprocess
import sys
import time
from datetime import datetime, timedelta, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import changelog  # noqa: E402
from release import REPO, ROOT, api, fail, summary  # noqa: E402

FOOTAGE = ROOT / ".agents" / "skills" / "website-footage" / "scripts"
POLL = 30  # seconds between looks at a run
RELEASE_TIMEOUT = timedelta(minutes=100)  # a release takes 10 to 30 minutes
PUBLISH_TIMEOUT = timedelta(minutes=20)


# --- deciding --------------------------------------------------------------------------------

def bump_for(entries: list[dict]) -> str:
    """minor when anything waiting is a new feature, patch otherwise."""
    return "minor" if any(e["kind"] == "new" for e in entries) else "patch"


def footage_problem() -> str | None:
    """Why the website's footage or copy blocks a release, or None when it doesn't.
    The same checks as Release's own gate, run first so a blocked day says so plainly."""
    for script, args in (("site_media.py", ["status", "--strict"]), ("check_intel.py", [])):
        r = subprocess.run([sys.executable, str(FOOTAGE / script), *args], cwd=ROOT,
                           capture_output=True, text=True, encoding="utf-8")
        if r.returncode != 0:
            return (r.stdout + r.stderr).strip() or f"{script} failed"
    return None


def next_version(bump: str) -> str:
    return subprocess.run(["bash", str(ROOT / ".github" / "scripts" / "next-version.sh"), bump], cwd=ROOT,
                          check=True, capture_output=True, text=True).stdout.strip()


def plan() -> dict:
    """{"action": "skip" | "blocked" | "release", "reason": ..., "bump", "version", "entries"}"""
    entries = changelog.pending()
    if not entries:
        return {"action": "skip", "reason": "nothing to release: no changelog entries are waiting"}
    problem = footage_problem()
    if problem:
        return {"action": "blocked", "entries": entries,
                "reason": "the website's footage or copy is older than the game, so Release won't start.\n\n"
                          + problem}
    bump = bump_for(entries)
    return {"action": "release", "entries": entries, "bump": bump, "version": next_version(bump),
            "reason": f"{len(entries)} change(s) waiting"}


# --- GitHub ----------------------------------------------------------------------------------

def dispatch(workflow: str, inputs: dict[str, str]) -> dict:
    """Run `workflow` on main and return its run, once GitHub has made it."""
    since = datetime.now(timezone.utc) - timedelta(seconds=5)
    args = ["-f", "ref=main"] + [a for k, v in inputs.items() for a in ("-f", f"inputs[{k}]={v}")]
    api(f"repos/{REPO}/actions/workflows/{workflow}/dispatches", *args, method="POST")
    stamp = since.strftime("%Y-%m-%dT%H:%M:%SZ")
    for _ in range(20):
        time.sleep(6)
        runs = api(f"repos/{REPO}/actions/workflows/{workflow}/runs?event=workflow_dispatch&branch=main"
                   f"&created=%3E%3D{stamp}&per_page=10") or {}
        if runs.get("workflow_runs"):
            return min(runs["workflow_runs"], key=lambda r: r["created_at"])
    fail(f"started {workflow} but its run didn't show up within two minutes")


def wait(run: dict, timeout: timedelta) -> dict:
    deadline = datetime.now(timezone.utc) + timeout
    print(f"waiting for {run['html_url']}", flush=True)
    while run["status"] != "completed":
        if datetime.now(timezone.utc) > deadline:
            fail(f"{run['name']} is still running after {timeout}: {run['html_url']}")
        time.sleep(POLL)
        run = api(f"repos/{REPO}/actions/runs/{run['id']}")
    return run


def release_pr(version: str) -> dict | None:
    prs = api(f"repos/{REPO}/pulls?state=open&base=main&head={REPO.split('/')[0]}:release/v{version}") or []
    return prs[0] if prs else None


def merge(pr: dict) -> None:
    result = api(f"repos/{REPO}/pulls/{pr['number']}/merge", "-f", "merge_method=squash",
                 "-f", f"sha={pr['head']['sha']}", "-f", f"commit_title={pr['title']} (#{pr['number']})",
                 method="PUT", check=False)
    if not result or not result.get("merged"):
        fail(f"couldn't merge {pr['html_url']}: merge it yourself to publish the release")
    print(f"merged {pr['html_url']}")


# --- the day's run ---------------------------------------------------------------------------

def run(prepare: bool) -> None:
    p = plan()
    if p["action"] == "skip":
        print(p["reason"].capitalize() + ".")
        summary(f"## No release today\n\n{p['reason'].capitalize()}.")
        return
    if p["action"] == "blocked":
        summary("## No release today: the website's footage is out of date\n\n```\n" + p["reason"] + "\n```\n\n"
                f"{len(p['entries'])} change(s) are waiting. Refresh the footage on a machine with a GPU, from an"
                " up-to-date main (`python .agents/skills/website-footage/scripts/site_media.py refresh --pr`), and"
                " merge its pull request: the next daily run releases. Or release by hand now with"
                " \"Release with out-of-date website footage\" ticked.")
        fail("No release today: " + p["reason"].splitlines()[0])

    version, bump = p["version"], p["bump"]
    print(f"releasing v{version} ({bump}): {p['reason']}", flush=True)
    built = wait(dispatch("release.yml", {"bump": bump}), RELEASE_TIMEOUT)
    if built["conclusion"] != "success":
        summary(f"## No release today\n\n[Release]({built['html_url']}) ended {built['conclusion']}: it says why.")
        fail(f"Release ended {built['conclusion']}: {built['html_url']}")
    pr = release_pr(version)
    if not pr:
        fail(f"Release passed but there's no open pull request from release/v{version}: {built['html_url']}")
    if prepare:
        summary(f"## v{version} is ready\n\nMerge [{pr['title']}]({pr['html_url']}) to publish it.")
        return
    if pr["draft"]:
        fail(f"{pr['html_url']} is still a draft: check it, then mark it ready and merge it to publish")
    merge(pr)
    published = wait(dispatch("publish.yml", {}), PUBLISH_TIMEOUT)
    if published["conclusion"] != "success":
        summary(f"## v{version} merged but not published\n\n[Publish release]({published['html_url']}) ended"
                f" {published['conclusion']}: fix the cause and run it again.")
        fail(f"Publish release ended {published['conclusion']}: {published['html_url']}")
    summary(f"## Released v{version}\n\n[{pr['title']}]({pr['html_url']}), published by"
            f" [Publish release]({published['html_url']}).")
    print(f"released v{version}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("plan", help="what today's run would do (changes nothing)")
    r = sub.add_parser("run", help="release, if there's something to release")
    r.add_argument("--prepare", action="store_true", help="stop at the release's pull request; don't merge it")
    args = ap.parse_args()
    if args.cmd == "plan":
        p = plan()
        print(p["action"] + (f" v{p['version']} ({p['bump']})" if p["action"] == "release" else "") + ": " + p["reason"])
    else:
        run(args.prepare)


if __name__ == "__main__":
    main()
