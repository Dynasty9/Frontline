---
name: changelog-presentation
description: Write and present Frontline changelog entries so they teach a player what changed - one clear WebM or a before and after, recorded on a real GPU, titled in a player's words.
---

The changelog is for players. Each entry answers "what will I notice, and why is it
good for me?" with a title, a one- or two-sentence summary, **one** piece of evidence,
and optional detail below. `changelog/README.md` ("Pictures and clips") is the
reference; CI enforces the limits.

## Words

- **Title**: what the player sees or gets, in their words, under 80 characters.
  "Wounded soldiers limp and stagger", "Cheaper shadows on Medium and High", "Tell
  vehicles which way to face". Not what the code does ("Captured injury motion",
  "Remove cascade blending"), and no imperative developer verbs ("Give", "Reduce",
  "Skip", "Load ... on first use").
- **Summary**: the outcome first, in plain words. No file, class, shader, thread,
  buffer, renderer or engine names, no commit hashes or PR numbers. A measured speed-up
  may give the number a player would feel (seconds of loading, ms a frame).
- **Details** (body): a short list of what a player will notice. Leave the
  implementation to the pull request.

## Evidence: one clip, or a before and after

Choose by what teaches the change:

- **Movement, timing, behaviour, effects, anything that plays differently**: one
  silent WebM (VP9), 5-15 s, 1600x900, under 15 MB, with a poster from the clip.
  Establish the scene, show the change happen, hold the result. This is the default.
- **How one view looks**: a matched before and after (`[[comparisons]]`), same
  scenario, seed, time, camera and size, "before" from `main`, "after" from the
  branch, no labels or dividers burned in. A second pair only when it teaches
  something the first doesn't (night as well as day). A clip and a pair can go together.
- **A new screen with nothing to compare**: one picture.
- **Invisible fixes and speed-ups**: text only. Never add a decorative shot.

CI refuses more than one clip, more than two pairs, more than one picture, or a
picture beside a clip or pair. New clips must be WebM.

Never put in front of a player: contact sheets or grids of many views, model sheets
and studio turntables of a part, animation-lab or test-stage footage, debug overlays,
text burned into the frame (hashes, PR numbers, "Current PR", renderer names), or a
second take of the same thing. Show the change in the game as a player sees it, at a
size where it reads on the website's card.

## Render on the reference PC, never in software

Every clip and picture for the changelog and the pull request is recorded on a real
graphics card at the **Cinematic** preset: the reference PC (RTX 3090, Forward+,
Cinematic), with `python tools/launch.py film` (the game-launch skill), through Remote Control or by
asking Alexander. Never the cloud container, a software rasterizer (llvmpipe,
lavapipe, SwiftShader) or the Compatibility renderer. Cloud, `shot` and `look` renders
are for checking your own work only.

Compatibility (`tools/launch.py web`, `--rendering-method gl_compatibility`, a stage
whose `renderer` is `gl_compatibility`) is used for footage **only when the
Compatibility renderer is what the change fixes**: the browser build or OpenGL
machines look or behave differently and the pull request changes that. Then record it
on the real GPU and say so in `compatibility_reason`. A change that also shows on
Forward+ is filmed on Forward+ at Cinematic, even if you checked it in the browser
too. Re-recording an older take that was made with Compatibility means recording it
again with `film`, not copying its renderer.

Record with Godot's movie writer (`--write-movie`), then encode:
`python tools/machine_queue.py run encode --label "<entry> clip" -- ffmpeg -i take.avi -an -c:v libvpx-vp9 -crf 34 -b:v 0 clip.webm`
and take the poster from a frame that explains the change. Check the encoded clip plays
and reads when paused.

**Take your turn on the PC.** Several sessions record on the reference PC (and the Mac) at
once, and side-by-side renders have locked it up. Every render goes through
`tools/launch.py` (or the footage recorder / `tools/showcase/capture.py`, which queue the
same way), and every encode, import or build you start yourself through
`python tools/machine_queue.py run KIND --label "..." -- COMMAND` (KIND: render, encode,
build, sim). They wait for a machine-wide slot, one render at a time, printing
`queued behind <who>`; let them wait, and never bypass it with a bare `godot`/`ffmpeg`
or `FL_QUEUE=off`. `python tools/machine_queue.py status` shows who holds the PC.

If no GPU is available, ship the entry as text, and say in the pull request that the
clip is still to be recorded on the PC. Don't substitute a software render.

## Presentation record

Add `tools/showcase/entries/<slug>.json` (format in that folder's README). For an
entry with media, `rendered_on` names the card, renderer and preset
(`"RTX 3090, Forward+, Cinematic"`); a change that is about another preset (say,
Medium shadows) is recorded at that preset with the reason in `preset_reason`; add `compatibility_reason` if it had to be
Compatibility. Keep the capture command, seed, camera and source revisions in the
record so the take can be repeated. `python3 tools/showcase/audit.py` and
`python3 .github/scripts/changelog.py check` must pass.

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

## Before publishing

Look at the poster and a few frames of the encoded clip at the website's card size,
check the before and after line up, and read the title and summary as a player who
has never seen the code. Existing released entries change only when asked; when they
are, regenerate `web/src/changelog.json` and `CHANGELOG.md` with
`changelog.py build` without touching versions or dates.
