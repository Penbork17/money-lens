"""Leak guard for the holdout photos (Training/holdout_eval.csv).

When HOLDOUT_GUARD=1, data merges skip any row that uses a word printed on a
holdout receipt that the app's data did not already contain before those
photos arrived (vocab_before_holdout.json). That keeps the holdout score
honest: nothing is learned *from* the photos, only things the app would know
anyway. Unset, nothing is blocked.
"""
import csv
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ACTIVE = os.environ.get("HOLDOUT_GUARD") == "1"


def _words(text: str) -> set[str]:
    return set(re.findall(r"[a-z]+", text.lower()))


def _banned() -> set[str]:
    before = set(json.load(open(os.path.join(HERE, "vocab_before_holdout.json"))))
    seen = set()
    for r in csv.DictReader(open(os.path.join(HERE, "holdout_eval.csv"), encoding="utf-8")):
        seen |= _words(r["text"])
    return {w for w in seen - before if len(w) >= 2}


BANNED = _banned() if ACTIVE else set()


def blocked(text: str) -> bool:
    return bool(BANNED & _words(text))
