# Architecture

Money Lens is a single SwiftUI app with no server and no third-party
packages. Data lives in SwiftData on the phone; receipt photos are files in
the app's storage.

## From photo to spending

```
 Photo ──► Straighten ──► Enhance ──► OCR ──► Parse ──► Name ──► Categorize ──► Review ──► Save
           (crop +        (gray,      (Vision  (store,   (decode   (9-step         (user      (SwiftData
           perspective)   contrast)   text)    items,    short     priority        fixes =    + image
                                               total)    forms)    order)          learning)  file)
```

| Step | What happens | Code |
|---|---|---|
| Capture | VisionKit document scanner (camera) or a photo from the library | [`Capture/DocumentScanner.swift`](../MoneyLens/Capture/DocumentScanner.swift), [`Screens/CaptureView.swift`](../MoneyLens/Screens/CaptureView.swift) |
| Scan | Runs the steps below on one image, trying a straightened copy and a high-contrast copy, and keeps the read that finds a total. Shared with the benchmark tests | [`Capture/ReceiptScanner.swift`](../MoneyLens/Capture/ReceiptScanner.swift) |
| Straighten | For library photos: Vision finds the receipt's rectangle, Core Image corrects the perspective. Bad detections are rejected so they can't warp the image | [`Parsing/QuadrilateralDetecting.swift`](../MoneyLens/Parsing/QuadrilateralDetecting.swift), [`Parsing/PerspectiveCorrection.swift`](../MoneyLens/Parsing/PerspectiveCorrection.swift) |
| Enhance | Small images are enlarged so text is big enough to read; then a high-contrast grayscale copy for OCR only (a hard black/white threshold was tried and erased faint text) | [`OCR/ImageEnhancer.swift`](../MoneyLens/OCR/ImageEnhancer.swift) |
| OCR | Vision text recognition at the accurate level, primed with Philippine brand words so "Dewberry" isn't "corrected" to "Downy" | [`OCR/TextRecognizing.swift`](../MoneyLens/OCR/TextRecognizing.swift), [`OCR/ReceiptLexicon.swift`](../MoneyLens/OCR/ReceiptLexicon.swift) |
| Parse | Repairs the price column (VAT flags like `406.00T`, broken amounts like `495. 25`), joins two-line items (name + `barcode 14 @ 29.00`, name + `PC 35.00 70.00`), joins names and prices split across columns, finds the total, the store (from the directory, since receipts often print the operating company: "GOLDEN ARCHES DEVELOPMENT CORP" is McDonald's), and the item lines; drops VAT, subtotal, cash and change lines | [`Parsing/ReceiptParsing.swift`](../MoneyLens/Parsing/ReceiptParsing.swift) |
| Decode | Expands POS short forms (`SFGRD` → safeguard) from a CSV shared with the training scripts, then reads unknown words against the catalog's vocabulary (see below) | [`Parsing/ReceiptAbbreviations.swift`](../MoneyLens/Parsing/ReceiptAbbreviations.swift), [`Resources/receipt_abbreviations.csv`](../MoneyLens/Resources/receipt_abbreviations.csv), [`Parsing/WordDecoder.swift`](../MoneyLens/Parsing/WordDecoder.swift) |
| Name | Picks the display name (see below) | [`Classify/NameChooser.swift`](../MoneyLens/Classify/NameChooser.swift) |
| Categorize | Picks the category (see below) | [`Classify/ClassifierService.swift`](../MoneyLens/Classify/ClassifierService.swift) |
| Review | The user checks and fixes; every fix is recorded as learning | [`Screens/ReviewView.swift`](../MoneyLens/Screens/ReviewView.swift), [`Classify/Learning.swift`](../MoneyLens/Classify/Learning.swift) |
| Save | SwiftData models; the photo is saved as a file | [`Model/`](../MoneyLens/Model), [`Storage/ImageStore.swift`](../MoneyLens/Storage/ImageStore.swift) |

## Decoding short forms

Receipts print names in 16–40 characters, so terminals shorten them. Decoding
happens in three layers, from most to least certain:

1. **The abbreviation table** (~420 known forms: `SFGRD` → Safeguard,
   `CKN` → Chicken), plus splitting glued names (`JnJDwbryBlbryChsCk` →
   Jn J Dwbry Blbry Chs Ck).
2. **The word decoder** ([`WordDecoder`](../MoneyLens/Parsing/WordDecoder.swift))
   for words the table doesn't know. It looks for catalog words the printed
   word could be short for:
   - *cut off* at the column limit, only for the last word of a full-width
     line: `HOTCAK` → Hotcake, `COMPLET` → Complete;
   - *vowels dropped*, with at most one consonant missing: `SFGD` →
     Safeguard, `DRMSTCK` → Drumstick.

   It only replaces a word when one candidate clearly wins, the candidate fits
   what the store sells (`SNB` at a supermarket is never Sinutab), and the
   printed word isn't already a real English word. On medicine lines it
   expands pharmacy shorthand: TAB, CAP, SUS, NEB, SYR DISP.
3. **The product catalog** (next section) replaces the whole line with a full
   product name when it explains every printed word.

## Naming an item

[`NameChooser`](../MoneyLens/Classify/NameChooser.swift) picks the first of:

1. a rename the user taught for this printed text;
2. what the line ended up as the last time this store printed something like
   it at a similar price ([`PurchaseHistory`](../MoneyLens/Classify/PurchaseHistory.swift));
   this catches OCR reading "MAGCS DRMSTCK" one week and "MAG CS DRMSTCK" the next;
3. the best full product name in the catalog
   ([`ProductCatalog`](../MoneyLens/Classify/ProductCatalog.swift),
   [`NameMatcher`](../MoneyLens/Classify/NameMatcher.swift)). The matcher reads
   receipts the way people do: a printed word can be a whole word, its start
   ("Hlds" → Holds) or its letters in order ("Dwbry" → Dewberry). A catalog
   name is used only if it explains every printed word; close calls are shown
   as a "Best guess";
4. the decoded text as is.

## Choosing a category

[`ClassifierService.resolve`](../MoneyLens/Classify/ClassifierService.swift)
goes down this list and stops at the first answer:

| # | Source | Example |
|---|---|---|
| 1 | **Your correction** (always wins) | you once set "Gleegrtea" to Personal Care |
| 2 | **Store that sells one thing** | anything at McDonald's → Dining; Shell → Transport & Fuel; Globe → Bills & Load |
| 3 | **Past purchase** at this store | same item last week |
| 4 | **Your personal model**, trained on the phone from your saved receipts (below) | you fixed two Century Tuna items to Groceries, so a third follows |
| 5 | **Catalog product**, when the name match is confident | "Jack n Jill Dewberry..." → Groceries |
| 6 | **Medicine** (a strength like 50MG or 75MCG, or a dosage form like TAB, CAP, INJ outside clothing and toy shops) | "FUNZELA TAB 50MG" → Health |
| 7 | **Keyword map** (high-precision brands and staples; stays silent when words disagree, except that a processed-food word beats a produce word) | "corned beef", "Banana Catsup" → Groceries |
| 8 | **Specialty shop** | Uniqlo → Clothing & Fashion; Pet Express → Pets |
| 9 | **CoreML model**, weighed by what the store sells, used at ≥ 0.5 confidence | "Natal Plus Cap" at a pharmacy → Health |
| 10 | **Store's likely category** (a guess: flagged "Needs a look") | a pharmacy line → Health |
| 11 | **Other** (flagged "Needs a look") | |

Step 9 is Bayes' rule with the store as the prior: the model's probabilities
are multiplied by rough shares of what each kind of store sells
([`StorePrior.swift`](../MoneyLens/Classify/StorePrior.swift)). A lone keyword
("pork" in "Hunts Pork Beans") gives way when the weighed model is at least
0.7 sure of something else.

### Learning from your receipts

The bundled CoreML model is fixed: CreateML text classifiers can only be
trained on a Mac. So the app keeps a second, personal model
([`PersonalClassifier`](../MoneyLens/Classify/PersonalClassifier.swift)) that
**retrains from scratch on the phone every time a receipt is scanned**, from
every saved item whose category is settled:

- it learns from the item's words and the store, so a fix generalises to the
  same brand and to similar items, not just the exact printed text;
- items you corrected or renamed count three times as much as ones you saved
  as the app guessed;
- your latest correction relabels every older saved copy of that item;
- it answers only when it is at least 75% sure and has seen the words at
  least twice (weighted), so one odd purchase can't take over.

It is a naive Bayes classifier, small and fast enough to rebuild from
thousands of items in milliseconds. Nothing leaves the phone.

"Delete all receipts" in Settings
([`SettingsStore.deleteAllReceipts`](../MoneyLens/Model/SettingsStore.swift))
first copies what each item taught into `TrainingExample` records, then
deletes the receipts and photos. The personal model trains on those kept
examples plus any receipts saved since, so a reset never loses learning.

The store knowledge is in
[`MerchantDirectory.swift`](../MoneyLens/Classify/MerchantDirectory.swift)
(~280 Philippine chains, by brand and by operating-company name). Garbled
names match the closest store ("MERCURY ORG" → Mercury Drug), and a name
wrapped over two lines is joined. When the store isn't known, the receipt
itself decides: "Dine In", "Table 4", "Guest Count" or "Service Charge" means a
restaurant (also for a food order printed with "Grab" on it), and mostly
medicine lines mean a pharmacy.

The model ([`Resources/ItemClassifier.mlmodel`](../MoneyLens/Resources/ItemClassifier.mlmodel))
is a maximum-entropy text classifier trained offline with CreateML from
~4,900 seed products rendered the way POS terminals print them. How it's
built: [Training/README.md](../Training/README.md).

## Data model

All SwiftData `@Model`s, registered in
[`App/MoneyLensApp.swift`](../MoneyLens/App/MoneyLensApp.swift).

| Model | Holds |
|---|---|
| `Receipt` | date, merchant, printed total (authoritative), currency (locked at scan), receipt-level category (for receipts without items), image filename (nil once the photo is rotated out), raw OCR text, store kind |
| `LineItem` | name, quantity, unit price, category, the text as printed, the decoded name, "needs a look" and "best guess" flags, other suggested names |
| `Category` | stable id (one of 17 built-ins, or custom), display name (renamable), order |
| `Override` | something the user taught about a printed item: its category and optionally a better name |
| `LearnedStore` | a store the user identified that the directory doesn't know |
| `Budget` | a monthly limit, overall or per category |
| `TrainingExample` | what the personal model learned from an item, kept after its receipt is deleted |

### Rules the code keeps

- **Money is never invented.** If the total can't be read, the user is asked.
- **The printed total is what counts.** If items don't add up to it, Review
  says so but never changes either number
  ([`Money/MoneyRules.swift`](../MoneyLens/Money/MoneyRules.swift)).
- **Currencies are never mixed.** Totals are grouped per currency, and changing
  the default currency doesn't rewrite old receipts.
- **Deleting old photos keeps the receipts** and their amounts.
- **Deleting a category moves its items to Other**; nothing is cascade-deleted.
- **Category ids never change meaning** once shipped, because they're stored.

## Folder map

```
MoneyLens/
  App/          entry point, tab bar, navigation, demo data (-demoData)
  Capture/      VisionKit document scanner
  OCR/          Vision text recognition, image enhancement, brand lexicon
  Parsing/      rectangle detection, perspective correction, receipt parser, abbreviations
  Classify/     naming and categorization (see above), learning from corrections
  Money/        money parsing/formatting, totals, periods, budgets, trends, search
  Model/        SwiftData models, settings, CSV export
  Storage/      receipt image files and rotation
  Screens/      one SwiftUI view per screen
  Design/       "Sari-sari Warm" theme, Jost font, logo, illustrations
  Resources/    CoreML model, product catalog, abbreviation table, font
MoneyLensTests/     unit tests + real receipt photos (Fixtures/)
MoneyLensUITests/   scan-flow UI test
Training/           datasets and scripts that build the model, catalog and abbreviations
Tools/              renders the app icon from the SwiftUI logo
project.yml         XcodeGen spec the Xcode project is generated from
```

## Design

The look is "Sari-sari Warm": deep navy ink, mango yellow and coral on warm
cream, like a neighbourhood sari-sari store sign. Every colour has a light and
dark value, and tests check text contrast
([`Design/Theme.swift`](../MoneyLens/Design/Theme.swift),
[`MoneyLensTests/ThemeContrastTests.swift`](../MoneyLensTests/ThemeContrastTests.swift)).
Type is Jost, scaled with Dynamic Type. Spacing is on an 8-point grid.
