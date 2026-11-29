# Training the item classifier

Money Lens first works out what each line *is* (`NameChooser.swift`): a
rename you taught, the name it had the last time this store printed it
(`PurchaseHistory.swift`), or the closest full product in
`MoneyLens/Resources/product_catalog.csv` (`NameMatcher.swift` aligns printed
words to product words: "Dwbry" → Dewberry, "Chs Ck" → Cheesecake). A catalog
name replaces the decoded text only when it explains every printed word; near
ties are shown as a marked "best guess".

It then decides the category in this order
(`MoneyLens/Classify/ClassifierService.swift`):

1. **Your corrections.** A category you pick in Review always wins.
2. **Store rules.** `MerchantDirectory.swift` knows ~280 Philippine chains by
   brand *and* operating-company name (receipts print "GOLDEN ARCHES
   DEVELOPMENT CORP", not "McDonald's"). Restaurants force Dining, fuel
   stations Transport, telcos and utilities Bills. A receipt from an unknown
   store that prints "Dine In", "Table 4" or "Service Charge" is treated as a
   restaurant.
3. **Past purchases and confident catalog matches** bring their category.
4. **Medicine.** A strength (50MG, 75MCG) or a dosage form (TAB, CAP, INJ,
   NEB) outside clothing and toy shops is Health. Then the **keyword map**:
   `KeywordItemClassifier.swift`, high-precision brand and
   staple words. It stays silent when words disagree ("Coco Mango Pudding").
   A lone keyword ("pork" in "Hunts Pork Beans") gives way when the weighed
   model (step 6) is at least 0.7 sure of something else.
5. **Specialty shops.** Uniqlo → Clothing, Pet Express → Pets, etc.
6. **The CoreML model.** `MoneyLens/Resources/ItemClassifier.mlmodel`, which this
   folder trains. Its answer is weighed by what the store sells
   (`StorePrior.swift`: at a pharmacy "Natal Plus Cap" is medicine, not
   clothing) and used at 0.5 confidence or more.
7. **The store's likely category**, then **Other**.

## Rebuilding the model

Run from the repo root:

```bash
python3 Training/relabel_seed.py      # move items into the 17-category taxonomy
python3 Training/merge_seed.py        # add seed_additions_*.csv to seed_items.csv
python3 Training/merge_abbreviations.py  # add abbreviations_*.csv to the app's table
python3 Training/build_catalog.py     # full product names for the name matcher
python3 Training/expand_variants.py   # render training variants
swift Training/train_classifier.swift # compare algorithms, ship the best (~15 min)
```

All of them are idempotent.

## Data

| File | What it is |
|---|---|
| `seed_items.csv` | ~4,900 products across 17 categories |
| `seed_additions_ph*.csv` | Philippine brands, stores and products, merged into the seed |
| `../MoneyLens/Resources/receipt_abbreviations.csv` | ~420 POS short forms (`SFGRD` → safeguard). The app decodes with it; the generator uses it in reverse |
| `receipt_eval.csv` | 43 lines as printed on the photos in `MoneyLensTests/Fixtures/Receipts` |
| `holdout_eval.csv` | 164 lines from `MoneyLensTests/Fixtures/HoldoutReceipts`, never used for training |
| `gen_seed_ph3.py` | round 3: ~2,300 PH brands, products, dishes and services, with sources |
| `abbreviations_ph3.csv` | round 3 short forms, merged into the app's table |
| `holdout_guard.py`, `vocab_before_holdout.json` | the leak guard (below) |

`expand_variants.py` writes each product the way a POS terminal prints it:
vowels dropped (`Dwbry`), words truncated, CamelCase gluing, sizes appended,
and a 16–22 character limit. It then decodes the result exactly as the app does,
so the model trains on the text it will actually see.

## Why not BERT?

`INCLUDE_BERT=1 swift Training/train_classifier.swift` adds Apple's BERT
embeddings as a candidate. Tried on 2026-11-06 (22.9k rows): it took 5h48m to
train, scored 0.514 receipt-style held-out vs maxEnt's 0.504 (within noise), and
**in the app it answered almost nothing** (41/43 → 23/43 end to end). Its
embedding model is an OS asset the device doesn't have offline, and this app
never downloads. It also made confidently wrong calls (1.00 confidence) that
slip past the 0.5 cut-off. maxEnt stays the shipped model.

## The honest test

`holdout_eval.csv` comes from receipt photos added after the model was built
(duplicates of training photos removed). `HoldoutEvalTests` runs each line
through the full app pipeline and prints the score.

New data was added under a leak guard: with `HOLDOUT_GUARD=1`, `merge_seed.py`
and `merge_abbreviations.py` skip any row using a word first seen on those
photos (one the data didn't already contain). The guarded score is the honest
one; the shipped data then adds the held-back rows, so later scores on this
set are optimistic. Collect another set of photos for the next honest check.

## Reading the numbers

`train_classifier.swift` reports three scores. All of them count a prediction
below 0.5 confidence as wrong, because the app drops those.

- **receipt-style held-out**: products the model never saw, printed receipt-style.
  This is the honest score, and it picks the algorithm.
- **grouped-val**: the same held-out products in every variant form.
- **real-receipts**: `receipt_eval.csv`. This is *not* leak-free: those photos
  were used to find brands missing from the seed. Treat it as "brands seen so
  far are covered". For a fair check, collect new receipts and don't add their
  products to the seed.

The end-to-end check (store rules, keywords and model together) is
`MoneyLensTests/ReceiptAbbreviationTests.testRealReceiptLinesAreCategorized`.
