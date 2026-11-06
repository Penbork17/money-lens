#!/usr/bin/env python3
"""Writes MoneyLens/Resources/product_catalog.csv from seed_items.csv.

The app matches each decoded receipt line against these full product names
(NameMatcher.swift) to recover short forms the abbreviation table doesn't
know ("Dwbry" -> "Dewberry") and to show a proper product name after a scan.
One row per distinct name; the first label wins when the seed repeats one.
Run from the repo root after editing seed_items.csv:
    python3 Training/build_catalog.py
"""
import csv
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SEED = ROOT / "Training" / "seed_items.csv"
OUT = ROOT / "MoneyLens" / "Resources" / "product_catalog.csv"


def key(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", " ", name.lower()).strip()


def main() -> None:
    seen: dict[str, tuple[str, str]] = {}
    conflicts = 0
    with SEED.open(newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            name = row["text"].strip()
            k = key(name)
            if not k:
                continue
            if k in seen:
                conflicts += seen[k][1] != row["category"]
                continue
            seen[k] = (name, row["category"])
    rows = sorted(seen.values(), key=lambda r: r[0].lower())
    with OUT.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["name", "category"])
        w.writerows(rows)
    print(f"wrote {len(rows)} products to {OUT.relative_to(ROOT)} ({conflicts} conflicting duplicates skipped)")


if __name__ == "__main__":
    main()
