# Benchmarks

Three test suites measure the parts that matter most: reading a photo into
item lines, turning receipt short forms into real names, and choosing the
category. All three print their scores; none of them change the app.

| Suite | What it measures | Data |
|---|---|---|
| `PipelineBenchmarkTests` | photo → straighten → OCR → parse → name → category, end to end | the 89 photos in `MoneyLensTests/Fixtures` |
| `NameEvalTests` | short form → name ("GVSCN DA SUS" → Gaviscon Suspension) | `Training/name_eval.csv`, 167 labelled lines |
| `HoldoutEvalTests` | typed line → category | `Training/holdout_eval.csv`, 164 lines |
| `RealReceiptTests` | full-resolution phone photos: totals, item prices, items adding up | `MoneyLensTests/Fixtures/RealReceipts` (McDonald's, Petron, Uncle John's) |

Run them:

```bash
xcodebuild test -scheme MoneyLens -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:MoneyLensTests/PipelineBenchmarkTests -only-testing:MoneyLensTests/NameEvalTests -only-testing:MoneyLensTests/HoldoutEvalTests 2>&1 | grep -E '^(BENCH|NAMES|HOLDOUT)'
```

The photo benchmark takes about 3 minutes. Add `TEST_RUNNER_BENCH_OCR=1`
before `xcodebuild` to also print every OCR line and parsed item.

## Results (2026-11-29)

"Holdout" photos and lines were kept out of the data the app was built from.
"Curation" ones were used to decide which brands and stores to add, so they
show coverage rather than generalisation.

### Photo → items (PipelineBenchmarkTests)

| | Curation before | Curation after | Holdout before | Holdout after |
|---|---|---|---|---|
| Total read | 59.2% | 63.3% | 70.0% | **80.0%** |
| Store recognised | 49.0% | 57.1% | 45.0% | **57.5%** |
| Labelled lines found | 60.5% | 74.4% | 20.1% | **62.8%** |
| Found lines read exactly | 23.1% | 15.6% | 39.4% | **64.1%** |
| Category right, of lines found | 92.3% | 90.6% | 87.9% | **93.2%** |
| Category right, of all labelled lines | 55.8% | 67.4% | 17.7% | **58.5%** |

### Short form → name (NameEvalTests)

| | Before | After |
|---|---|---|
| Holdout lines fully decoded | 76.0% | **92.8%** |
| Holdout word recall | 90.0% | **96.4%** |
| Holdout word precision | 78.8% | **84.1%** |
| Curation lines fully decoded | 88.1% | 88.1% |

### Typed line → category (HoldoutEvalTests)

| | Before | After |
|---|---|---|
| Holdout | 84.8% | **90.2%** |

## What changed

**Reading the photo** (`Capture/ReceiptScanner.swift`,
`Parsing/ReceiptParsing.swift`)

- The scan pipeline moved out of the Scan screen into `ReceiptScanner`, so the
  benchmark runs exactly what ships.
- Small images (screenshots, shared photos) are enlarged before OCR.
- VAT flags after prices (`406.00T`, `26.00 V`) and broken amounts
  (`495. 25`, `138 00T`, `63,50`, `59 OOT`) are repaired, so the price is found.
- Two-line items are joined: Mercury Drug style `NAME 406.00T` +
  `barcode 14 @ 29.00`, and name-then-price rows (`PC 35.00 70.00`).
- Fixed a bug where a printed unit price (`@29.00`) was never read and stayed
  in the item name.
- `TOTAL PAYMENT 1900.00` (cash handed over) no longer overrides the real total.
- Hardware-store layout: `1 348 TRAY` (quantity, item code, name) and wrapped
  `@P65.00ea` lines.

**Finding the store** (`Classify/MerchantDirectory.swift`)

- Garbled names are matched to the closest store ("MERCURY ORG" →
  Mercury Drug), and a name split over two lines is joined.
- A food order with a delivery platform's name on it (a Pizza Hut receipt
  marked "Grab") is a restaurant.
- An unknown store whose items are mostly medicines is treated as a pharmacy.

**Decoding names** (`Parsing/WordDecoder.swift`)

- Printed words the abbreviation table doesn't know are matched against every
  word in the 4,900-product catalog: cut-off words at the end of a full-width
  line ("HOTCAK" → Hotcake) and words with dropped vowels ("SFGD" →
  Safeguard).
- Only clear winners are used, and candidates must fit what the store sells
  ("SNB" at a supermarket is never Sinutab). Real English words are never
  expanded ("Blend" stays Blend).
- Pharmacy shorthand on medicine lines: TAB → Tablet, CAP → Capsule,
  SUS → Suspension, SYR DISP → Disposable Syringe.

**Choosing the category** (`Classify/ClassifierService.swift`,
`Classify/KeywordItemClassifier.swift`)

- Lines with a drug strength (`50MG`, `75MCG`) or dosage form (TAB, CAP, INJ,
  NEB) are Health & Pharmacy, except in shops where a "cap" is clothing.
- A processed-food word beats a produce word: "Papa Banana Catsup", "Potato
  Crisp" and "Chicken Sotanghon" are Groceries, not Fresh Market.
- Kitchen and storage ware (tray, basin, canister, dipper, tong...) is Household.

## Update (2026-12-01): real phone photos

Three full-resolution receipts broke in ways the thumbnails didn't show:
price and total columns left the unit price in the item name, "Change 0.00"
became an item, "Php200.00" kept its "Php", a fuel pump line ("6.3291 @
Php31.60") became an item, OCR merged "TOTAL AMOUNT TO BE PAID" with the cash
and change labels, and a misread "Total 39.20" beat the real total. All three
now parse with the right total and items that add up to it. Fixes: a price
column before the total is the unit price; zero-priced and VOIDED lines are
not items; currency marks are stripped; a "measure @ price" line belongs to
the item above; and when several lines claim the total, the one equal to the
items' sum wins.

| Holdout photos | Before | After |
|---|---|---|
| Labelled lines found | 62.8% | 64.0% |
| Items add up to the total | 15.0% | 17.5% |
| Category right, of all labelled lines | 58.5% | 59.8% |

Curation photos: lines found 74.4% → 81.4%.

## Read these numbers with care

- **The photos are small.** Most fixtures are web thumbnails 220–400 px wide;
  a phone scan is ~3,000 px. Photo scores understate what a real scan gets.
- **The holdout sets have now been looked at.** The changes above are general
  rules, and no holdout short form was added to the abbreviation table or the
  catalog, but the misses on these sets guided which rules to write. Treat the
  "after" numbers as optimistic.
- **For an honest number, collect new receipts.** Photograph 20–30 receipts
  that nobody has looked at, add them to a new fixture folder, label their
  lines (category in a CSV like `holdout_eval.csv`, names in `name_eval.csv`),
  and run the benchmarks once before changing anything.

## Known gaps

- Brand codes that need product knowledge, not spelling: `MAGCS` (Magnolia),
  `LM` (Lucky Me), `CHPSAHY` (Chips Ahoy), `BB` (baby).
- OCR misreads that look like abbreviations: "ORAL" read as "CRAL".
- The item list adds up to the printed total on only ~10% of benchmark photos
  (low-resolution OCR misses lines); this is the next thing to improve.
