#!/usr/bin/env python3
"""Expand seed_items.csv into training variants (expanded.csv).

Stdlib only. Deterministic: fixed random seed so re-runs are stable.
"""
import csv
import os
import random
import sys

SEED = 20261013
HERE = os.path.dirname(os.path.abspath(__file__))

SIZES = ["200ML", "1.5L", "500g", "25KG", "12pcs", "x6",
         "100g", "1kg", "2L", "6pcs", "x12", "330ML"]
PREFIXES = ["ORIG", "PREMIUM", "IMPORTED", "REG", "ECON"]
SUFFIXES = ["BULK", "SACHET", "REPACK", "PACK", "CAN"]


def variants(name):
    base = " ".join(name.split())
    v = {base, base.upper(), base.lower(), base.title()}
    if " " in base:
        v.add(base.replace(" ", "  ", 1))
    for size in random.sample(SIZES, 3):
        sep = random.choice([" ", "", "-"])
        sized = base + sep + size
        v.add(sized.upper() if random.random() < 0.5 else sized)
    v.add(random.choice(PREFIXES) + " " + base)
    v.add(base.upper() + " " + random.choice(SUFFIXES))
    return sorted(v)


def main():
    random.seed(SEED)
    src = os.path.join(HERE, "seed_items.csv")
    dst = os.path.join(HERE, "expanded.csv")

    seen = set()
    out = []
    with open(src, newline="") as f:
        for row in csv.DictReader(f):
            text, category = row["text"], row["category"]
            for variant in variants(text):
                key = (variant, category)
                if key not in seen:
                    seen.add(key)
                    out.append(key)

    with open(dst, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["text", "category"])
        w.writerows(out)

    print("expanded rows:", len(out))


if __name__ == "__main__":
    sys.exit(main())
