#!/usr/bin/env python3
"""Expand seed_items.csv into training variants.

Writes:
  expanded.csv         full set  (text,category,base) — used to train the shipped model
  expanded_train.csv   85% of bases (grouped split)
  expanded_val.csv     15% of bases
  receipt_eval_decoded.csv  receipt_eval.csv after the app's decoding (text,category)

Stdlib only. Deterministic: fixed random seed so re-runs are stable.

The `base` column is the original seed item. The split is *grouped* by base so
variants of one item never straddle train/val.

Receipt-style variants
----------------------
Point-of-sale terminals cap item names at roughly 15-24 characters, so real
receipts shorten them: vowels dropped after the first letter ("SFGRD"), words
truncated ("NESC"), words glued in CamelCase ("JnJDwbryBlbryChsCk") and sizes
appended ("450g"). `pos_variants` reproduces those patterns, using the same
abbreviation table the app decodes with (receipt_abbreviations.csv).

The app never shows the classifier the raw receipt string: the parser first
decodes it (RegexReceiptParser.expandShortcuts / splitConcatenated) and then
normalizes it (ItemKey.normalize). `decode` mirrors that pipeline, so the model
trains on exactly the text it will be asked about at runtime — including the
abbreviations the table does not know, which survive decoding as-is.
"""
import csv
import hashlib
import os
import random
import re
import sys

SEED = 20261013
VAL_PERMILLE = 150
POS_VARIANTS = int(os.environ.get("POS_VARIANTS", "6"))
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ABBREV_CSV = os.path.join(ROOT, "MoneyLens", "Resources", "receipt_abbreviations.csv")

SIZE_RE = re.compile(r"\d+\s*(?:pcs|pc|kg|ml|oz|l|g)(?![a-z])")
LETTER_RUN = re.compile(r"[^\W\d_]+", re.UNICODE)  # runs of unicode letters
VOWELS = set("aeiou")


def normalize(text):
    """Mirror ItemKey.normalize."""
    lowered = SIZE_RE.sub(" ", text.lower())
    return " ".join(LETTER_RUN.findall(lowered))


# --- abbreviation table (shared with the app) -------------------------------

def load_abbreviations():
    pairs = []
    with open(ABBREV_CSV, newline="") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#") or line == "short,full":
                continue
            short, full = (p.strip().lower() for p in line.split(",", 1))
            pairs.append((short, full))
    return pairs


ABBREVIATIONS = load_abbreviations()
SHORT_FORMS = {s for s, _ in ABBREVIATIONS}
# full -> [short, ...]; multi-word fulls ("jack n jill") are phrase-replaced.
REVERSE = {}
for short, full in ABBREVIATIONS:
    REVERSE.setdefault(full, []).append(short)
MULTIWORD_FULLS = sorted((f for f in REVERSE if " " in f), key=len, reverse=True)

MERGEABLE = SHORT_FORMS | {
    "mcdonald", "mcdonalds", "mcnuggets", "mcchicken", "mcfloat", "mcflurry",
    "mcsavers", "chickenjoy", "yumburger", "iphone", "ipad",
}
SHORT_PATTERNS = [
    (re.compile(r"(?<![^\W_])" + re.escape(s) + r"(?![^\W_])", re.IGNORECASE), f)
    for s, f in ABBREVIATIONS
]
CAMEL_PIECE = re.compile(
    r"\d+(?:\.\d+)?(?:(?:[kK][gG]|[mM][lL]|[pP][cC][sS]|[pP][cC]|[oO][zZ]|[lL]|[gG])(?![a-z]))?"
    r"|[A-Z]+(?![a-z])|[A-Z]?[a-z]+|[^A-Za-z\d]+")


# --- decoding: mirror of the app's parser -----------------------------------

def expand_shortcuts(text):
    for pattern, full in SHORT_PATTERNS:
        text = pattern.sub(full, text)
    return text


def split_camel_token(token):
    pieces = CAMEL_PIECE.findall(token)
    if len(pieces) <= 1:
        return token
    merged, i = [], 0
    while i < len(pieces):
        taken = 1
        for length in range(min(3, len(pieces) - i), 1, -1):
            if "".join(pieces[i:i + length]).lower() in MERGEABLE:
                taken = length
                break
        merged.append("".join(pieces[i:i + taken]))
        i += taken
    out, prev_punct = "", True
    for piece in merged:
        is_punct = not any(c.isalnum() for c in piece)
        if out and not is_punct and not prev_punct:
            out += " "
        out += piece
        prev_punct = is_punct
    return out


def decode(raw):
    """expandShortcuts(splitConcatenated(expandShortcuts(name))) then normalize.
    (The app's dictionary segmentation of all-caps glued runs is not mirrored;
    variants are generated with spaces or CamelCase, which it does not touch.)"""
    first = expand_shortcuts(raw)
    split = " ".join(split_camel_token(t) for t in first.split())
    return normalize(expand_shortcuts(split))


# --- receipt-style rendering -------------------------------------------------

def vowel_drop(word):
    """'dewberry' -> 'dwbry': keep the first letter, drop later vowels, collapse
    doubled letters — the dominant POS shortening pattern."""
    if len(word) < 5:
        return word
    out = [word[0]]
    for c in word[1:]:
        if c.lower() in VOWELS:
            continue
        if out and c.lower() == out[-1].lower():
            continue
        out.append(c)
    return "".join(out) if len(out) >= 2 else word


def truncate(word, rng):
    if len(word) < 6:
        return word
    return word[:rng.randint(3, 5)]


def shorten_token(word, rng):
    lw = word.lower()
    roll = rng.random()
    if lw in REVERSE and roll < 0.55:
        return rng.choice(REVERSE[lw])
    if roll < 0.75:
        return vowel_drop(word)
    if roll < 0.85:
        return truncate(word, rng)
    return word


SIZES = ["200ML", "1.5L", "500g", "25KG", "12pcs", "x6", "100g", "1kg", "2L",
         "6pcs", "x12", "330ML", "750ML", "250g", "3KG", "50g", "5KG", "10pcs",
         "x24", "800g", "1L", "175g", "450g", "355mL", "130", "150", "600", "5s",
         "12x", "2Ply", "x3"]


def pos_render(base, rng):
    text = base.lower()
    for full in MULTIWORD_FULLS:   # brand phrases -> brand codes ("jack n jill" -> "jnj")
        if full in text and rng.random() < 0.6:
            text = text.replace(full, rng.choice(REVERSE[full]))
    words = [w for w in re.split(r"[\s\-]+", re.sub(r"[^\w\s\-&]", "", text)) if w]
    tokens = [shorten_token(w, rng) for w in words]

    style = rng.random()
    if style < 0.45:                       # CamelCase glued: "JnjDwbryBlbry"
        body = "".join(t[:1].upper() + t[1:] for t in tokens)
    elif style < 0.85:                     # all caps, spaced: "JNJ DWBRY BLBRY"
        body = " ".join(t.upper() for t in tokens)
    else:                                  # brand code caps + CamelCase rest
        body = tokens[0].upper() + " " + "".join(t[:1].upper() + t[1:] for t in tokens[1:])
    if rng.random() < 0.6:
        body += rng.choice(["", " "]) + rng.choice(SIZES)
    limit = rng.randint(16, 22)            # POS description field width
    return body[:limit].strip()


# --- classic variants (casing, sizes, affixes) -------------------------------

PREFIXES = ["ORIG", "PREMIUM", "IMPORTED", "REG", "ECON", "CLASSIC",
            "DELUXE", "LOCAL", "FAMILY", "VALUE"]
SUFFIXES = ["BULK", "SACHET", "REPACK", "PACK", "CAN", "POUCH", "JAR",
            "BOTTLE", "BOX", "REFILL", "TWIN", "COMBO"]


def classic_variants(base, rng):
    v = {base, base.upper(), base.lower(), base.title()}
    for size in rng.sample(SIZES, 3):
        sized = base + rng.choice([" ", "", "-"]) + size
        v.add(sized.upper() if rng.random() < 0.5 else sized)
    v.add(rng.choice(PREFIXES) + " " + base)
    v.add(base.upper() + " " + rng.choice(SUFFIXES))
    v.add(rng.choice(PREFIXES) + " " + base + " " + rng.choice(SUFFIXES))
    v.add(f"{rng.randint(1, 9999):04d} {base.upper()}")
    return v


def variants(name, rng):
    base = " ".join(name.split())
    raw = classic_variants(base, rng)
    raw.update(pos_render(base, rng) for _ in range(POS_VARIANTS))
    return sorted(raw)


def is_val(base):
    digest = hashlib.md5(base.encode()).hexdigest()
    return int(digest, 16) % 1000 < VAL_PERMILLE


def write(path, header, rows):
    with open(os.path.join(HERE, path), "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)


def main():
    rng = random.Random(SEED)
    seen, train, val = set(), [], []
    with open(os.path.join(HERE, "seed_items.csv"), newline="") as f:
        for row in csv.DictReader(f):
            base, category = " ".join(row["text"].split()), row["category"]
            for raw in variants(base, rng):
                text = decode(raw)
                if not text or (text, category) in seen:
                    continue
                seen.add((text, category))
                (val if is_val(base) else train).append((text, category, base))

    full = train + val
    rng.shuffle(full)
    write("expanded.csv", ["text", "category", "base"], full)
    write("expanded_train.csv", ["text", "category"], [(t, c) for t, c, _ in train])
    write("expanded_val.csv", ["text", "category"], [(t, c) for t, c, _ in val])

    # Model-selection set: held-out items rendered only in receipt style, with
    # its own rng so it is identical whatever POS_VARIANTS is set to.
    sel_rng, val_bases, receipt_val = random.Random(SEED + 1), {}, set()
    for _, c, b in val:
        val_bases[b] = c
    for b, c in sorted(val_bases.items()):
        for _ in range(4):
            t = decode(pos_render(b, sel_rng))
            if t:
                receipt_val.add((t, c))
    write("expanded_val_receipt.csv", ["text", "category"], sorted(receipt_val))

    with open(os.path.join(HERE, "receipt_eval.csv"), newline="") as f:
        evals = [(decode(r["text"]), r["category"]) for r in csv.DictReader(f)]
    write("receipt_eval_decoded.csv", ["text", "category"], [e for e in evals if e[0]])
    print(f"full {len(full)}  train {len(train)}  val {len(val)}  receipt_eval {len(evals)}")


if __name__ == "__main__":
    sys.exit(main())
