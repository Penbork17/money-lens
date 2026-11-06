#!/usr/bin/env python3
"""Merge seed_additions_*.csv into seed_items.csv.

Skips '#' comment lines and any item already in the seed (case-insensitive),
assigns the next item ids, and rewrites seed_items.csv in place. Idempotent:
re-running adds nothing new.
"""
import csv
import glob
import os

from holdout_guard import blocked

HERE = os.path.dirname(os.path.abspath(__file__))
SEED = os.path.join(HERE, "seed_items.csv")


def main():
    with open(SEED, newline="") as f:
        rows = list(csv.DictReader(f))
    known = {r["text"].strip().lower() for r in rows}
    next_id = max(int(r["item_id"]) for r in rows) + 1
    added = 0
    held = 0
    for path in sorted(glob.glob(os.path.join(HERE, "seed_additions_*.csv"))):
        with open(path, newline="") as f:
            lines = [l for l in f if l.strip() and not l.startswith("#")]
        for r in csv.DictReader(lines):
            text = " ".join(r["text"].split())
            if text.lower() in known:
                continue
            if blocked(text):   # HOLDOUT_GUARD=1: nothing learned from the holdout photos
                held += 1
                continue
            known.add(text.lower())
            rows.append({"item_id": f"{next_id:04d}", "text": text, "category": r["category"].strip()})
            next_id += 1
            added += 1
    with open(SEED, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["item_id", "text", "category"])
        w.writeheader()
        w.writerows(rows)
    print(f"added {added}, held back by guard {held}, seed now {len(rows)} items")


if __name__ == "__main__":
    main()
