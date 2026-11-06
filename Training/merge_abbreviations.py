#!/usr/bin/env python3
"""Appends Training/abbreviations_*.csv to the app's receipt_abbreviations.csv.

Short forms already in the table are skipped, so re-running adds nothing.
With HOLDOUT_GUARD=1 it also skips anything that uses a word first seen on the
holdout photos (see holdout_guard.py), for an honest before/after score.
"""
import csv
import glob
import os

from holdout_guard import blocked

HERE = os.path.dirname(os.path.abspath(__file__))
TABLE = os.path.join(HERE, "..", "MoneyLens", "Resources", "receipt_abbreviations.csv")


def main():
    with open(TABLE, encoding="utf-8") as f:
        text = f.read()
    known = {l.split(",", 1)[0].strip().lower() for l in text.splitlines() if "," in l and not l.startswith("#")}
    added, held = [], 0
    for path in sorted(glob.glob(os.path.join(HERE, "abbreviations_*.csv"))):
        lines = [l for l in open(path, encoding="utf-8") if l.strip() and not l.startswith("#")]
        for r in csv.DictReader(lines):
            short, full = r["short"].strip().lower(), r["full"].strip().lower()
            if short in known:
                continue
            if blocked(f"{short} {full}"):
                held += 1
                continue
            known.add(short)
            added.append(f"{short},{full}")
    if added:
        if "# --- round 3" not in text:
            text = text.rstrip("\n") + "\n# --- round 3: general POS short forms (Training/abbreviations_ph3.csv) ---\n"
        text = text.rstrip("\n") + "\n" + "\n".join(added) + "\n"
        with open(TABLE, "w", encoding="utf-8") as f:
            f.write(text)
    print(f"abbreviations: added {len(added)}, held back by guard {held}")


if __name__ == "__main__":
    main()
