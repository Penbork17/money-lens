# Money Lens

**Every resibo, sorted.** Money Lens is an iPhone expense tracker built for
Philippine receipts. Take one photo of a receipt and it reads the store, every
item and the total, works out what garbled receipt names like
`JnJDwbryBlbryChsCk` mean ("Jack n Jill Dewberry Blueberry Cheesecake"), and
files each item under a spending category.

Everything runs on the phone: no account, no internet, no cloud.

<p>
  <img src="docs/images/home.png" width="200" alt="Home: total spent this month and spending by category">
  <img src="docs/images/review.png" width="200" alt="Review: a decoded receipt line with its category">
  <img src="docs/images/receipts.png" width="200" alt="Receipts: searchable list of scanned receipts">
  <img src="docs/images/insights.png" width="200" alt="Insights: six months of spending by category">
</p>

## Team

<!-- Fill in your course and group members. -->

| | |
|---|---|
| Course | _TBD_ |
| Members | _TBD_ |

## What it does

- **Scan a receipt** with the camera (iOS document scanner: edge detection,
  perspective correction) or pick a photo from your library.
- **Reads the receipt on-device** with Apple's Vision text recognition, then
  finds the store, the line items with prices, and the printed total.
- **Decodes point-of-sale short forms** (`SFGRD` → Safeguard, `Ckn Snd` →
  Chicken Sandwich) using a table of ~420 abbreviations and a catalog of
  full product names.
- **Sorts every item into one of 17 categories** (Groceries, Dining,
  Transport & Fuel, Bills & Load, Health & Pharmacy, ...) using store rules
  for ~280 Philippine chains, a keyword map, and a bundled CoreML model.
- **Learns from your corrections.** Fix a name or category once and the app
  remembers it for every future receipt.
- **Shows where your money went:** totals by week/month/year, category
  breakdown, six-month trends, monthly budgets, and search.
- **Exports to CSV** for Excel or Google Sheets.

How well does it work? On receipt lines kept out of the app's data it decodes
**92.8%** of short-form names fully and picks the right category **90.2%** of
the time. See [docs/BENCHMARKS.md](docs/BENCHMARKS.md) for how this is
measured and its caveats.

## Try it on your Mac (5 minutes)

You need a Mac with **Xcode** (built and tested with Xcode 26.5; get it free
from the Mac App Store).

1. Clone the repo:
   ```bash
   git clone https://github.com/Penbork17/money-lens.git
   cd money-lens
   ```
2. Open `MoneyLens.xcodeproj` in Xcode.
3. At the top of the Xcode window, pick an iPhone simulator (e.g. *iPhone 17
   Pro*) next to the **MoneyLens** scheme.
4. Press **Run** (▶ or `Cmd+R`). The app opens in the simulator.

**See it with sample data:** in Xcode choose *Product → Scheme → Edit
Scheme… → Run → Arguments*, add `-demoData` under *Arguments Passed On
Launch*, and run again. It fills an empty app with 15 realistic Philippine
receipts. (To start over, delete the app from the simulator: long-press its
icon → Remove App.)

**Scan a receipt in the simulator:** the simulator has no camera, so drag a
receipt image from Finder onto the simulator window (it goes into Photos),
then in the app tap **Scan → Choose from Photos**. Sample receipts are in
`MoneyLensTests/Fixtures/Receipts/`.

**On your own iPhone:** see
[Running on an iPhone](docs/DEVELOPMENT.md#running-on-an-iphone).

## Documentation

| Doc | For |
|---|---|
| [User guide](docs/USER_GUIDE.md) | Using the app, screen by screen |
| [Architecture](docs/ARCHITECTURE.md) | How a photo becomes categorized spending, and where the code lives |
| [Development](docs/DEVELOPMENT.md) | Building, testing, running on a device |
| [Benchmarks](docs/BENCHMARKS.md) | How accuracy is measured, current scores, known gaps |
| [Training/README.md](Training/README.md) | Rebuilding the classifier and its data |
| [docs/superpowers/](docs/superpowers/) | The original design spec and build plan (historical; the app has grown since) |

## Tech

Swift, SwiftUI, SwiftData, Vision, VisionKit, Core Image, CoreML (trained
with CreateML), XCTest. iOS 17+. No third-party dependencies.
