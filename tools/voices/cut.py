#!/usr/bin/env python3
"""Cuts recording sessions into lines and packs each voice's into one file.

    python tools/voices/cut.py build/voices              # every session there
    python tools/voices/cut.py build/voices --report     # and list the poorest

Reads sessions.json (lines.py) and session_NNN.mp3, and the takes speak.py made
(spoken/, used over any other take of the line), finds each line by forced
alignment against the words it should hold, and writes assets/audio/voice/:
one Ogg Vorbis file per voice, its lines one after another with silence between,
and voices.json, where each line is in it. A line the recording got wrong (its
words don't fit what's heard) is left out, and the game shows it as text only.
A take that holds several lines, or a gap for a grid square, is cut at the pauses
by the listener (Whisper), which then writes down each piece: one that starts or
ends in the middle of a sound, or isn't the right words, is left out.
Lines the game has already and no session holds are kept as they are, as long as
the script (script.json, from lines.py) still has them.
Needs torch, torchaudio, librosa, faster-whisper and ffmpeg.
"""
import difflib
import json
import re
import subprocess
import sys
from pathlib import Path

import librosa
import numpy as np
import soundfile
import torch
import torchaudio
from faster_whisper import WhisperModel
from faster_whisper.tokenizer import Tokenizer
from scipy.signal import butter, lfilter, sosfilt

from lines import HINT, ORDER_REPLIES, SPEAKERS, plain

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/audio/voice"
RATE = 24000  # what the banks are kept at
ALIGN_RATE = 16000
FIT = 0.35  # how well (0-1) a line's sounds must match its words to be kept
SAME = 0.7  # how alike (0-1) a line and what a listener writes down must be, for one that didn't fit
APART = 0.18  # s of silence that sets a stray sound apart from the words
SHORT = 40  # letters: a longer line has no room for a stray sound
EDGE = 0.2  # how loud (0-1, of what's round it) the place a take is cut at may be
GAP = 0.3  # s of silence between lines in a bank
LOADING = 3.0  # and after a briefing, whose end can fall in a frame that loading holds up
LOUD = 0.1  # a shout's level, and the radio's (RMS of its loud parts)
## ...and what isn't shouted, which has to sound it: a whisper as loud as a scream is what gives a recording away.
QUIET = {"whisper": 0.035, "quiet": 0.04, "dazed": 0.055, "exhausted": 0.05, "tense": 0.06, "": 0.06}
BREATH = 0.16  # the longest pause left inside a shout (s): the readers leave stage pauses
PUSH = 1.6  # how hard a shout is driven into the microphone
PEAK = 0.9
SOUNDS = {"a": "ay", "b": "bee", "c": "see", "d": "dee", "e": "ee", "f": "ef", "g": "gee", "h": "aitch", "i": "eye",
          "p": "pee", "q": "cue", "r": "ar", "s": "ess", "t": "tee", "v": "vee", "gs": "gees", "vs": "vees"}
WORD = re.compile(r"[a-z']+")

bundle = torchaudio.pipelines.MMS_FA


def letters(words):
    """The words as the aligner spells them. A capital on its own is a letter's name."""
    out = []
    for w in re.findall(r"[A-Za-z']+", words):
        if len(w) == 1 and w.isupper() and w not in "AI" or w in ("Gs", "Vs", "Rs", "Ps"):
            w = SOUNDS.get(w.lower(), w)
        w = "".join(WORD.findall(w.lower()))
        if w.strip("'"):
            out.append(w)
    return out


def pieces(words):
    """[words, is a stand-in] for each stretch of a line ("<...>" marks a stand-in)."""
    out = []
    if "|" in words:
        return [[letters(part), False] for part in words.split("|")]
    for i, part in enumerate(re.split(r"[<>]", words)):
        got = letters(part)
        if got:
            out.append([got, i % 2 == 1])
    return out


class Aligner:
    def __init__(self):
        self.model = bundle.get_model().eval()
        self.tokens = bundle.get_tokenizer()
        self.align = bundle.get_aligner()

    def sounds(self, wave):
        """What's heard, moment by moment. Taken a stretch at a time to spare memory."""
        step, edge = 30 * ALIGN_RATE, 2 * ALIGN_RATE
        hop = 320
        out = []
        with torch.inference_mode():
            for start in range(0, len(wave), step):
                a = max(0, start - edge)
                b = min(len(wave), start + step + edge)
                chunk = torch.tensor(wave[a:b])[None]
                if chunk.shape[1] < 1600:
                    break
                got = self.model(chunk)[0][0]
                first = (start - a) // hop
                out.append(got[first:first + (step // hop if b < len(wave) else len(got))])
        return torch.cat(out)

    def words(self, wave, words):
        """[start, end, fit] in seconds for each word."""
        heard = self.sounds(wave)
        spans = self.align(heard, self.tokens(words))
        sec = len(wave) / ALIGN_RATE / len(heard)
        out = []
        for s in spans:
            n = sum(len(t) for t in s)
            out.append([s[0].start * sec, s[-1].end * sec, sum(t.score * len(t) for t in s) / n])
        return out


class Listener:
    """A second opinion on a line that didn't fit. The aligner is sure of where
    a number is but never of the number, so those are heard here. It also finds
    the words in speak.py's takes, which are short and have pauses to cut at."""

    def __init__(self, notes):
        self.model = None
        self.notes = notes  # what's been heard already (a file: listening is slow)
        self.heard = json.loads(notes.read_text(encoding="utf-8")) if notes.exists() else {}

    def load(self):
        self.model = self.model or WhisperModel("small.en", compute_type="int8")

    def words(self, path, line):
        """[start, end, fit] in seconds for each word of a take, the parts of its line set apart by the pauses."""
        self.load()
        wave, _ = librosa.load(path, sr=ALIGN_RATE)
        words = [w for got, _ in line for w in got]
        tokenizer = Tokenizer(self.model.hf_tokenizer, False)
        sounds = self.model.feature_extractor(wave)[:, :3000]
        frames = min(3000, len(wave) // 160)
        sounds = self.model.encode(np.pad(sounds, ((0, 0), (0, 3000 - sounds.shape[1]))))
        found = self.model.find_alignment(tokenizer, [tokenizer.encode(" " + " ".join(words))], sounds, frames)[0]
        at = [[float(w["start"]), float(w["end"]), float(w["probability"])] for w in found if w["word"].strip()]
        if len(at) != len(words):
            return None
        return apart(wave, line, at)

    def agrees(self, session, key, clips, words):
        note = "%s %s" % (session, key)
        if note not in self.heard:
            self.load()
            self.heard[note] = self.hears(clips, words)
            self.notes.write_text(json.dumps(self.heard, ensure_ascii=False), encoding="utf-8")
        return self.heard[note]

    def only(self, voice, key, clip, words):
        """A take without the stray breaths and sounds before and after its words, which the voice model likes to add."""
        parts = sounds(clip)
        want = plain(re.sub("<.*?>|\\[.*?\\]", " ", words))
        if len(parts) < 2 or len(want) > SHORT:
            return clip
        note = "only %s %s %.3f" % (voice, key, len(clip) / RATE)
        if note not in self.heard:
            self.load()
            fits = []
            for i in range(min(3, len(parts))):
                for j in range(max(i, len(parts) - 3), len(parts)):
                    a, b = parts[i][0], parts[j][1]
                    fits.append([round(self.likeness([clip[a:b]], want, HINT), 2), a - b, a, b])
            fit, _less, a, b = max(fits)
            self.heard[note] = [a, b] if fit >= SAME else [0, len(clip)]
            self.notes.write_text(json.dumps(self.heard, ensure_ascii=False), encoding="utf-8")
        a, b = self.heard[note]
        return trim(clip[max(0, a - int(0.03 * RATE)):b + int(0.08 * RATE)])

    def hears(self, clips, words):
        return self.likeness(clips, plain(re.sub("<.*?>", " ", words))) >= SAME

    def likeness(self, clips, want, hint=None):
        gap = np.zeros(int(0.2 * RATE), dtype=np.float32)
        wave = np.concatenate([x for c in clips if c is not None for x in (gap, c)] + [gap])
        wave = librosa.resample(wave.astype(np.float32), orig_sr=RATE, target_sr=ALIGN_RATE)
        parts, _ = self.model.transcribe(wave, beam_size=3, initial_prompt=hint, condition_on_previous_text=False)
        return difflib.SequenceMatcher(None, plain(" ".join(p.text for p in parts)), want).ratio()


def apart(wave, line, at):
    """Moves each join between two parts of a take to the longest pause near it: the listener's times are a tenth of a
    second out, enough to leave the end of one shout on the start of the next."""
    hop = 80
    level = librosa.feature.rms(y=wave, frame_length=320, hop_length=hop)[0]
    sec = hop / ALIGN_RATE
    n = 0
    for got, _stand_in in line[:-1]:
        n += len(got)
        before, after = at[n - 1], at[n]
        i = int((before[0] + before[1]) / 2 / sec)
        j = min(len(level), int((after[0] + max(after[1], after[0] + 0.1)) / 2 / sec) + 1)
        if j - i < 3:
            continue
        still = level[i:j] < max(level[max(0, i - 200):j + 200].max() * 0.06, 0.002)
        a = b = run = 0
        for k, quiet in enumerate(still):
            run = run + 1 if quiet else 0
            if run > b - a:
                a, b = k + 1 - run, k + 1
        if (b - a) * sec >= 0.04:
            before[1], after[0] = (i + a) * sec, (i + b) * sec
        else:  # (run together: the quietest moment, not so far back that the last word loses its end)
            i = min(max(i, int((before[1] - 0.05) / sec)), j - 1)
            before[1] = after[0] = (i + int(np.argmin(level[i:j]))) * sec
        after[1] = max(after[1], after[0] + 0.05)
    return at


def sounds(clip):
    """[[start, end], ...] of the sounds in a take that silence keeps apart."""
    level = librosa.feature.rms(y=clip, frame_length=480, hop_length=120)[0]
    out = []
    for i in np.flatnonzero(level > level.max() * 0.05):
        if out and (i - out[-1][1]) * 120 < APART * RATE:
            out[-1][1] = i
        else:
            out.append([i, i])
    return [[int(a) * 120, int(b + 1) * 120] for a, b in out if (b - a) * 120 > 0.03 * RATE]


def quietest(level, sec, a, b):
    """The quietest moment between two times (where to cut)."""
    i, j = int(a / sec), max(int(a / sec) + 1, int(b / sec) + 1)
    part = level[i:j]
    if len(part) == 0:
        return (a + b) / 2
    low = np.flatnonzero(part <= part.min() * 1.3 + 1e-5)
    return (i + low[len(low) // 2] + 0.5) * sec


def trim(clip, tight=False):
    """Takes the silence off both ends, with a short fade so nothing clicks."""
    if len(clip) < 200:
        return clip
    level = librosa.feature.rms(y=clip, frame_length=480, hop_length=120)[0]
    on = np.flatnonzero(level > max(level.max() * 0.03, 0.002))
    if len(on) == 0:
        return clip[:0]
    lead, tail = (0.01, 0.02) if tight else (0.03, 0.08)
    a = max(0, int(on[0] * 120 - lead * RATE))
    b = min(len(clip), int(on[-1] * 120 + tail * RATE))
    clip = clip[a:b].copy()
    n = min(len(clip) // 4, int(0.008 * RATE))
    clip[:n] *= np.linspace(0, 1, n)
    clip[-n:] *= np.linspace(1, 0, n)
    return clip


def loudness(voice, key, how):
    """How loud a line should be, by how it's said. The radio has one level."""
    if not voice.startswith(("coalition", "rebels")) or key[0] == "#" or "@G" in key or key in ORDER_REPLIES:
        return LOUD
    if re.search("shout|yell|scream|terrified|laugh|in pain", how):
        return LOUD
    return next(level for word, level in QUIET.items() if word in how)


def even(clip, target=LOUD):
    """One level for every line said the same way, whoever read it."""
    level = librosa.feature.rms(y=clip, frame_length=960, hop_length=240)[0]
    loud = np.sqrt(np.mean(np.square(level[level > level.max() * 0.3]))) if len(level) else 0
    if loud <= 0:
        return clip
    clip = clip * (target / loud)
    peak = np.abs(clip).max()
    return clip * (PEAK / peak) if peak > PEAK else clip


def hurry(clip):
    """A shout with the pauses inside it cut to a breath."""
    hop = 120
    level = librosa.feature.rms(y=clip, frame_length=480, hop_length=hop)[0]
    still = level < level.max() * 0.04
    keep, run = [], 0
    for i, quiet in enumerate(still):
        run = run + 1 if quiet else 0
        # (a pause loses its middle, so what's left of it still starts and ends as it did)
        ahead = 0
        while quiet and i + ahead < len(still) and still[i + ahead]:
            ahead += 1
        half = int(BREATH / 2 * RATE / hop)
        keep.append(not quiet or run <= half or ahead <= half)
    out, start = [], None
    for i, kept in enumerate(keep + [False]):
        if kept and start is None:
            start = i
        elif not kept and start is not None:
            part = clip[start * hop:min(len(clip), i * hop)].copy()
            n = min(len(part) // 4, 60)
            if out and n:
                part[:n] *= np.linspace(0, 1, n)
            if i < len(keep) and n:
                part[-n:] *= np.linspace(1, 0, n)
            out.append(part)
            start = None
    return np.concatenate(out) if out else clip


def whispered(clip):
    """The same words on breath alone: the mouth's shapes kept, the voice taken out of them. (speak.py can't whisper.)"""
    size, hop = 600, 150
    noise = np.random.default_rng(1).normal(size=len(clip) + size)
    window = np.hanning(size)
    out = np.zeros(len(clip) + size)
    clip = np.append(clip[:1], clip[1:] - 0.9 * clip[:-1])  # (a whisper has none of the voice's low end)
    for i in range(0, len(clip) - size, hop):
        frame = clip[i:i + size] * window
        power = np.sqrt(np.mean(frame ** 2))
        if power < 1e-5:
            continue
        breath = lfilter([1.0], librosa.lpc(frame + 1e-6 * noise[:size], order=22), noise[i:i + size]) * window
        out[i:i + size] += breath * power / (np.sqrt(np.mean(breath ** 2)) + 1e-9)
    return out[:len(clip)]


def pushed(clip):
    """A shout as a microphone near it takes it: no booth's low end, the peaks flattened."""
    clip = sosfilt(butter(2, 120, "hp", fs=RATE, output="sos"), clip)
    peak = np.abs(clip).max()
    return np.tanh(clip / peak * PUSH) / np.tanh(PUSH) * peak if peak > 0 else clip


def cut(aligner, path, takes):
    """key -> [[clip or None for a stand-in, ...], fit, seconds, how loud the places it's cut at are (0-1)]"""
    full, _ = librosa.load(path, sr=RATE)
    wave = librosa.resample(full, orig_sr=RATE, target_sr=ALIGN_RATE)
    lines = [pieces(words) for _key, words, _how in takes]
    words = [w for line in lines for got, _ in line for w in got]
    known = path.with_suffix(".json")  # (finding the words is the slow part: once a recording)
    if known.exists():
        at = json.loads(known.read_text())
    else:
        at = aligner.words(wave, words)
        known.write_text(json.dumps(at))
    level = librosa.feature.rms(y=full, frame_length=480, hop_length=120)[0]
    sec = 120 / RATE

    def loud(t):
        i = min(int(t / sec), len(level) - 1)
        return float(level[i] / max(level[max(0, i - 100):i + 100].max(), 1e-5))

    out = {}
    n = 0
    for (key, _words, _how), line in zip(takes, lines):
        clips, fits, each, edges = [], [], [], []
        first = n
        for got, stand_in in line:
            last = n + len(got) - 1
            before = at[n - 1][1] if n else 0.0
            after = at[last + 1][0] if last + 1 < len(at) else len(full) / RATE
            a = quietest(level, sec, before, at[n][0]) if n else 0.0
            b = quietest(level, sec, at[last][1], after) if last + 1 < len(at) else after
            fits += [f for _s, _e, f in at[n:last + 1]]
            each.append(float(np.mean(fits[n - last - 1:])))
            mid = len(line) > 1
            edges.append(max(loud(a) if n else 0.0, loud(b) if last + 1 < len(at) else 0.0))
            clips.append(None if stand_in else trim(full[int(a * RATE):int(b * RATE)], mid))
            n = last + 1
        if key.startswith("#set:"):
            for k, clip, fit, edge in zip(key[5:].split(","), clips, each, edges):
                out[k] = [[clip], fit, len(clip) / RATE, edge]
        out[key] = [clips, float(np.mean(fits)), at[n - 1][1] - at[first][0], max(edges)]
    return out


def main():
    src = Path(sys.argv[1])
    sessions = json.loads((src / "sessions.json").read_text(encoding="utf-8"))
    aligner, listener = None, Listener(src / "heard.json")
    banks, poor = {}, []
    for i, (voice, takes) in enumerate(sessions):
        path = src / ("session_%03d.mp3" % i)
        if not path.exists():
            print("missing", path.name, voice)
            continue
        if aligner is None and not path.with_suffix(".json").exists():
            aligner = Aligner()
        got = cut(aligner, path, takes)
        fits = [g[1] for g in got.values()]
        print("%s %-12s %3d lines, fit %.2f" % (path.name, voice, len(got), np.mean(fits)), flush=True)
        for (key, words, _how) in takes:
            clips, fit, secs, _edge = got[key]
            pace = secs / max(4, len(re.sub("[^A-Za-z]", "", words)))
            odd = pace > 0.35 or pace < 0.02 or any(c is not None and len(c) < 0.05 * RATE for c in clips)
            if fit < FIT and not odd:
                odd = not listener.agrees(path.stem, key, clips, words)
            if odd:
                poor.append([fit, pace, voice, key])
                continue
            bank = banks.setdefault(voice, {})
            if key.startswith("#set:"):
                for k in key[5:].split(","):
                    bank[k] = got[k][0]
                bank[key] = None  # (so a retake of it isn't asked for)
            else:
                bank[key] = clips
    # (a line lost in one session may have been read again in a later one)
    poor = [p for p in poor if p[3] not in banks.get(p[2], {})]
    (src / "poor.json").write_text(json.dumps(sorted({(p[2], p[3]) for p in poor}), ensure_ascii=False), encoding="utf-8")
    for bank in banks.values():
        for key in [k for k in bank if k.startswith("#set:")]:
            del bank[key]
    left = spoken_here(src, banks, listener)
    script = json.loads((src / "script.json").read_text(encoding="utf-8"))
    write(banks, script, carry_over(banks, script))
    print("%d lines left out" % len({(p[2], p[3]) for p in poor}))
    if "--report" in sys.argv:
        for fit, pace, voice, key in sorted(poor):
            print("  %.2f %.3f %s %s" % (fit, pace, voice, key))
        for voice, key, why in left:
            print("  spoken, %s: %s %s" % (why, voice, key))


def spoken_here(src, banks, listener):
    """Puts speak.py's takes in the banks, over any other of the same line, and says which pieces of them it left out."""
    left = []
    for note in sorted((src / "spoken").glob("*/*.take")):
        take = json.loads(note.read_text(encoding="utf-8"))
        voice, key, path = note.parent.name, take["key"], note.with_suffix(".flac")
        if take["fit"] < SAME:
            left.append([voice, key, "poor take"])
            continue
        if "<" not in take["words"] and "|" not in take["words"]:
            clip, _ = librosa.load(path, sr=RATE)
            clip = listener.only(voice, key, trim(clip), take["words"])
            clip = trim(whispered(clip) if "whisper" in take["how"] else clip)
            banks.setdefault(voice, {})[key.removeprefix("#set:")] = [clip]  # (a "#set:" of one is that one)
            continue
        known = path.with_suffix(".json")
        if not known.exists() or known.stat().st_mtime < path.stat().st_mtime:
            at = listener.words(path, pieces(take["words"]))
            if at is None:
                left.append([voice, key, "words not found"])
                continue
            known.write_text(json.dumps(at))
        got = cut(None, path, [[key, take["words"], take["how"]]])
        # (one of a run can be wrong though the run as a whole was heard right)
        run = key.startswith("#set:")
        for k, words in zip(key[5:].split(","), take["words"].split("|")) if run else [(key, take["words"])]:
            if k == "#-":
                continue
            clips, _fit, _secs, edge = got[k]
            if edge > EDGE:
                left.append([voice, k, "cut in a sound"])
            elif not listener.agrees(voice, "%s %.3f" % (k, sum(len(c) for c in clips if c is not None) / RATE), clips, words):
                left.append([voice, k, "not the words"])
            else:
                banks.setdefault(voice, {})[k] = clips
    left = [x for x in left if x[1] not in banks.get(x[0], {})]
    print("%d of the lines spoken here left out" % len(left))
    return left


def carry_over(banks, wanted):
    """Adds to the banks what the game's files have and these don't, and says which (they only need their level set)."""
    done = set()
    if not (OUT / "voices.json").exists():
        return done
    index = json.loads((OUT / "voices.json").read_text(encoding="utf-8"))["voices"]
    for voice, lines in index.items():
        bank = banks.setdefault(voice, {})
        kept = [k for k in lines if k not in bank and k in wanted.get(voice, [])]
        if kept:
            sound, _ = librosa.load(OUT / (voice + ".ogg"), sr=RATE)
            for key in kept:
                bank[key] = [sound[int(p[0] * RATE):int((p[0] + p[1]) * RATE)] if isinstance(p, list) else None
                             for p in lines[key]]
                done.add((voice, key))
            print("%-12s %4d lines kept from before" % (voice, len(kept)))
    return done


def write(banks, script, done):
    """The files the game plays: <voice>.ogg, and voices.json
    {voice: {line: [[start, length] or the kind of part that goes there, ...]}}"""
    OUT.mkdir(parents=True, exist_ok=True)
    index = {}
    before = json.loads((OUT / "voices.json").read_text(encoding="utf-8"))["voices"] if (OUT / "voices.json").exists() else {}
    for voice, lines in sorted(banks.items()):
        if all((voice, key) in done for key in lines) and len(lines) == len(before[voice]):
            index[voice] = before[voice]  # (nothing new: its file isn't packed again, which would wear the sound)
            continue
        sound, t = [], 0
        index[voice] = {}
        for key, clips in sorted(lines.items()):
            tokens = re.findall(r"@[GDN]", key)
            entry = []
            whole = [c for c in clips if c is not None]
            how = script.get(voice, {}).get(key, ["", ""])[1]
            if (voice, key) not in done and len(whole) == 1 and "shout" in how:
                whole = clips = [pushed(hurry(whole[0]))]
            level = even(np.concatenate(whole), loudness(voice, key, how))
            for c in clips:
                if c is None:
                    entry.append(tokens.pop(0))
                    continue
                piece, level = level[:len(c)], level[len(c):]
                pause = np.zeros(int((LOADING if key.startswith("=") else GAP) * RATE))
                entry.append([round(t / RATE, 3), round(len(c) / RATE, 3)])
                sound += [piece, pause]
                t += len(piece) + len(pause)
            index[voice][key] = entry
        wav = OUT / (voice + ".wav")
        soundfile.write(wav, np.concatenate(sound).astype(np.float32), RATE, subtype="PCM_16")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "2",
                        str(wav.with_suffix(".ogg"))], check=True)
        wav.unlink()
        print("%-12s %4d lines %5.1f min %6d KB" % (
            voice, len(lines), t / RATE / 60, wav.with_suffix(".ogg").stat().st_size // 1024))
    (OUT / "voices.json").write_text(json.dumps({"speakers": SPEAKERS, "voices": index}, ensure_ascii=False, separators=(",", ":"), sort_keys=True) + "\n",
                                     encoding="utf-8")


if __name__ == "__main__":
    main()
