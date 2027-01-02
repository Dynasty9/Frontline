# The changelog

Every change to the game comes with an entry here, written for players. Merging it releases nothing: entries wait in
`changelog/unreleased/` until someone presses the release button and merges the pull request it opens, and that
release ships all of them. The release workflow files them under its version (`changelog/v0.1.6/`), names the release, and shows it on
[the website's Changelog page](https://web-production-5a4c1.up.railway.app/changelog/), in the GitHub release's
notes and in [CHANGELOG.md](../CHANGELOG.md). A pull request never touches a version number.

## Adding an entry

A pull request that changes the game (anything under `scripts/` or `assets/`, `project.godot`, `main.tscn`, the
export presets or the icon) adds a file to `changelog/unreleased/`. CI fails without one. If players needn't hear
about the change, label the pull request `no changelog` instead.

`changelog/unreleased/fire-and-smoke.md`:

```markdown
+++
title = "Fire that spreads"
summary = "Woods, hedges, timber roofs and wrecks catch fire now, and spread it downwind until they burn out."
kind = "new"
headline = true

[[videos]]
file = "grass-fire.webm"
poster = "grass-fire.jpg"
caption = "A shell lands in long grass and the fire creeps out from the hole, downwind"
+++

- **What burns:** trees, hedges, crates, watchtowers, tents, plank huts, timber roofs and parked cars.
- **What sets it alight:** shells and bombs (grenades rarely), shot-up cars, wrecked vehicles, and heavy rounds
  landing in long grass.
- A fire takes hold, roars, then dies down. At full blaze it spreads, far more readily downwind.
```

- **The file name** is the entry's id: lower-case words joined by hyphens. No released entry may have the same one.
- **`title`**: what changed, in a few words a player would use (at most 80 characters). Say what they'll see or
  get, not what the code does: "Wounded soldiers limp and stagger", not "Captured injury motion"; "Cheaper shadows on
  Medium and High", not "Remove cascade blending". No imperative developer verbs ("Give", "Reduce", "Skip").
- **`summary`**: one or two sentences a player reads first (at most 320 characters). Plain words: no file, class,
  shader, thread, buffer or renderer names, and no commit hashes or PR numbers.
- **`kind`**: `new`, `improved` or `fixed`.
- **`headline`** (optional): this entry names the release when several changes ship together. Otherwise the first
  new feature does. **`release_name`** (optional) names the release something else.
- **Details**, below the `+++`: markdown, usually a short list. Say what a player will notice, in plain words. Leave
  out file names and implementation.
- **Its clip or pictures** go in a folder named like the entry, `changelog/unreleased/fire-and-smoke/`. See
  "Pictures and clips" below: one clip, or a before and after, rendered on a real graphics card.

Check your entry with `python .github/scripts/changelog.py check`.

## Pictures and clips

The changelog is there to show a player what changed. Each change leads with **one** piece of evidence they can
follow at a glance, not a gallery:

- **A clip** (`[[videos]]`) for anything that moves, happens over time or is about how something plays: one short
  WebM. This is the default for a change worth showing.
- **A before and after** (`[[comparisons]]`) when the change is how one view looks: the same shot from the old build
  and the new one. Two pairs at most, when a second really teaches something the first doesn't (day and night, say).
  A clip and a before and after can go together.
- **One picture** (`[[screenshots]]`) only for a change with nothing to compare and nothing moving, such as a new
  screen of the interface. Never beside a clip or a before and after.
- **Nothing** for fixes and speed-ups a player can't see: say what they'll notice in words. Don't add a decorative
  shot to give every entry a picture.

`changelog.py check` holds every entry to this: more than one clip, more than two before and afters, more than one
picture, or a picture beside a clip or a before and after fails CI.

What doesn't belong in a player's changelog: contact sheets and grids of many views, model sheets and studio
turntables of a single part, animation-lab or test-stage footage, debug overlays, text burned into the picture
(commit hashes, PR numbers, renderer names, "Current PR"), and anything rendered in software. Show the change in the
game as a player will see it.

### Render it on a real graphics card

Every clip and picture a player sees is rendered on a real graphics card with Forward+ at **Cinematic** (or the preset
the change is about, with the reason in `preset_reason`), at 1600×900: on the reference PC (RTX 3090) with
`python tools/launch.py film`, never in the
cloud, on a software rasterizer (llvmpipe, lavapipe, SwiftShader) or with the Compatibility renderer. Cloud and
software renders are for checking your own work only. The one exception is a change that only shows on the
Compatibility renderer (the browser build, OpenGL machines): render that on the real GPU with Compatibility and say
why in the presentation record.

The entry's presentation record (`tools/showcase/entries/<slug>.json`) says what rendered it, in `rendered_on`
(for example `"RTX 3090, Forward+, Cinematic"`), and `tools/showcase/audit.py` fails a new entry whose media has none,
names software or a cloud machine, names Compatibility without a `compatibility_reason`, or names a preset other
than Cinematic without a `preset_reason`.

### Clips

**WebM (VP9)**, silent, 5 to 15 seconds, 1600×900 (or 720p), under 15 MB, with a JPEG poster from the clip. New
entries take WebM only (older releases keep their MP4s and GIFs). Record with Godot's movie writer on the PC and
encode with `ffmpeg -i take.avi -an -c:v libvpx-vp9 -crf 34 -b:v 0 clip.webm`. Establish the scene, show the change
happen, hold the result: the clip must still make sense paused on its poster. Clips loop muted while on screen and
pause when scrolled away; reduced motion and Data Saver turn autoplay off.

```toml
[[videos]]
file = "grass-fire.webm"
poster = "grass-fire.jpg"
caption = "Fire spreads from the shell hole into the surrounding grass."
```

The caption says what the clip shows. Both files sit directly in the entry's folder.

### Before and after

The website shows a pair as one picture over the other with a divider to drag between them, labelled **Before** on
the left and **After** on the right; the GitHub release notes and `CHANGELOG.md` show them side by side under those
headings.

```toml
[[comparisons]]
before = "smoke-before.jpg"
after = "smoke-after.jpg"
caption = "Smoke now hangs low and drifts downwind instead of rising straight up."
```

- **Take both from the same place**: the same scenario, seed, time, camera (`--focus`, `--zoom`, `--pitch`,
  `--cam-yaw`) and size, so only the change differs. Render "before" from `main` and "after" from your branch.
- **Don't write "before" and "after" on the pictures**, or draw a divider into them: the labels are added for you.
- **The caption** says what changed between the two, in one sentence.
- JPEG at about quality 80, 1600×900, under 1.5 MB each, two different files in the entry's folder.

### One picture

```toml
[[screenshots]]
file = "server-browser.jpg"
caption = "The server browser lists battles on your network beside the online ones."
```

JPEG at about quality 80, 1600×900, under 1.5 MB.

## Showing it in the pull request

The reviewer should see the change without checking out the branch: put the same
clip and/or before and after in the pull request description, near the top.

1. Commit the entry's media and push the branch. Pictures load from a pushed commit,
   never from your working tree.
2. Run `python3 tools/showcase/pr_media.py <entry-slug>`. It prints the markdown: the
   clip's poster linked to the WebM with a "Play the clip" link, and each before and
   after as a Before | After table. Every link is pinned to the pushed commit on
   `raw.githubusercontent.com`, so it keeps loading after the branch is merged or
   deleted, and the script refuses to print anything that doesn't load yet.
3. Paste that into the description file. Use only markdown: no `<img>`, `<a>` or
   `<video>` tags, no relative paths, no `blob/...?raw=true` links. Tags and
   relative paths are what showed up as broken text or missing pictures before.
4. Send the description as a file, not as an inline string:
   `gh pr edit <n> --body-file body.md` (or
   `gh api -X PATCH repos/Dynasty9/Frontline/pulls/<n> -F body=@body.md`).
5. Check it rendered: `gh api repos/Dynasty9/Frontline/pulls/<n> -H "Accept: application/vnd.github.html+json" --jq .body_html | grep -c "<img"`
   must count every picture. If it is 0, or the description shows backticks or
   `&lt;`, the body was escaped on the way: write it again from the reference PC.
6. If the description gains anything that wasn't in your file (a footer, a
   signature), remove it: descriptions carry no tool or AI attribution.

GitHub plays a clip inline only when it is uploaded into the description by dragging
it into the web editor. A linked WebM opens in the browser instead, which is why the
poster stands in for the player. If the change needs to be seen moving to make
sense, a clip is required; a before and after alone won't do.

## What happens at release

Releasing is **Actions > Release > Run workflow** on `main` (pick `patch`, `minor` or `major`, and optionally a
name). `python .github/scripts/changelog.py pending` lists what it would ship. The workflow runs `changelog.py
release`, which moves every waiting entry into `changelog/vX.Y.Z/`, writes `release.toml` there (the version's name,
date and the pull requests its entries came from), and regenerates `web/src/changelog.json` (what the website shows)
and `CHANGELOG.md`. That lands on a `release/vX.Y.Z` branch with a pull request that shows the release notes as
they'll be published, with the build waiting in a draft release. Nothing is public until that pull request merges:
merging it publishes the release on GitHub and puts it on the website. To change the name or the step, run Release
again: it rebuilds the release and updates the pull request. It won't release with no entries waiting.

A release gathers many entries, so several may set `headline` or `release_name`. The first of them (new before
improved before fixed, then by file name) names the release, unless the person releasing gives it a name.

## Choose the medium, then build the presentation

Use the [changelog-presentation skill](../.agents/skills/changelog-presentation/SKILL.md)
and [reusable showcase stages](../tools/showcase/README.md). Register the decision in
`tools/showcase/entries/<slug>.json` and run `python3 tools/showcase/audit.py` with the
usual changelog check.
