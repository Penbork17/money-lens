# Money Lens — iOS Expense Tracker: Design

Date: 2026-10-13
Status: Final for approval
Author: discovery session (human partner + agent)

## 1. Intent & why

A fully local iPhone app that turns **one photo of a receipt** into
categorized line items and honest spending stats. Covers the full range of
Philippine household spending: groceries, restaurants, hardware, shops,
electronics and appliances, furniture, labor, hospital, and any service or
item. Everything runs on-device: no account, no network, no cloud.

The value is speed: one tap on the shutter, and the receipt becomes
structured spending the user can trust and correct.

v1 ships a **bundled, offline-trained CoreML text classifier** built from a
large curated dataset, with a learned-override dictionary on top that always
wins. Real corrections refine it over time (see §6a).

## 2. Goals

- One-shot capture: one image, one scan, no multi-page. Perspective-corrected before OCR.
- Extract **line items with their individual cost** when the receipt is itemized, plus receipt total and merchant.
- Support **non-itemized receipts** (labor, hospital, services) as a whole-receipt category + total.
- Categorize locally, with an **on-device learned-override dictionary that always wins** over the base classifier.
- Ship a **bundled CoreML text classifier**, trained offline from a curated dataset; refine it with real labeled data over time (§6a).
- Dashboard: expense list, spending totals/statistics, local history of scanned receipt images.
- Default currency **PHP (₱)**, stored per receipt, changeable in onboarding and Settings.
- History kept forever by default; Settings can cap/rotate images at 20–100.
- 100% on-device. No network calls of any kind.

## 3. Non-goals

- No cloud sync, accounts, or multi-device.
- No budgets/goals UI in v1.
- No family/shared tracking.

## 4. Anti-goals

- A classifier that miscategorizes silently with no correction path.
- Deleting receipt data or shrinking stats when images rotate out.
- Blocking the UI while OCR/classification runs.
- Inventing money: any amount that wasn't read must be prompted for, never fabricated.

## 5. Constraints

- **Platform**: iOS 17+, iPhone. SwiftUI + SwiftData.
- **On-device only**: Vision for text recognition, AVFoundation for capture, CoreML for the future classifier. No networking.
- **Design system**: see §9. User overrides are authoritative.
- **Efficiency**: minimum code; no wrappers, helper layers, or features not listed here. Standard Apple frameworks over new dependencies.

## 6. Architecture

Pipeline: **Capture → Correct → OCR → Parse → Classify → Review → Store → Dashboard**

- **Capture** — custom AVFoundation camera view. Live Vision rectangle
  detection overlay shows when the whole receipt is framed. User taps the
  shutter once. Single image only. A single **photo-library import** is also
  available (fallback, and the simulator's test path).
- **Correct** — crop to detected receipt and apply perspective correction
  (`CIPerspectiveCorrection`) before OCR. This is the largest accuracy win.
- **OCR** — Vision `RecognizeTextRequest` (accurate level) over the corrected image.
- **Parse** — turn OCR lines into a merchant, a total, and candidate line
  items; filter out non-item lines (VAT, subtotal, cash, change, total, etc.).
  Normalize `₱`, `P`, `PHP`, thousands separators. Parse branches:
  - **Itemized** (grocery, hardware, restaurant): produce `LineItem`s.
  - **Non-itemized** (labor, hospital, services): produce a receipt-level
    category + total, zero line items.
  The branch is chosen by whether plausible line items are found.
- **Classify** — a single `classify(name:) -> CategoryID` interface. v1 uses
  the bundled CoreML text classifier; the override dictionary always wins; a
  retrained `.mlmodel` drops in behind the same interface later.
- **Review** — one editable screen: line items (unit price, qty), category,
  merchant, printed total. Receipts with zero line items show a receipt-level
  category picker instead. This is the correction path and the
  unreadable-scan fallback.
- **Store** — SwiftData. Images saved as files in app storage.
- **Dashboard** — list + totals + history.

### 6a. Categorization model plan

- v1 ships a **bundled CreateML text classifier**, trained offline before release.
- Training data = a **large curated seed dataset of ~1,000–2,500 PH items**
  across the twelve categories, drafted by the builder and reviewed by the user.
- Each item is **auto-expanded into format variants** — case, brand prefixes,
  abbreviations, sizes/units, spacing — producing tens of thousands of labeled
  samples so the model generalizes beyond literal entries.
- Because it learns features, the model categorizes items it has never seen,
  unlike a keyword/list lookup that needs an exact match.
- The **override dictionary sits on top and always wins**.
- Real corrections are accumulated as labeled examples; a Settings export
  produces a CreateML-ready dataset to **retrain and sharpen the model** later.
- The classifier sits behind one interface; retraining swaps the `.mlmodel`
  without touching UI. No on-device retraining.

## 7. Data model (SwiftData)

- `Receipt` — `id`, `date`, `merchant` (parsed, editable), `total` (printed
  total, authoritative), `currencyCode` (locked at scan), `category: Category?`
  (receipt-level; used when non-itemized), `imageFilename: String?` (nil after
  rotation), `rawText: String`.
- `LineItem` — `id`, `name`, `quantity`, `unitPrice`, `category` (relation),
  `receipt` (relation). Line total = `unitPrice × quantity`, computed.
- `Category` — `id` (stable, what the classifier maps to), `name` (renameable),
  `isBuiltIn: Bool`, `order`.
- `Override` — `itemKey` (normalized item name), `category` (relation).

**Built-in categories (twelve)**: Groceries, Produce, Dining, Essentials,
Household, Hardware, Electronics & Appliances, Furniture, Health, Shopping,
Services, Other.

**Money rules**
- Dashboard total = `Receipt.total` (what was actually paid), not the line sum.
- Review shows the line sum next to the printed total when itemized; a mismatch
  is surfaced inline and non-blocking (*"Lines add to ₱X, receipt says ₱Y —
  fix?"*). It is never auto-reconciled.
- Currency is per receipt, locked at scan. Changing the Settings default never
  rewrites history.

**Category rules**
- The classifier maps only to the built-in twelve by stable `id`; rename is cosmetic.
- Non-itemized receipts carry one `Receipt.category`.
- Deleting a category reassigns its line items, receipts, and overrides to
  "Other" (never cascade-delete). New custom categories are manual-assignment only.

**Override rules**
- Scope: global by `itemKey` (lowercase, sizes/units/numbers stripped), so
  "shampoo 200ml" and "shampoo 400ml" match.
- Written automatically when a category is changed in Review and the change
  differs from the classifier's answer. Confirmation line: *"Remembered:
  shampoo → Essentials"* (no badge).
- Listed in Settings with swipe-to-delete. Always beats the classifier.

**Rotation**
- Deletes only the image **file** and sets `imageFilename = nil`. `Receipt` and
  its `LineItem`s stay, so stats remain truthful.

## 8. Screens

1. **Launch** — logo + app name only.
2. **Onboarding** — welcome + currency selection (₱ default). Minimal.
3. **Dashboard** — one bold number (total spent) + expense list + entry point to
   receipt-image history + subtle "Add manually". Stats: total, this month, by
   category, top merchants.
4. **Capture** — camera + live framing overlay + single shutter + photo-import option.
5. **Review/Edit** — itemized line items (unit price, qty, category), merchant,
   printed total, line-sum mismatch surfaced; **or** a receipt-level category
   picker when there are no line items.
6. **Unreadable recovery** — *"We couldn't read this one. Retake, or type it in."*
   Retake returns to Capture; manual entry takes merchant + total + category
   (+ optional items).
7. **Settings** — currency default, category management (rename/add/delete),
   override list (swipe-to-delete), history cap (forever / 20–100), export
   labeled dataset.

## 9. Design system (authoritative — user overrides)

Style: **Minimalism / Swiss** — geometric, grid-based, high contrast,
essential elements only. Mapped to Apple HIG.

### Color tokens
| Role | Hex | Use |
|------|-----|-----|
| `ink` | `#464B71` | Primary text, brand |
| `accent` | `#118AB2` | Interactive, links, active state |
| `mint` | `#7CD5C7` | Positive/highlight |
| `base` | `#F2F2ED` | Background |

- No gradients. No "tailwind blue" (#3B82F6 / #1E40AF etc.).
- Danger/destructive color is not in the palette — **builder decision**, derive
  an accessible red tuned to `base`. (My call, flagged.)
- Secondary text = `ink` at reduced opacity, still ≥ 4.5:1 on `base`.

### Typography
- **Jost** throughout.
- **One bold element per view** — either one title or one number, never both,
  never multiple. Everything else regular/medium weight.
- No heading tabs / segmented controls used as section headers.

### Layout
- **Strict 8pt grid.** Spacing is hierarchical, not uniform: 8 within a group,
  16–24 between groups, 32+ between sections.
- No horizontal scrolling anywhere.
- Safe-area checks on smallest and largest iPhone sizes.
- No border cards: separate content with spacing and typography, not boxes.
- No badges. No emojis anywhere (UI, copy, or icons).

### Components & states
- **Skeleton loading** states for the list and stats (stable skeletons for real waits; no flash for instant work).
- **Hover/press states** on all interactive elements (150–300ms, subtle).
- **Keyboard-safe forms** — content scrolls above the keyboard; CTA stays reachable.
- Touch targets ≥ 44pt.
- Native, human copy. Direct onboarding. No jargon.
- Respect reduced motion.

## 10. Decided during discovery (calls to check while reading)

1. **Taxonomy**: twelve built-in categories spanning goods and services. *User confirmed.*
2. **Service receipts** (labor, hospital, services): whole-receipt category +
   total, zero line items. *My call (user delegated).*
3. **Categorization**: v1 ships a trained CreateML classifier built from a large
   curated dataset; real corrections refine it later (§6a). *User's call.*
4. **Money**: unit price + qty; printed total is authoritative; mismatches
   surfaced, never auto-reconciled. Unreadable scans prompt the user. *My call.*
5. **Overrides**: global by normalized name, auto-written on correction,
   visible/reversible in Settings. *My call.*
6. **Currency**: stored per receipt, locked at scan. *My call.*
7. **Categories** editable; classifier maps built-in twelve by stable id; delete
   reassigns to "Other". *My call.*
8. **Rotation** deletes image files only, keeps data. *User's call.*
9. **Onboarding** = welcome + currency only. *User's call.*
10. **Merchant** parsed, editable after capture. *User's call.*
11. **Photo-library import** in scope (fallback + simulator test path). *My call.*

## 11. Risks

- **Accuracy rides on the curated dataset's breadth and labeling quality**, and
  the twelve-class label set raises the bar. The override dictionary and
  ongoing real-data refinement are the mitigation.
- **PH receipt OCR variance** — formats vary widely by store type; parse rules
  will need real sample receipts to harden.
- **Danger color** must be derived and checked for contrast on `base`.

## 12. Open questions left to the builder

- Concrete PH receipt parse rules (needs sample receipts across store types).
- Curated seed dataset content (~1,000–2,500 PH items) and category mapping —
  user reviews before training.
- Variant-expansion rules (abbreviations, sizes, brand prefixes) and the
  augmentation count target.
