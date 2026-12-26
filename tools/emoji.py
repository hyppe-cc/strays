#!/usr/bin/env python3
"""Writes bridge/strays_emoji_data.h: every emoji with its names and search words in English and Spanish.

Run it only to take a newer Unicode version. It downloads Unicode's emoji-test.txt and the CLDR annotations:
    python3 tools/emoji.py
Or point it at a folder that has emoji-test.txt, en.json, en-derived.json, es.json and es-derived.json:
    python3 tools/emoji.py FOLDER
"""
import json, pathlib, re, sys, unicodedata, urllib.request

EMOJI, CLDR = "16.0", "46.0.0"
BASE = f"https://raw.githubusercontent.com/unicode-org/cldr-json/{CLDR}/cldr-json"
URLS = {"emoji-test.txt": f"https://www.unicode.org/Public/emoji/{EMOJI}/emoji-test.txt"}
for lang in ("en", "es"):
    URLS[f"{lang}.json"] = f"{BASE}/cldr-annotations-full/annotations/{lang}/annotations.json"
    URLS[f"{lang}-derived.json"] = f"{BASE}/cldr-annotations-derived-full/annotationsDerived/{lang}/annotations.json"
GROUPS = ["Smileys & Emotion", "People & Body", "Animals & Nature", "Food & Drink", "Travel & Places", "Activities", "Objects", "Symbols", "Flags"]


def text(name):
    if len(sys.argv) > 1:
        return (pathlib.Path(sys.argv[1]) / name).read_text("utf-8")
    with urllib.request.urlopen(URLS[name]) as r:
        return r.read().decode("utf-8")


def plain(s):
    """The way the picker compares: small letters without accents."""
    return "".join(c for c in unicodedata.normalize("NFD", s.lower()) if not unicodedata.combining(c))


words = {}
for lang in ("en", "es"):
    words[lang] = {}
    for name, key in ((f"{lang}.json", "annotations"), (f"{lang}-derived.json", "annotationsDerived")):
        words[lang].update(json.loads(text(name))[key]["annotations"])

rows, group = [], None
for line in text("emoji-test.txt").splitlines():
    if line.startswith("# group: "):
        group = line[9:]
    found = re.match(r"([0-9A-F ]+?)\s*; fully-qualified\s*# \S+ E[\d.]+ (.*)", line)
    if not found or group not in GROUPS:
        continue
    points = [int(p, 16) for p in found[1].split()]
    if any(0x1F3FB <= p <= 0x1F3FF for p in points):
        continue  # one of each, without the skin tones
    face = "".join(map(chr, points))
    names, every = [], []
    for lang in ("en", "es"):
        note = words[lang].get(face) or words[lang].get(face.replace("\ufe0f", "")) or {}
        names.append(note.get("tts", [found[2]])[0])
        every += [names[-1]] + note.get("default", [])
    said = dict.fromkeys(w for phrase in every for w in re.split(r"[^\w]+", plain(phrase)) if w)
    rows.append((face, GROUPS.index(group), names[0], names[1], " ".join(said)))


def c(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


out = pathlib.Path(__file__).parent.parent / "bridge/strays_emoji_data.h"
with out.open("w", encoding="utf-8") as f:
    f.write(f"// Made by tools/emoji.py from Unicode Emoji {EMOJI} and CLDR {CLDR}. Do not edit. Licence: see assets/CREDITS.md.\n#pragma once\n#include <stdint.h>\n\n")
    f.write("// `group` is the place in: " + ", ".join(GROUPS) + ".\n")
    f.write("static const struct { const char *face; uint8_t group; const char *en, *es, *words; } STRAYS_EMOJI[] = {\n")
    for face, at, en, es, said in rows:
        f.write(f"    {{{c(face)}, {at}, {c(en)}, {c(es)}, {c(said)}}},\n")
    f.write("};\n")
print(len(rows), "emoji,", out.stat().st_size, "bytes")
