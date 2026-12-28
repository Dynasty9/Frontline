#!/usr/bin/env python3
"""The script for the game's voices: who reads what, and how.

Collects every line the game can say (the scripts' tables, the lines written at
their call sites, the radio traffic of the missions, the briefings), casts each
to one or more of the voices, and writes recording sessions for those the game
has no recording of yet: JSON files of generation requests, and one of what each
session should contain, which cut.py uses to find and cut the lines.

    godot --headless --path . -s tools/voices/dump_lines.gd -- build/voices/tables.json
    python tools/voices/lines.py build/voices
    python tools/voices/lines.py build/voices --all     # every line, for a new cast
    python tools/voices/lines.py build/voices --again   # retakes of what cut.py left out
    python tools/voices/lines.py build/voices --redo rebels_2,rebels_4   # the usual shouts afresh
"""
import glob
import json
import re
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

# --- the cast ---------------------------------------------------------------------

## (a "strong" accent alone comes out as General American)
RUSSIAN = "[thick Russian accent, native Russian speaker]"
ARABIC = "[thick Arabic accent, native Arabic speaker]"
## voice -> [the preset's id, how it speaks throughout]
CAST = {
    "coalition_1": ["573e5163-59b3-4926-aab1-951ef2985f81", ""],
    "coalition_2": ["f1373f24-3b96-433f-9a68-e595810ef608", ""],
    "coalition_3": ["6f98d3dd-324f-4845-8c28-c1d1647a06cd", ""],
    "coalition_4": ["27c04473-84a9-4b60-a41f-c8e8458bd4f1", ""],
    "rebels_1": ["7c2133e5-68ab-511f-9aed-9a67664382b1", RUSSIAN],
    "rebels_2": ["43173c95-3ec8-446a-a162-6504332c578b", ARABIC],
    "rebels_3": ["04e867c7-9e41-5cff-80d3-5284e74d7bd1", RUSSIAN],
    "rebels_4": ["95429266-c0ac-4137-a209-63b8812b0f23", ARABIC],
    # the voices on the radio, by who's talking
    "overlord": ["6705e465-7b52-5915-a1d8-b1222885e01d", "[calm, firm]"],
    "mercer": ["d603a8cd-3fe1-55e0-9245-617a2589131e", "[British accent]"],
    "watchman": ["ed69c516-92d2-4b30-a967-617737a342e5", ARABIC],
    "cell_leader": ["ca12fd00-218c-5198-b10c-7d36e768c12c", RUSSIAN],
    "kilo": ["3c9d6053-6334-592c-8997-4e325286af3f", ""],
    "scout": ["3c7d32be-0182-5c5e-aa6a-663409bfbb26", ""],
    "lancer": ["ceee41dc-0ee8-59a7-b3e8-2744116fcb5e", ""],
    "assault": ["d8061b90-ff25-5882-8384-7a6a28806f30", ""],
}
ARMIES = ["coalition", "rebels"]
VOICES_EACH = 4
SPEAKERS = {
    "Overlord": "overlord", "Mercer": "mercer", "Watchman": "watchman", "Cell leader": "cell_leader",
    "Lookout": "rebels_4", "Kilo": "kilo", "Scout": "scout", "Lancer 6": "lancer", "Assault team": "assault",
    "2nd Platoon": "assault",
}

# --- how a line sounds ------------------------------------------------------------

DELIVERY = {
    "DAZED": "[dazed, groaning]", "DOWNED": "[screaming in pain]", "HIT": "[in pain, shouting]",
    "SURRENDER": "[terrified, pleading]", "AMBUSH": "[whispering]", "SNIPE": "[quietly, calm]",
    "SPOTTER_CALL": "[whispering]", "COOK": "[tense]", "STRAY": "[exhausted]", "LAUGHS": "[laughing]",
}
## What the reader is told for each. Plain "[shouting]" is an actor projecting in a booth, not a man under fire.
DIRECTION = {
    "[shouting]": "[yelling over gunfire, hoarse, out of breath, fast]",
    "[in pain, shouting]": "[just been shot, yelling through clenched teeth]",
    "[screaming in pain]": "[badly wounded, screaming, voice breaking]",
    "[terrified, pleading]": "[terrified, voice shaking]",
    "": "[flat, tired, matter-of-fact]",
}
MOMENTS = ["HIT", "DOWNED", "PINNED", "STACK", "KICK", "FRAG_IN", "ENTER", "FOLLOW", "CLEAR", "RELOAD", "FRAG",
           "GRENADE", "INCOMING", "MAN_DOWN", "RESCUE", "SURRENDER", "LOW_AMMO", "KILL", "FIRST_KILL", "BUDDY",
           "HEALED", "BORED", "ROUT"]
## Heard all the time: read by every voice of the army. The rest of the usual
## shouts have two voices, and one man's own lines one.
ALL_VOICES = {"MOVE", "ENGAGE", "HOLD", "ORDER_ACK", "ADVANCE", "RELOAD", "CLEAR"}
OFTEN = {"HIT", "DOWNED", "PINNED", "INCOMING", "GRENADE", "MAN_DOWN", "FRAG", "COVERING", "SUPPRESS"}

# Words a listener wouldn't expect, and writes down as others.
HINT = "Soldiers shouting: mag, frag, medic, R P G, mortars, incoming, wilco, advance, fob, B T R."

ONES = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
        "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
TENS = {2: "twenty", 3: "thirty", 4: "forty", 5: "fifty", 6: "sixty", 7: "seventy", 8: "eighty", 9: "ninety"}
NATO = ["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel"]
DIRECTIONS = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
RANGES = list(range(25, 251, 25))
SPELT = {"AT": "A T", "RPG": "R P G", "RPGs": "R P Gs", "BTR": "B T R", "BTRs": "B T Rs", "FPV": "F P V",
         "FPVs": "F P Vs", "IED": "I E D", "HE": "H E", "QRF": "Q R F", "IFV": "I F V", "IFVs": "I F Vs",
         "AA": "double A", "ND": "N D", "mm": "millimetre", "FOB": "fob", "A-10": "A ten", "MEDIC": "Medic",
         "DOC": "Doc", "GRENADE": "Grenade", "INCOMING": "Incoming", "MOVE": "Move", "HUH": "Huh", "RUN": "Run",
         "NO": "No"}


def number(n):
    if n < 20:
        return ONES[n]
    if n < 100:
        return TENS[n // 10] + (" " + ONES[n % 10] if n % 10 else "")
    rest = n % 100
    return ONES[n // 100] + " hundred" + (" " + number(rest) if rest else "")


def plain(text):
    """Letters alone, numbers in words."""
    text = re.sub(r"(\d),?000\b", lambda m: number(int(m.group(1))) + " thousand", text)
    text = re.sub(r"\d+", lambda m: number(int(m.group(0))) if len(m.group(0)) < 4 else " ", text)
    return "".join(re.findall("[a-z]", text.lower()))


def spoken(text):
    """The words as they're read out: abbreviations spelt, numbers in words."""
    text = text.replace("A-10", "A ten").replace("155", "one five five")
    text = re.sub(r"[A-Za-z]+", lambda m: SPELT.get(m.group(0), m.group(0)), text)
    text = re.sub(r"\d+", lambda m: number(int(m.group(0))), text)
    return text.replace(" - ", ", ").replace("- ", "... ").replace("Wh... who", "Wh... who")


def delivery(moment, text):
    if moment in DELIVERY:
        return DELIVERY[moment]
    return "[shouting]" if text.rstrip().endswith("!") else ""


# --- collecting --------------------------------------------------------------------

class Script:
    """Everything to record: voice -> {what it's for: [words read, delivery]}."""

    def __init__(self):
        self.takes = {v: {} for v in CAST}
        self.skipped = []

    def read(self, voice, key, words, how=""):
        self.takes[voice].setdefault(key, [words, how])

    def bark(self, army, moment, text, readers):
        text = str(text)
        if "{" in text or "%" in text or "*" in text or not re.search(r"[A-Za-z]", text):
            if re.search(r"[A-Za-z]", text):
                self.skipped.append(text)
            return
        first = zlib.crc32(text.encode()) % VOICES_EACH
        for i in range(readers):
            voice = "%s_%d" % (ARMIES[army], (first + i * (VOICES_EACH // readers)) % VOICES_EACH + 1)
            self.read(voice, text, spoken(text), delivery(moment, text))


def leaves(x):
    if isinstance(x, list):
        for y in x:
            yield from leaves(y)
    elif isinstance(x, str) and not x.startswith("!"):
        yield x


def tables(script, consts):
    for moment, lines in consts["soldiers/barks"].items():
        readers = VOICES_EACH if moment in ALL_VOICES else 2
        by_side = isinstance(lines[0], list)
        for army in (0, 1):
            for text in lines[army] if by_side else lines:
                script.bark(army, moment, text, readers)
    p = consts["soldiers/personality"]
    for army in (0, 1):
        for i, tempers in enumerate(p["LINES"]):
            for text in leaves(tempers):
                script.bark(army, MOMENTS[i] if i < len(MOMENTS) else "", text, 1)
        for i, sides in enumerate(p["BG_LINES"]):
            for text in leaves(sides[army]) if sides else []:
                script.bark(army, MOMENTS[i] if i < len(MOMENTS) else "", text, 1)
        for table in ["ND_LINES", "ND_REBUKES", "QUARRY_REBUKES", "QUARRY_LINES", "HARDEN_LINES", "BREAK_LINES",
                      "HESITATE_LINES", "MOURN_LINES", "MERCY_LINES", "MERCY_THANKS", "MEMORY_TALK"]:
            for text in leaves(p[table]):
                script.bark(army, table, text, 1)
        for text in consts["soldiers/veterancy"]["RANK_UP_LINES"][army]:
            script.bark(army, "", text, 1)
        for text in list(leaves(consts["soldiers/soldier_downtime"]["BANTER"][army])) \
                + list(leaves(consts["soldiers/soldier_downtime"]["BORED"][army])) \
                + list(leaves(consts["soldiers/soldier_downtime"]["FEED_LINES"])) \
                + list(leaves(consts["map/pet"]["ADOPT_LINES"])):
            script.bark(army, "", text, 1)


def calls(source, name):
    """The arguments of each call of `name` in the source, brackets matched."""
    for m in re.finditer(r"(?<!\w)(?<!func )" + name + r"\(", source):
        depth, quoted, i = 1, False, m.end()
        while depth and i < len(source):
            c = source[i]
            if quoted:
                if c == "\\":
                    i += 1
                elif c == '"':
                    quoted = False
            elif c == '"':
                quoted = True
            elif c in "([{":
                depth += 1
            elif c in ")]}":
                depth -= 1
            i += 1
        yield source[m.end():i - 1]


## Where a man speaks through a helper of the script's own (elsewhere _say is the XO or a menu).
SPEAKING = ["soldiers/", "ai/attack_plan", "ai/ambush_plan"]
LITERAL = re.compile(r'"((?:[^"\\]|\\.)*)"')


def call_sites(script):
    for path in sorted(glob.glob(str(ROOT / "scripts/game/**/*.gd"), recursive=True)):
        source = Path(path).read_text(encoding="utf-8")
        own = any("scripts/game/" + part in Path(path).as_posix() for part in SPEAKING)
        for args in calls(source, "_?say(?:_as)?" if own else "say"):
            # ([...] if q.team == 0 else [...]: each army has its own)
            by_army = re.split(r"\] if \w+\.team == 0 else \[", args)
            both = [(text, (0, 1) if len(by_army) == 1 else (i,)) for i, part in enumerate(by_army)
                    for text in LITERAL.findall(part)]
            for text, armies in both:
                if len(text) < 3 or text in ("smoke", "illum", "{n}"):
                    continue
                for army in armies:
                    if text.startswith("Fire mission, %s"):
                        for kind in ("HE", "smoke", "illum"):
                            script.bark(army, "", text.replace("%s", kind), 1)
                    elif re.search("we go %s!|flank %s!|round the %s!|, %s flank", text) and text.count("%s") == 1:
                        for side in ("left", "right"):
                            script.bark(army, "", text.replace("%s", side), 2)
                    else:
                        script.bark(army, "", text, 2)


ORDER_REPLIES = [
    "Moving to @G, out.", "Bounding to @G, out.", "Assaulting @G. Moving now.", "Digging in at @G.",
    "Setting the ambush at @G.", "Falling back, out.", "Engaging, out.", "On our way to build at @G.",
    "Into the tunnels.", "Holding here.", "Inbound to @G.", "Under way to @G.", "Attack run on @G.",
    "Closing on @G, guns free.", "Advancing on @G, guns free.", "Holding over @G.", "On station at @G.",
    "Taking up position at @G.", "Returning to base.", "Pulling back, out.", "Target. Engaging.", "Halted.",
    "Fire mission @G, shot, over.",
]
CONTACT_CALLS = [
    "Contact! @D, @N metres!", "Contact @D! @N metres, return fire!", "Enemy @D, @N metres! Get down!",
    "Contact @D! @N out!", "Shots from the @D, @N metres!", "@D! @N metres! Return fire!",
    "Taking fire, @D, @N metres!", "Enemy, @D side, about @N!",
]
## What stands in for a part that changes while a sentence is recorded; the
## game puts the voice's own recording of the real one there.
SAMPLE = {"@G": "Delta eight", "@D": "south", "@N": "one hundred"}


def parts(script, voice, text, how=""):
    words = text
    for token, sample in SAMPLE.items():
        words = words.replace(token, "<%s>" % sample)
    script.read(voice, text, spoken(words), how)


def grid(script, voice, how=""):
    """The grid's letters and numbers, read as squares ("Alpha one. Bravo two.")
    so each sounds as it does in one. "#set:" is one take holding several."""
    keys, words = [], []
    for i, name in enumerate(NATO):
        keys += ["#G" + "ABCDEFGH"[i], "#G%d" % (i + 1)]
        words += [name, ONES[i + 1] + "."]
    script.read(voice, "#set:" + ",".join(keys), "|".join(words), how)


def orders(script, moves):
    for army in (0, 1):
        for i in range(VOICES_EACH):
            voice = "%s_%d" % (ARMIES[army], i + 1)
            for text in ORDER_REPLIES + [m.replace("%s", "@G") for m in moves]:
                parts(script, voice, text)
            grid(script, voice)
        # (contact calls are shouted, so they have shouted numbers of their own)
        for i in range(VOICES_EACH):
            voice = "%s_%d" % (ARMIES[army], i + 1)
            for text in CONTACT_CALLS:
                parts(script, voice, text, "[shouting]")
            for d in DIRECTIONS:
                script.read(voice, "#D" + d, d + "!", "[shouting]")
            for n in RANGES:
                script.read(voice, "#N%d" % n, number(n) + "!", "[shouting]")


# --- the radio and the briefings ---------------------------------------------------

def radio(script):
    needs_grid = set()
    for path in sorted((ROOT / "scripts/game/missions").glob("*_mission.gd")):
        for args in calls(path.read_text(encoding="utf-8"), "radio"):
            for text in LITERAL.findall(args):
                who, _, words = text.partition(": ")
                if who not in SPEAKERS:
                    continue
                if "second.callsign" in args and "%s" in words:
                    script.skipped.append(text)
                    continue
                voice = SPEAKERS[who]
                words = words.replace("%s", "@G")
                if "@G" in words:
                    needs_grid.add(voice)
                parts(script, voice, words)
    for voice in sorted(needs_grid):
        grid(script, voice)


## Holdout's lines that only the other side's HQ says.
NOT_HIS = {
    "overlord": "Humvee|Juggernaut|Hydra|Steel Rain|[Bb]rothers|we hold|An outpost lost|A truck left|Artillery on|Jet on",
    "watchman": "Hammer|the Ox|Grinder|Iron Column|Bastion|you hold|Supply drop|Mortars!|Rocket launch|Lose an outpost",
}


def holdout(script):
    source = (ROOT / "scripts/game/missions/holdout.gd").read_text(encoding="utf-8")
    lanes = ["West", "Centre", "East"]
    places = {"overlord": ["Outpost Kestrel", "Outpost Anvil", "Outpost Harrow", "Bastion"],
              "watchman": ["Outpost Olive", "Outpost Cistern", "Outpost Saltpan", "Redoubt"]}
    said = set(re.findall(r'"radio": "([^"]+)"', source))
    for args in calls(source, "_say"):
        said.update(t for t in LITERAL.findall(args) if " " in t)
    said = {t for t in said if t not in ("Outpost %s is ours again.",)}
    for voice, spots in places.items():
        for text in sorted(t for t in said if not re.search(NOT_HIS[voice], t)):
            if text.startswith("Wave %d moving"):
                where = lanes + [a + " and " + b for a in lanes for b in lanes if a != b] + ["all three"]
                for lane in where:
                    many = "s" if " " in lane else ""
                    parts(script, voice, "Wave @N moving. Contact on %s lane%s." % (lane, many))
            elif "%d" in text:
                parts(script, voice, text.replace("%d", "@N"))
            elif "%s lane" in text:
                for lane in lanes:
                    parts(script, voice, text.replace("%s", lane))
            elif "%s" in text:
                for spot in spots:
                    parts(script, voice, text.replace("%s", spot))
            else:
                parts(script, voice, text)
        for spot in spots[:3]:
            parts(script, voice, "%s is ours again." % spot)
        for n in list(range(1, 21)) + [50]:
            script.read(voice, "#N%d" % n, number(n) + ".")


def briefings(script):
    source = (ROOT / "scripts/game/missions/mission_list.gd").read_text(encoding="utf-8")
    for m in re.finditer(r'\{"key": "(\w+)".*?"side": (\d).*?"brief": "([^"]*)"', source, re.S):
        key, side, brief = m.groups()
        if brief:
            voice = "mercer" if key == "tutorial" else ("watchman" if side == "1" else "overlord")
            script.read(voice, "=" + key, spoken(brief))


# --- the sessions ------------------------------------------------------------------

BATCH = 6  # sessions sent off together (eight can be made at once)


def sessions(script, most=1500):
    """Lines of one voice and one delivery together, a few dozen at a time."""
    out = []
    for voice, takes in script.takes.items():
        ordered = sorted(takes.items(), key=lambda t: t[1][1])
        size, now = 0, []
        for key, (words, how) in ordered:
            if now and size + len(words) > most:
                out.append([voice, now])
                size, now = 0, []
            now.append([key, words, how])
            size += len(words)
        if now:
            out.append([voice, now])
    return out


def request(index, voice, takes):
    """One long turn: a direction holds until the next, so it's given (and paid for) once."""
    preset, manner = CAST[voice]
    text, told = manner, None
    for _key, words, how in takes:
        if how != told:
            text += " " + (DIRECTION.get(how, how) if voice.startswith(tuple(ARMIES)) else how)
            told = how
        text += "\n" + words.replace("<", "").replace(">", "").replace("|", " ")
    turn = {"text": text.strip(), "voice_type": "preset", "voice_id": preset}
    return {"index": index, "params": {"model": "elevenlabs_v4", "prompt": "session %d" % index, "stability": 0,
                                       "dialogue": [turn]}}


def write_requests(out, made, start):
    requests = [request(i, voice, takes) for i, (voice, takes) in enumerate(made)][start:]
    for i in range(0, len(requests), BATCH):
        batch = json.dumps({"requests": requests[i:i + BATCH]})
        (out / ("requests_%03d.json" % (start + i))).write_text(batch, encoding="utf-8")
    return requests


def again(out):
    """More sessions, for the lines cut.py couldn't use (poor.json)."""
    made = json.loads((out / "sessions.json").read_text(encoding="utf-8"))
    poor = {tuple(x) for x in json.loads((out / "poor.json").read_text(encoding="utf-8"))}
    script = Script()
    for voice, takes in made:
        for key, words, how in takes:
            if (voice, key) in poor:
                script.read(voice, key, words, how)
    start = len(made)
    made += sessions(script)
    (out / "sessions.json").write_text(json.dumps(made, ensure_ascii=False), encoding="utf-8")
    write_requests(out, made, start)
    print("%d lines again, in sessions %d to %d" % (len(poor), start, len(made) - 1))


def redo(out, voices):
    """Better takes of what these voices shout (cut.py uses the newest of a line)."""
    consts = json.loads((out / "tables.json").read_text(encoding="utf-8"))
    made = json.loads((out / "sessions.json").read_text(encoding="utf-8"))
    script = Script()
    tables(script, consts)
    often = {t for moment in ALL_VOICES | OFTEN for t in leaves(consts["soldiers/barks"][moment])}
    for voice, takes in script.takes.items():
        script.takes[voice] = {k: t for k, t in takes.items() if voice in voices and k in often}
    start = len(made)
    made += sessions(script)
    (out / "sessions.json").write_text(json.dumps(made, ensure_ascii=False), encoding="utf-8")
    requests = write_requests(out, made, start)
    chars = sum(len(t["text"]) for r in requests for t in r["params"]["dialogue"])
    print("sessions %d to %d, %d characters" % (start, len(made) - 1, chars))


def parts_of(key):
    """The recordings a take holds: itself, or each of a "#set:"."""
    return key[5:].split(",") if key.startswith("#set:") else [key]


def without_recorded(script, out):
    """Drops what the game has or a session holds already. Returns those sessions."""
    index = ROOT / "assets/audio/voice/voices.json"
    had = json.loads(index.read_text(encoding="utf-8"))["voices"] if index.exists() else {}
    made = json.loads((out / "sessions.json").read_text(encoding="utf-8")) if (out / "sessions.json").exists() else []
    asked = {(voice, k) for voice, takes in made for key, _words, _how in takes for k in parts_of(key)}
    for voice, takes in script.takes.items():
        for key in list(takes):
            if all(k in had.get(voice, {}) or (voice, k) in asked for k in parts_of(key)):
                del takes[key]
    return made


def main():
    out = Path(sys.argv[1])
    if "--again" in sys.argv:
        again(out)
        return
    if "--redo" in sys.argv:
        redo(out, sys.argv[sys.argv.index("--redo") + 1].split(","))
        return
    consts = json.loads((out / "tables.json").read_text(encoding="utf-8"))
    script = Script()
    orders(script, consts["soldiers/barks"]["MOVE_TO"])
    tables(script, consts)
    call_sites(script)
    radio(script)
    holdout(script)
    briefings(script)
    wanted = {voice: {k: take for key, take in sorted(takes.items()) for k in [key, *parts_of(key)]}
              for voice, takes in script.takes.items()}
    (out / "script.json").write_text(json.dumps(wanted, ensure_ascii=False), encoding="utf-8")
    made = []
    if "--all" not in sys.argv:
        made = without_recorded(script, out)
    start = len(made)
    made += sessions(script)
    (out / "sessions.json").write_text(json.dumps(made, ensure_ascii=False), encoding="utf-8")
    requests = write_requests(out, made, start)
    lines = sum(len(t) for t in script.takes.values())
    chars = sum(len(t["text"]) for r in requests for t in r["params"]["dialogue"])
    print("%d takes in sessions %d to %d, %d characters, %d lines left as text" % (
        lines, start, len(made) - 1, chars, len(set(script.skipped))))
    for voice, takes in script.takes.items():
        print("  %-12s %4d" % (voice, len(takes)))


if __name__ == "__main__":
    main()
