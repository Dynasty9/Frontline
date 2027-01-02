#!/usr/bin/env python3
"""Records a soldier's shouts and the radio, with a voice model that runs on this machine.

    python tools/voices/speak.py build/voices                          # every line read here there's no take of yet
    python tools/voices/speak.py build/voices --part 0/2
    python tools/voices/speak.py build/voices --often                  # only the lines heard all the time

Chatterbox (MIT, https://github.com/resemble-ai/chatterbox) reads each line the
way the reference recording of the voice does (tools/voices/refs/: computer-made
too, nobody real): breathless, under fire. A listener
(Whisper) writes down what it hears, and a take with wrong words is read again.
Takes go to build/voices/spoken/<voice>/, where cut.py finds them.
Needs chatterbox-tts, faster-whisper, librosa and soundfile.
"""
import argparse
import difflib
import json
import re
import sys
import time
import zlib
from pathlib import Path

import librosa
import numpy as np
import soundfile
import torch
from chatterbox.tts import ChatterboxTTS
from faster_whisper import WhisperModel

sys.path.insert(0, str(Path(__file__).resolve().parent))
from lines import ALL_VOICES, HINT, OFTEN, leaves, parts_of, plain  # noqa: E402

REFS = Path(__file__).resolve().parent / "refs"
TRIES = 4
SHORT = 28  # letters: shouts up to this long are read RUN at a time
RUN = 4
SAME = 0.8  # how alike (0-1) the words heard and the words written must be
## The voices whose shouts are read here. (The others' came out worse than the actors' they'd replace.)
## (Only his shouts: talk read after a reference that shouts is shrill, and a cry of pain one long shriek.)
READ_HERE = ["rebels_3"]
## The voices on the radio read here: all they say but the numbers and squares, which there are good takes of.
RADIO_HERE = ["overlord", "watchman", "mercer", "lancer", "cell_leader"]
LONG = 180  # letters: the model loses its way in more than this at once, so a briefing is read a few sentences at a time
PAUSE = 0.3  # s between those
## how a line's said -> [how much feeling, how closely it keeps to the reference's pace]
FEELING = {"[shouting]": [0.8, 0.3], "radio": [1.1, 0.3], "briefing": [0.8, 0.35]}


class Reader:
    def __init__(self, device):
        self.model = ChatterboxTTS.from_pretrained(device)
        self.listener = WhisperModel("small.en", compute_type="int8")
        self.voice = ""

    def be(self, voice):
        """Takes on a voice: the sound and the manner of its reference."""
        if voice == self.voice:
            return
        self.voice = voice
        self.model.prepare_conditionals(str(REFS / (voice + ".flac")))

    def heard(self, wave):
        wave = librosa.resample(np.pad(wave, 6000), orig_sr=self.model.sr, target_sr=16000)
        parts, _ = self.listener.transcribe(wave, beam_size=3, initial_prompt=HINT, condition_on_previous_text=False)
        return " ".join(p.text for p in parts)

    def read(self, voice, words, how):
        """The best of a few takes of a line, and how well its words fit (0-1)."""
        self.be(voice)
        waves, fits = [], []
        for part in parts_read(re.sub("[<>]", "", words)):
            wave, fit = self.read_part(part, how)
            waves += [librosa.effects.trim(wave, top_db=40)[0], np.zeros(int(PAUSE * self.model.sr), dtype=np.float32)]
            fits.append(fit)
        return np.concatenate(waves[:-1]), min(fits)

    def read_part(self, words, how):
        feeling, pace = FEELING[how]
        best, fit = None, -1.0
        good = 0.9 if "|" in words else SAME  # (one word wrong in a run of them shows less)
        words = words.replace("|", " ")
        for i in range(TRIES):
            torch.manual_seed(zlib.crc32(words.encode()) + i)
            wave = self.model.generate(words, exaggeration=feeling, cfg_weight=pace)[0].numpy()
            took = len(librosa.effects.trim(wave, top_db=35)[0]) / self.model.sr
            got = difflib.SequenceMatcher(None, plain(self.heard(wave)), plain(words)).ratio()
            if took > 1.2 + 0.13 * len(words):  # (it rambled on after the line, or stalled in it)
                got -= 0.3
            if got > fit:
                best, fit = wave, got
            if fit >= good:
                break
        return best, fit


def parts_read(words):
    """A long text a few sentences at a time."""
    out = [""]
    for sentence in re.split(r"(?<=[.!?])\s+", words):
        if out[-1] and len(out[-1]) + len(sentence) > LONG:
            out.append("")
        out[-1] = (out[-1] + " " + sentence).strip()
    return out


def wanted(src, voices, often):
    """[voice, line, words, how], the ones heard most first (and the parts of a sentence that go with them)."""
    script = json.loads((src / "script.json").read_text(encoding="utf-8"))
    barks = json.loads((src / "tables.json").read_text(encoding="utf-8"))["soldiers/barks"]
    usual = {t for moment in ALL_VOICES for t in leaves(barks[moment])}
    common = {t for moment in OFTEN for t in leaves(barks[moment])}
    out = []
    for voice, takes in script.items():
        for key, (words, how) in takes.items():
            if voice not in voices or "|" in words and key[:5] != "#set:":  # (a square's parts are read together)
                continue
            if voice in RADIO_HERE:
                if key[0] == "#":
                    continue
                how = "briefing" if key[0] == "=" else "radio"
            elif how != "[shouting]":
                continue
            rank = 0 if key in usual or key[0] == "#" or "@" in key else 1 if key in common else 2
            if rank < 2 or not often:
                out.append([rank, voice, key, words, how])
    return [line[1:] for line in sorted(together(out, recorded(src)))]


def recorded(src):
    """(voice, line) of every good take there is."""
    done = set()
    for note in (src / "spoken").glob("*/*.take"):
        take = json.loads(note.read_text(encoding="utf-8"))
        if take["fit"] >= SAME:
            done.update((note.parent.name, k) for k in parts_of(take["key"]))
    return done


def together(lines, done):
    """The lines still to read, the short shouts a few in a breath: a word alone often comes out as
    another, and in a run each is called as a man does who has more to say. cut.py takes them apart."""
    out, runs = [], {}
    for line in lines:
        rank, voice, key, words, how = line
        if all((voice, k) in done for k in parts_of(key)):
            continue
        if how != "[shouting]" or len(words) > SHORT or re.search("[,|<]", key + words):
            out.append(line)
        else:
            runs.setdefault((-1 if key[0] == "#" else rank, voice, how), []).append((key, words))
    for (rank, voice, how), short in runs.items():
        for i in range(0, len(short), RUN):
            keys, words = zip(*([("#-", "Contact!")] if how == "[shouting]" else []) + short[i:i + RUN])
            out.append([rank, voice, "#set:" + ",".join(keys), "|".join(words), how])
    return out


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("src", type=Path)
    ask.add_argument("--voices", default=",".join(READ_HERE + RADIO_HERE))
    ask.add_argument("--often", action="store_true")
    ask.add_argument("--part", default="0/1", help="which share of the lines, to run several side by side")
    ask.add_argument("--device", default="cpu")
    ask.add_argument("--threads", type=int, default=4)
    ask.add_argument("--lines", default="", help="just these, separated by |")
    asked = ask.parse_args()
    torch.set_num_threads(asked.threads)
    part, parts = map(int, asked.part.split("/"))
    todo = wanted(asked.src, asked.voices.split(","), asked.often)
    if asked.lines:
        todo = [t for t in todo if t[1] in asked.lines.split("|")]
    todo = todo[part::parts]
    reader = Reader(asked.device)
    start, bad = time.time(), 0
    for i, (voice, key, words, how) in enumerate(todo):
        name = "%s-%08x" % (re.sub("[^a-z]+", "-", key.lower())[:40].strip("-"), zlib.crc32(key.encode()))
        path = asked.src / "spoken" / voice / (name + ".flac")
        if path.exists():
            continue
        wave, fit = reader.read(voice, words, how)
        path.parent.mkdir(parents=True, exist_ok=True)
        soundfile.write(path, wave, reader.model.sr)
        path.with_suffix(".take").write_text(json.dumps({"key": key, "words": words, "how": how, "fit": round(fit, 2)}),
                                             encoding="utf-8")
        bad += fit < SAME
        print("%d/%d %s %.2f %s (%.0f s, %d poor)" % (i + 1, len(todo), voice, fit, key, time.time() - start, bad),
              flush=True)


if __name__ == "__main__":
    main()
