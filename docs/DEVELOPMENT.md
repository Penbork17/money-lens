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
| `MoneyLensTests` (118 tests) | money parsing and rules, receipt parser, abbreviations, name matching, classifier order, store directory, budgets, stats, search, CSV export, image rotation, theme contrast, plus the benchmarks in [BENCHMARKS.md](BENCHMARKS.md) |
| `MoneyLensUITests` | the scan → review flow. It picks the first photo in the simulator's library and expects a McDonald's receipt totalling 319.20, so it fails on a simulator without that photo. Use `-only-testing:MoneyLensTests` to skip it |

Run one suite in Xcode with the diamond next to its name, or all with
`Cmd+U`. Real receipt photos used by the tests are in
`MoneyLensTests/Fixtures/`.

## Accuracy

Benchmarks for the photo pipeline, short-form decoding and categories, with
results and caveats: [BENCHMARKS.md](BENCHMARKS.md). Headline (holdout data,
2026-11-29):

| | Before | After |
|---|---|---|
| Labelled lines found in receipt photos | 20.1% | 62.8% |
| Short forms fully decoded | 76.0% | 92.8% |
| Category right, typed lines | 84.8% | 90.2% |

Run them after any change to parsing, decoding or categorizing, and check
nothing dropped.

## Changing what the app knows

| To | Edit |
|---|---|
| Teach a new store chain | `MoneyLens/Classify/MerchantDirectory.swift` (add both the brand and the company name printed on its receipts) |
| Add a POS short form | `Training/abbreviations_*.csv`, then `python3 Training/merge_abbreviations.py` (don't copy short forms from the benchmark CSVs: it inflates the scores without helping new receipts) |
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
