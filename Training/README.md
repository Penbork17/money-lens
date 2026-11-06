# Training the item classifier

Money Lens decides each receipt line's category in this order
(`MoneyLens/Classify/ClassifierService.swift`):

1. **Your corrections.** A category you pick in Review always wins.
2. **Store rules.** `MerchantDirectory.swift` knows ~170 Philippine chains by
   brand *and* operating-company name (receipts print "GOLDEN ARCHES
   DEVELOPMENT CORP", not "McDonald's"). Restaurants force Dining, fuel
   stations Transport, telcos and utilities Bills.
3. **Keyword map.** `KeywordItemClassifier.swift`, high-precision brand and
   staple words. It stays silent when words disagree ("Coco Mango Pudding").
4. **Specialty shops.** Uniqlo → Clothing, Pet Express → Pets, etc.
5. **The CoreML model.** `MoneyLens/Resources/ItemClassifier.mlmodel`, which this
   folder trains.
6. **The store's likely category**, then **Other**.

## Rebuilding the model

Run from the repo root:

```bash
python3 Training/relabel_seed.py      # move items into the 17-category taxonomy
python3 Training/merge_seed.py        # add seed_additions_*.csv to seed_items.csv
python3 Training/expand_variants.py   # render training variants
swift Training/train_classifier.swift # compare algorithms, ship the best (~15 min)
```

All four are idempotent.

## Data

| File | What it is |
|---|---|
| `seed_items.csv` | ~3,300 products across 17 categories |
| `seed_additions_ph*.csv` | Philippine brands, stores and products, merged into the seed |
| `../MoneyLens/Resources/receipt_abbreviations.csv` | ~350 POS short forms (`SFGRD` → safeguard). The app decodes with it; the generator uses it in reverse |
| `receipt_eval.csv` | 43 lines as printed on the photos in `MoneyLensTests/Fixtures/Receipts` |

`expand_variants.py` writes each product the way a POS terminal prints it:
vowels dropped (`Dwbry`), words truncated, CamelCase gluing, sizes appended,
and a 16–22 character limit. It then decodes the result exactly as the app does,
so the model trains on the text it will actually see.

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
