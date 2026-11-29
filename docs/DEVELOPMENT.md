# Development

## Requirements

- A Mac with **Xcode 26** (tested with 26.5). The app targets iOS 17+.
- Optional: [XcodeGen](https://github.com/yonaskolb/XcodeGen)
  (`brew install xcodegen`), only if you add, remove or rename files (see
  below).
- Optional: Python 3, only to rebuild the training data.

There are no package dependencies to install.

## Build and run

Open `MoneyLens.xcodeproj`, pick an iPhone simulator, press **Run**. Details
and demo data: [README](../README.md#try-it-on-your-mac-5-minutes).

From the terminal:

```bash
make build
```

```bash
make test
```

Both default to the *iPhone 17 Pro* simulator. If you don't have it, list
yours with `xcrun simctl list devices available` and pass one:

```bash
make test SIM='platform=iOS Simulator,name=iPhone 16'
```

### The Xcode project is generated

`project.yml` is the source of truth for targets, settings and the
`Info.plist`. `MoneyLens.xcodeproj` is generated from it by XcodeGen and
committed so you can open it without installing anything.

If you add, remove or rename a source file, or change a build setting, edit
`project.yml` (for settings) and run:

```bash
make generate
```

Then commit both `project.yml` and the regenerated `MoneyLens.xcodeproj`.
Changes made only in Xcode's project editor are lost the next time someone
regenerates.

## Running on an iPhone

1. Connect the iPhone with a cable and trust the Mac.
2. In Xcode, select the **MoneyLens** target → **Signing & Capabilities**.
3. Set **Team** to your Apple ID (*Add an Account…* if needed; a free Apple ID
   works).
4. Change **Bundle Identifier** from `com.moneylens.app` to something unique,
   e.g. `com.yourname.moneylens`. Each person needs their own.
5. Pick your iPhone as the run destination and press **Run**.
6. First time only: on the iPhone, turn on *Settings → Privacy & Security →
   Developer Mode* (it restarts), and trust your developer certificate under
   *Settings → General → VPN & Device Management*.

With a free Apple ID the app stops opening after 7 days; run it from Xcode
again to renew.

Don't commit your Team or bundle id change (`git checkout MoneyLens.xcodeproj`
to undo it before committing), or everyone else's signing breaks.

## Tests

| Suite | Covers |
|---|---|
| `MoneyLensTests` (115 tests) | money parsing and rules, receipt parser, abbreviations, name matching, classifier order, store directory, budgets, stats, search, CSV export, image rotation, theme contrast |
| `MoneyLensUITests` | the scan → review flow. It picks the first photo in the simulator's library and expects a McDonald's receipt totalling 319.20, so it fails on a simulator without that photo. Use `-only-testing:MoneyLensTests` to skip it |

Run one suite in Xcode with the diamond next to its name, or all with
`Cmd+U`. Real receipt photos used by the tests are in
`MoneyLensTests/Fixtures/`.

## Accuracy

Two tests run real receipt text through the full app pipeline (decode, name,
categorize) and print a score:

| Test | Data | Score (2026-11-29) |
|---|---|---|
| `ReceiptAbbreviationTests.testRealReceiptLinesAreCategorized` | 43 lines from `Fixtures/Receipts` | 43/43 (these photos guided which brands to add, so this checks coverage, not generalization) |
| `HoldoutEvalTests` | 164 lines from `Fixtures/HoldoutReceipts`, never used for training | **83.5%** honest score when measured under the leak guard; 84.8% today |

The holdout score went from 61.0% to 83.5% with the product catalog and
store weighting. After that honest measurement, data from those photos was
added to the app, so today's 84.8% is optimistic. For a new honest number,
collect fresh receipt photos and don't add their products to the training
data. The full story is in [Training/README.md](../Training/README.md).

To see the scores:

```bash
xcodebuild test -scheme MoneyLens -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:MoneyLensTests/HoldoutEvalTests -only-testing:MoneyLensTests/ReceiptAbbreviationTests 2>&1 | grep -E 'HOLDOUT categories|real-receipt accuracy'
```

## Changing what the app knows

| To | Edit |
|---|---|
| Teach a new store chain | `MoneyLens/Classify/MerchantDirectory.swift` (add both the brand and the company name printed on its receipts) |
| Add a POS short form | `Training/abbreviations_*.csv`, then `python3 Training/merge_abbreviations.py` |
| Add products | `Training/seed_additions_*.csv`, then rebuild the catalog and retrain ([Training/README.md](../Training/README.md)) |
| Add a sure-fire keyword | `MoneyLens/Classify/KeywordItemClassifier.swift` |
| Help OCR read a brand | `MoneyLens/OCR/ReceiptLexicon.swift` |

After any of these, run the tests and check the accuracy scores didn't drop.

## Demo data

Launching with `-demoData` (Debug builds only) fills an empty store with 15
receipts from [`App/DemoData.swift`](../MoneyLens/App/DemoData.swift). They
are categorized by the real pipeline, so they show what the classifier
actually does.

## Troubleshooting

- **"Unable to find a destination matching…"**: that simulator isn't
  installed. Pick another, or add one in *Xcode → Settings → Components*.
- **Signing errors on a device**: set your own Team and a unique bundle id
  (above).
- **A file you added isn't in the app**: run `make generate`.
- **The app shows old data**: delete it from the simulator (long-press →
  Remove App) and run again.
