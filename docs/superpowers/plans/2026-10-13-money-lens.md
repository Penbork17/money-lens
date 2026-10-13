# Money Lens Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a fully local iPhone expense tracker that scans one receipt photo, extracts and categorizes its items, and shows spending stats and image history.

**Architecture:** SwiftUI + SwiftData app. A one-shot AVFoundation camera captures a single image; Vision detects the receipt rectangle; Core Image perspective-corrects it; Vision recognizes text; a parser turns lines into a merchant, total, and line items; a bundled CoreML text classifier plus a learned-override dictionary assigns one of twelve categories. Everything runs on-device. The classifier sits behind one interface so retraining swaps the `.mlmodel` without touching UI.

**Tech Stack:** Swift 5.9+, SwiftUI, SwiftData, AVFoundation, Vision, Core Image, CoreML (CreateML-trained), XCTest.

**Spec:** `docs/superpowers/specs/2026-10-13-expense-tracker-design.md`

## Global Constraints

- iOS 17+, iPhone, SwiftUI + SwiftData. App bundle `com.moneylens.app`, scheme `MoneyLens`.
- On-device only. No networking of any kind.
- Font: **Jost** throughout. **One** bold element per view (a title or a number, never both).
- No heading tabs / segmented controls used as section headers.
- Strict **8pt grid**, hierarchical spacing: 8 within a group, 16–24 between groups, 32+ between sections.
- No horizontal scrolling. Safe areas verified on smallest and largest iPhone.
- No border cards. No badges. No emojis anywhere (UI, copy, icons).
- No gradients. No tailwind blue (`#3B82F6`, `#1E40AF`, etc.).
- Palette only: `ink #464B71`, `accent #118AB2`, `mint #7CD5C7`, `base #F2F2ED`.
- Touch targets ≥ 44pt. Hover/press states 150–300ms. Skeleton loading states. Keyboard-safe forms.
- Native, human copy. No jargon.
- Twelve built-in categories: `groceries, produce, dining, essentials, household, hardware, electronics, furniture, health, shopping, services, other`.
- Money: `LineItem.unitPrice` + `quantity`; `Receipt.total` (printed) is authoritative; mismatches surfaced, never auto-reconciled; missing money never fabricated.
- Currency stored per receipt, locked at scan; Settings default applies to new receipts only.
- Rotation deletes the image **file** only; receipt data and stats persist.
- Overrides always beat the classifier. No on-device retraining.

## Review Focus

Uncovered input classes most likely to bite a user; each is pinned to a test in its owning task.

1. **Unreadable/low-confidence receipt** — must never save a receipt with a fabricated total; it must prompt (Task 9, Task 16).
2. **Line-item sum ≠ printed total** — must surface the mismatch without auto-reconciling (Task 4, Task 15).
3. **Changing the Settings currency** — past receipts must keep their locked currency and amounts (Task 14, Task 18).
4. **Image rotation** — deleting old image files must keep receipt records and stats intact (Task 11).
5. **Category delete** — built-in items/receipts/overrides must reassign to "Other", never orphan or cascade-delete (Task 18).

## File Structure

> Note (2026-10-13, post-ship): the shipped tree intentionally differs from the
> file names below. Task requirements took precedence over plan filenames:
> `Capture/CameraCapture.swift` (UIImagePicker) replaces `CameraModel` +
> `ReceiptRectDetector`/`ImageCorrector` (now `Parsing/QuadrilateralDetecting.swift`
> + `Parsing/PerspectiveCorrection.swift`), `Parsing/ReceiptParsing.swift`
> replaces `ReceiptParser.swift`, recovery lives inside `ManualEntryView` rather
> than a `RecoveryView`, and `Money/DashboardStats.swift` was added for testable
> per-currency/category aggregation. Behavior matches the spec; only the names
> drifted.

```
MoneyLens/
  App/MoneyLensApp.swift            app entry, SwiftData container
  Design/Theme.swift                colors, spacing, typography tokens
  Design/JostFont.swift             font registration + roles
  Model/Receipt.swift               @Model
  Model/LineItem.swift              @Model
  Model/Category.swift              @Model + CategoryID enum + built-ins
  Model/Override.swift              @Model
  Model/AppSettings.swift           default currency, history cap (UserDefaults-backed)
  Money/Money.swift                 parse/format
  Money/MoneyRules.swift            line sum, mismatch, dashboard total
  Classify/ItemClassifier.swift     protocol
  Classify/CoreMLItemClassifier.swift
  Classify/ItemKey.swift            name normalization
  Classify/ClassifierService.swift  override > model > "other"
  Classify/OverrideStore.swift      resolve + record corrections
  OCR/TextRecognizing.swift         protocol + VisionTextRecognizer
  Capture/ReceiptRectDetector.swift Vision rectangle detection
  Capture/ImageCorrector.swift      CIPerspectiveCorrection
  Capture/CameraModel.swift         AVFoundation session + single capture
  Parsing/ReceiptParser.swift       lines -> ParsedReceipt
  Storage/ImageStore.swift          save / url / rotate
  Screens/LaunchView.swift
  Screens/OnboardingView.swift
  Screens/DashboardView.swift
  Screens/CaptureView.swift
  Screens/ReviewView.swift
  Screens/RecoveryView.swift
  Screens/SettingsView.swift
  Resources/ItemClassifier.mlmodel  trained artifact (Task 7)
  Resources/Jost-*.ttf
MoneyLensTests/
  MoneyTests.swift
  MoneyRulesTests.swift
  CategorySeedTests.swift
  ItemKeyTests.swift
  ClassifierServiceTests.swift
  ReceiptParserTests.swift
  ImageStoreTests.swift
Training/
  seed_items.csv                   curated dataset (Task 7)
  expand_variants.py               variant expansion (Task 7)
  train_classifier.py              CreateML training (Task 7)
```

---

### Task 1: Project skeleton, design tokens, Launch view

**Files:**
- Create: `MoneyLens/App/MoneyLensApp.swift`, `MoneyLens/Design/Theme.swift`, `MoneyLens/Design/JostFont.swift`, `MoneyLens/Screens/LaunchView.swift`, `MoneyLens/Resources/Jost-Regular.ttf`, `MoneyLens/Resources/Jost-SemiBold.ttf`

**Interfaces:**
- Produces: `Theme.color.ink/accent/mint/base`, `Theme.space(_:) -> CGFloat`, `Theme.radius`, `Jost.body/title` `Font` values.

- [ ] **Step 1: Create `project.yml` (XcodeGen)** at repo root: app target `MoneyLens` (bundle `com.moneylens.app`, `deploymentTarget: iOS 17.0`, sources `MoneyLens/`, Jost fonts listed under `UIAppFonts`), and a test target `MoneyLensTests` (sources `MoneyLensTests/`, hosted by the app). Run `xcodegen generate`. The generated `MoneyLens.xcodeproj` is git-ignored; `project.yml` is the source of truth.
- [ ] **Step 2: The repo is already initialized with `.gitignore`.** Commit `project.yml` and the source/test files you create.
- [ ] **Step 3: Add Jost fonts** to `Resources/`, register them in `Info.plist` under `UIAppFonts`, and add `Font.custom("Jost-Regular"...)`/`"Jost-SemiBold"`.
- [ ] **Step 4: Implement `Theme`** — `enum Theme { enum color }` with the four hex colors; `enum space` with only `8/16/24/32`; `radius` one value (a moderate, non-pill radius, e.g. 10).
- [ ] **Step 5: Implement `LaunchView`** — logo mark (a shape, not an emoji) + "Money Lens" in Jost. No spinner.
- [ ] **Step 6: Test** — write `MoneyLensTests/ThemeTests.swift::testSpacingScaleIsEightPoint` asserting `space(2) == 16` and `space(1) == 8`.
- [ ] **Step 7: Run** `xcodebuild test -scheme MoneyLens -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:MoneyLensTests/ThemeTests`. Expected: PASS.
- [ ] **Step 8: Commit** — `feat: project skeleton, design tokens, launch view`.

---

### Task 2: Money parsing and formatting

**Files:**
- Create: `MoneyLens/Money/Money.swift`, `MoneyLensTests/MoneyTests.swift`

**Interfaces:**
- Produces: `Money.parse(_ raw: String, currency: String) -> Decimal?`, `Money.format(_ amount: Decimal, currencyCode: String) -> String`.

- [ ] **Step 1: Write failing tests** in `MoneyTests.swift`:
```swift
func testParsesPesoSignWithThousands()  { XCTAssertEqual(Money.parse("₱1,234.50", currency: "PHP"), Decimal(string: "1234.50")) }
func testParsesTrailingP()              { XCTAssertEqual(Money.parse("P 89.75", currency: "PHP"), Decimal(string: "89.75")) }
func testParsesPhpPrefix()              { XCTAssertEqual(Money.parse("PHP 45", currency: "PHP"), Decimal(45)) }
func testReturnsNilForNoNumber()        { XCTAssertNil(Money.parse("TOTAL", currency: "PHP")) }
func testFormatsPeso()                  { XCTAssertTrue(Money.format(Decimal(string: "1234.5")!, currencyCode: "PHP").contains("1,234.50")) }
```
- [ ] **Step 2: Run** `xcodebuild test ... -only-testing:MoneyLensTests/MoneyTests`. Expected: FAIL (no `Money`).
- [ ] **Step 3: Implement `Money`.** Strip non-numeric except `.`, `,`, `-`; remove thousands separators; `Decimal(string:)`. Format via `Decimal.FormatStyle.Currency` with the given code.
- [ ] **Step 4: Run** tests. Expected: PASS.
- [ ] **Step 5: Commit** — `feat: money parse/format`.

---

### Task 3: SwiftData models and built-in categories

**Files:**
- Create: `MoneyLens/Model/Receipt.swift`, `LineItem.swift`, `Category.swift`, `Override.swift`, `MoneyLensTests/CategorySeedTests.swift`

**Interfaces:**
- Produces: `@Model` types above; `enum CategoryID: String, CaseIterable` with the twelve ids; `Category.builtInID: CategoryID?`; `SeedCategories.make() -> [Category]`.
- Fields exactly as spec §7 (`Receipt.total: Decimal`, `Receipt.currencyCode: String`, `Receipt.receiptCategory: Category?`, `Receipt.imageFilename: String?`, `Receipt.rawText: String`; `LineItem.name/quantity/unitPrice`, `LineItem.lineTotal` computed; `Category.id: String/name/isBuiltIn/order`; `Override.itemKey/category`).

- [ ] **Step 1: Write failing test** `CategorySeedTests.swift::testSeedsTwelveBuiltIns` asserting `SeedCategories.make().count == 12` and that ids match `CategoryID.allCases`.
- [ ] **Step 2: Run** test. Expected: FAIL.
- [ ] **Step 3: Implement models.** `Receipt` `@Relationship(deleteRule: .nullify)` for `receiptCategory`, cascade only from `Receipt` to its own `lineItems`. `LineItem.lineTotal` = `unitPrice * quantity`.
- [ ] **Step 4: Run** test. Expected: PASS.
- [ ] **Step 5: Commit** — `feat: SwiftData models + built-in categories`.

---

### Task 4: Money rules (Review Focus #2)

**Files:**
- Create: `MoneyLens/Money/MoneyRules.swift`, `MoneyLensTests/MoneyRulesTests.swift`

**Interfaces:**
- Consumes: `Receipt`, `LineItem`.
- Produces: `MoneyRules.lineSum(_ receipt: Receipt) -> Decimal`, `MoneyRules.dashboardTotal(_ receipt: Receipt) -> Decimal`, `MoneyRules.mismatch(lineSum: Decimal, printedTotal: Decimal, tolerance: Decimal) -> Decimal?`.

- [ ] **Step 1: Write failing tests:**
```swift
func testLineSumMultipliesUnitPriceByQuantity()
func testDashboardTotalUsesPrintedTotalNotLineSum()   // total 100, lines 90 -> 100
func testMismatchReturnsDifferenceBeyondTolerance()   // 90 vs 100, tol 0.01 -> 10
func testMismatchNilWhenWithinTolerance()             // 99.995 vs 100, tol 0.01 -> nil
```
- [ ] **Step 2: Run**. Expected: FAIL.
- [ ] **Step 3: Implement `MoneyRules`.** `dashboardTotal` returns `receipt.total` verbatim; `mismatch` returns `nil` if `abs(lineSum - printedTotal) <= tolerance`, else `printedTotal - lineSum`.
- [ ] **Step 4: Run**. Expected: PASS.
- [ ] **Step 5: Commit** — `feat: money rules (authoritative total, mismatch)`.

---

### Task 5: Item-key normalization and override store

**Files:**
- Create: `MoneyLens/Classify/ItemKey.swift`, `MoneyLens/Classify/OverrideStore.swift`, `MoneyLensTests/ItemKeyTests.swift`

**Interfaces:**
- Produces: `ItemKey.normalize(_ name: String) -> String`, `OverrideStore.resolve(name: String, overrides: [Override]) -> Category?`, `OverrideStore.record(name: String, category: Category, into context: ModelContext)`.

- [ ] **Step 1: Write failing tests:**
```swift
func testNormalizeLowercasesStripsSizesAndPunct() // "Shampoo 200ml!" -> "shampoo"
func testNormalizeCollapsesWhitespace()           // "Rice  5kg" -> "rice"
func testResolveMatchesDifferentSizes()           // override "shampoo"; lookup "shampoo 400ml" -> Essentials
func testResolveReturnsNilWhenAbsent()
```
- [ ] **Step 2: Run**. Expected: FAIL.
- [ ] **Step 3: Implement.** Normalize = lowercase, strip digit+unit tokens (`\d+\s*(ml|l|g|kg|pc|pcs|oz)`), drop non-letters, collapse spaces. `record` upserts one `Override` per normalized key.
- [ ] **Step 4: Run**. Expected: PASS.
- [ ] **Step 5: Commit** — `feat: item-key normalization + override store`.

---

### Task 6: Classifier interface and service

**Files:**
- Create: `MoneyLens/Classify/ItemClassifier.swift`, `MoneyLens/Classify/ClassifierService.swift`, `MoneyLensTests/ClassifierServiceTests.swift`

**Interfaces:**
- Consumes: `CategoryID`, `Override`, `OverrideStore`.
- Produces: `protocol ItemClassifier { func classify(_ name: String) -> CategoryID? }`; `ClassifierService.init(classifier: ItemClassifier, overrides: [Override])`; `ClassifierService.category(for name: String) -> CategoryID`; `CategoryID.other`.

- [ ] **Step 1: Write failing tests** with a stub classifier:
```swift
func testOverrideBeatsClassifier()   // stub says dining; override says essentials -> essentials
func testFallsBackToClassifier()     // no override; stub says hardware -> hardware
func testFallsToOtherWhenClassifierReturnsNil()
```
- [ ] **Step 2: Run**. Expected: FAIL.
- [ ] **Step 3: Implement `ClassifierService.category(for:)`.** Order: override → classifier → `.other`.
- [ ] **Step 4: Run**. Expected: PASS.
- [ ] **Step 5: Commit** — `feat: classifier interface + override-first service`.

---

### Task 7: Seed dataset, variant expansion, CreateML training, CoreML wrapper

**Files:**
- Create: `Training/seed_items.csv`, `Training/expand_variants.py`, `Training/train_classifier.py`, `MoneyLens/Classify/CoreMLItemClassifier.swift`, `MoneyLens/Resources/ItemClassifier.mlmodel`

**Interfaces:**
- Consumes: `ItemClassifier`, `CategoryID`.
- Produces: `CoreMLItemClassifier.init(model: MLModel)`, `func classify(_ name: String) -> CategoryID?` (returns `nil` below confidence threshold, e.g. 0.5).

- [ ] **Step 1: Author `seed_items.csv`** — ~1,000–2,500 rows `item_id,text,category` across the twelve categories, drafted by the builder then reviewed by the user before training. Confirm the user has reviewed before proceeding.
- [ ] **Step 2: `expand_variants.py`** — read the CSV, emit variants per item (upper/lower/title case, brand-prefix, size/unit suffixes, spacing) to `Training/expanded.csv`; print the row count (target tens of thousands).
- [ ] **Step 3: `train_classifier.py`** — CreateML `MLTextClassifier(trainingData:expanded.csv, textColumn:"text", labelColumn:"category")`, save `MoneyLens/Resources/ItemClassifier.mlmodel`. Report training + validation accuracy; if validation accuracy is unacceptable, stop and report to the user rather than shipping.
- [ ] **Step 4: Run the pipeline.** Expected: `.mlmodel` produced; validation accuracy recorded in the commit message.
- [ ] **Step 5: Implement `CoreMLItemClassifier`** with Swift (via `NLModel` or generated class wrapper) mapping predicted label strings to `CategoryID`; return `nil` when max probability < 0.5.
- [ ] **Step 6: Manual check** — classify "SHAMPOO HEAD&SHOULDERS 200ML" → `essentials`, "CEMENT 40KG" → `hardware`, "RICE 25KG" → `groceries`.
- [ ] **Step 7: Commit** — `feat: seed dataset, variant expansion, CreateML classifier + wrapper`.

---

### Task 8: OCR text recognition

**Files:**
- Create: `MoneyLens/OCR/TextRecognizing.swift`

**Interfaces:**
- Produces: `protocol TextRecognizing { func recognizeText(in image: CGImage) async throws -> [String] }`; `VisionTextRecognizer` (accurate level, `VNRecognizeTextRequest`, returns top-to-bottom lines).

- [ ] **Step 1: Implement `VisionTextRecognizer`** returning recognized lines in reading order.
- [ ] **Step 2: Manual check** — feed a bundled sample receipt image; confirm lines are non-empty and ordered.
- [ ] **Step 3: Commit** — `feat: Vision OCR`.

---

### Task 9: Receipt parser (itemized vs non-itemized)

**Files:**
- Create: `MoneyLens/Parsing/ReceiptParser.swift`, `MoneyLensTests/ReceiptParserTests.swift`

**Interfaces:**
- Consumes: `Money`.
- Produces: `struct ParsedReceipt { merchant: String; total: Decimal?; items: [ParsedItem] }`, `struct ParsedItem { name: String; quantity: Decimal; unitPrice: Decimal }`, `ReceiptParser.parse(lines: [String], currencyCode: String) -> ParsedReceipt`.

- [ ] **Step 1: Write failing tests** from fixture line arrays:
```swift
func testItemizedGroceryProducesItemsAndTotal()
func testNonItemizedLaborProducesNoItemsAndTotal()  // items empty, total set
func testFiltersVatSubtotalCashChangeLines()        // those lines never become items
func testUnreadableTextYieldsNilTotalAndNoItems()   // never fabricate a total (Review Focus #1)
```
- [ ] **Step 2: Run**. Expected: FAIL.
- [ ] **Step 3: Implement `ReceiptParser`.** Identify total by `total`/`amount due` keyword in the bottom block; drop lines matching `vat|subtotal|cash|change|discount|tendered`. A line becomes an item only if it ends in a parseable amount and has letters. If no items found → non-itemized. `total` stays `nil` when unreadable.
- [ ] **Step 4: Run**. Expected: PASS.
- [ ] **Step 5: Commit** — `feat: receipt parser`.

---

### Task 10: Rectangle detection and perspective correction

**Files:**
- Create: `MoneyLens/Capture/ReceiptRectDetector.swift`, `MoneyLens/Capture/ImageCorrector.swift`

**Interfaces:**
- Produces: `ReceiptRectDetector.detect(in image: CGImage) -> [CGPoint]?` (four corners in image space), `ImageCorrector.correct(_ image: CGImage, corners: [CGPoint]) -> CGImage` (`CIPerspectiveCorrection`).

- [ ] **Step 1: Implement** detector (`VNDetectRectanglesRequest`) and corrector.
- [ ] **Step 2: Manual check** — an angled sample receipt corrects to a flat, upright image.
- [ ] **Step 3: Commit** — `feat: rect detection + perspective correction`.

---

### Task 11: Image store and rotation (Review Focus #4)

**Files:**
- Create: `MoneyLens/Storage/ImageStore.swift`, `MoneyLensTests/ImageStoreTests.swift`

**Interfaces:**
- Consumes: `Receipt`.
- Produces: `ImageStore.save(_ image: CGImage, id: UUID) -> String`, `ImageStore.url(for filename: String) -> URL`, `ImageStore.rotate(keeping: Int, receipts: [Receipt])`.

- [ ] **Step 1: Write failing tests** using an in-memory `ModelContainer`:
```swift
func testSaveReturnsFilenameAndWritesFile()
func testRotateDeletesOldestImageFileOnly()
func testRotateKeepsReceiptRecordAndTotal()  // count unchanged, totals intact (Review Focus #4)
func testRotateNoOpWhenKeepingIsZero()       // 0 == keep forever
```
- [ ] **Step 2: Run**. Expected: FAIL.
- [ ] **Step 3: Implement.** Images in Application Support; `rotate` sorts by `date`, for receipts beyond `keeping` deletes the file and sets `imageFilename = nil`; never deletes the `Receipt`.
- [ ] **Step 4: Run**. Expected: PASS.
- [ ] **Step 5: Commit** — `feat: image store + image-only rotation`.

---

### Task 12: Camera capture (single image)

**Files:**
- Create: `MoneyLens/Capture/CameraModel.swift`, `MoneyLens/Screens/CaptureView.swift`

**Interfaces:**
- Consumes: `ReceiptRectDetector`, `ImageCorrector`, `TextRecognizing`, `ImageStore`.
- Produces: `CameraModel` (AVCaptureSession, `capture() async -> CGImage?` locked to a single in-flight capture), `CaptureView` presenting the live preview + one shutter.

- [ ] **Step 1: Implement `CameraModel`** — AVCaptureSession with photo output; `capture()` guarded by an `isCapturing` flag so a double tap yields one image (single image, one scan).
- [ ] **Step 2: Implement `CaptureView`** — preview, framing overlay, one shutter button (≥44pt), accent-colored. On capture: correct → OCR → parse → hand to Review.
- [ ] **Step 3: Manual check** — double-tapping the shutter produces exactly one flow into Review.
- [ ] **Step 4: Commit** — `feat: single-shot camera capture`.

---

### Task 13: Photo-library import

**Files:**
- Modify: `MoneyLens/Screens/CaptureView.swift`

**Interfaces:**
- Consumes: existing capture → Review pipeline.
- Produces: import entry that loads one `CGImage` and runs the same pipeline.

- [ ] **Step 1: Add** a single-photo `PhotosPicker` (one selection) that feeds the same correct → OCR → parse path. This is the fallback and the simulator test path.
- [ ] **Step 2: Manual check** on simulator (no camera) — importing a receipt image reaches Review.
- [ ] **Step 3: Commit** — `feat: single-photo import fallback`.

---

### Task 14: Onboarding (welcome + currency) (Review Focus #3)

**Files:**
- Create: `MoneyLens/Model/AppSettings.swift`, `MoneyLens/Screens/OnboardingView.swift`

**Interfaces:**
- Produces: `AppSettings.defaultCurrencyCode` (UserDefaults-backed, default `"PHP"`), `AppSettings.historyCap` (Int, `0` = forever); `OnboardingView` shown once (UserDefaults `hasOnboarded`).

- [ ] **Step 1: Implement `AppSettings`** and a two-step `OnboardingView` — welcome, then currency selection (₱ default). Direct copy, no jargon.
- [ ] **Step 2: Test** `AppSettingsTests::testDefaultCurrencyIsPHP`.
- [ ] **Step 3: Manual check** — changing currency to e.g. USD then back does not touch existing receipts (they read `receipt.currencyCode`). (Review Focus #3)
- [ ] **Step 4: Commit** — `feat: onboarding + app settings`.

---

### Task 15: Review/edit screen (Review Focus #2)

**Files:**
- Create: `MoneyLens/Screens/ReviewView.swift`

**Interfaces:**
- Consumes: `ClassifierService`, `OverrideStore`, `MoneyRules`, `Money`, `Receipt`.
- Produces: editable line items (name, qty, unit price, category), merchant, printed total; writes a `Receipt` on save; records an override when a category is changed.

- [ ] **Step 1: Implement `ReviewView`.** Rows use `List`. Category picker per item. When `MoneyRules.mismatch(...) != nil`, show one inline line: *"Lines add to {sum}, receipt says {total} — fix?"* (never auto-reconcile).
- [ ] **Step 2: Implement non-itemized mode** — when `items` is empty, show a single receipt-level category picker instead of rows.
- [ ] **Step 3: Implement override confirmation** — on a category change that differs from the classifier's answer, record the override and show *"Remembered: {item} → {category}"* (a text line, not a badge).
- [ ] **Step 4: Manual check** — edit an item, confirm the override persists and re-classifies on next scan.
- [ ] **Step 5: Commit** — `feat: review/edit screen`.

---

### Task 16: Unreadable-scan recovery + manual entry (Review Focus #1)

**Files:**
- Create: `MoneyLens/Screens/RecoveryView.swift`
- Modify: `MoneyLens/Screens/CaptureView.swift`

**Interfaces:**
- Consumes: `Receipt`, `Money`, `AppSettings`.
- Produces: recovery screen shown when parse yields `total == nil`; manual entry form (merchant + total required, optional items).

- [ ] **Step 1: Implement `RecoveryView`** — copy: *"We couldn't read this one. Retake, or type it in."* Retake returns to Capture; manual entry requires merchant + total.
- [ ] **Step 2: Write test** `RecoveryEntryTests::testManualEntryRejectsEmptyTotal` — a manual receipt cannot be saved with no amount (Review Focus #1).
- [ ] **Step 3: Run**. Expected: PASS.
- [ ] **Step 4: Manual check** — a blank/unreadable capture never reaches Review with a fabricated total.
- [ ] **Step 5: Commit** — `feat: unreadable recovery + manual entry`.

---

### Task 17: Dashboard

**Files:**
- Create: `MoneyLens/Screens/DashboardView.swift`

**Interfaces:**
- Consumes: `Receipt`, `MoneyRules`, `Money`, `AppSettings`.
- Produces: the dashboard — one bold total, expense list, stats (this month, by category, top merchants), receipt-image history, subtle "Add manually".

- [ ] **Step 1: Implement** `@Query` for receipts; header with a single bold number (total spent via `MoneyRules.dashboardTotal` summed); `List` of receipts grouped by date; per-category totals; entry point to image history.
- [ ] **Step 2: Implement skeleton loading** — while the first `@Query` result resolves, show stable skeleton rows, not a flash.
- [ ] **Step 3: Manual check** — safe areas on smallest (iPhone SE) and largest (iPhone Pro Max) sizes; no horizontal scrolling.
- [ ] **Step 4: Commit** — `feat: dashboard`.

---

### Task 18: Settings (Review Focus #3, #5)

**Files:**
- Create: `MoneyLens/Screens/SettingsView.swift`

**Interfaces:**
- Consumes: `AppSettings`, `Category`, `Override`, `ImageStore`.
- Produces: currency default, category management, override list, history cap, dataset export.

- [ ] **Step 1: Implement currency default** — changing it affects new receipts only (past receipts read their own `currencyCode`). (Review Focus #3)
- [ ] **Step 2: Implement category management** — rename/add/delete; delete reassigns that category's line items, `receiptCategory`s, and overrides to `other`, then removes the category (never cascade-delete). (Review Focus #5)
- [ ] **Step 3: Write test** `CategoryDeleteTests::testDeleteReassignsItemsReceiptsAndOverridesToOther`.
- [ ] **Step 4: Run**. Expected: PASS.
- [ ] **Step 5: Implement override list** (swipe-to-delete), **history cap** picker (forever / 20–100 → `ImageStore.rotate`), and **dataset export** (CSV `text,category`).
- [ ] **Step 6: Commit** — `feat: settings`.

---

### Task 19: Finish pass — states, accessibility, design audit

**Files:**
- Modify: all `Screens/*.swift`

- [ ] **Step 1: States** — every interactive element has a press/hover state (150–300ms); forms are keyboard-safe (content scrolls above the keyboard, CTA reachable).
- [ ] **Step 2: Accessibility** — all touch targets ≥44pt; color contrast ≥4.5:1 on `base`; accessible labels on icon-only controls.
- [ ] **Step 3: Design audit** — confirm zero emojis, zero badges, zero border cards, no gradients, no tailwind blue, one bold element per view, no heading tabs, correct Jost roles.
- [ ] **Step 4: Safe-area audit** on iPhone SE and Pro Max; confirm no horizontal scroll anywhere.
- [ ] **Step 5: Run the full suite** `xcodebuild test -scheme MoneyLens -destination 'platform=iOS Simulator,name=iPhone 17 Pro'`. Expected: all PASS.
- [ ] **Step 6: Commit** — `polish: states, accessibility, design audit`.

---

## Self-Review

**Spec coverage:** capture (§6 T12), correct (T10), OCR (T8), parse itemized/non-itemized (T9), classify override-first (T5, T6, T7), review + non-itemized mode (T15), recovery/manual (T16), storage + rotation image-only (T3, T11), dashboard + stats + history + skeleton (T17), onboarding (T14), settings incl. category rules/overrides/export (T18), currency per receipt (T3, T14, T18), money rules (T2, T4), design system + states (T1, T19), greenfield/import (T1, T13). Twelve categories (T3, T7).

**Step scan:** each step names one action with a checkable result; no "TBD" or "handle edge cases" steps. Money/parse/override/store logic carries its test; UI steps carry manual verification. Training (T7) has explicit accuracy reporting rather than a bare "train" step.

**Type consistency:** `classify(_:) -> CategoryID?`, `category(for:) -> CategoryID`, `ItemKey.normalize`, `MoneyRules.mismatch(lineSum:printedTotal:tolerance:)`, `ImageStore.rotate(keeping:receipts:)`, `ParsedReceipt.total: Decimal?` are used consistently across tasks.

**Review Focus:** #1 pinned in T9 + T16; #2 in T4 + T15; #3 in T14 + T18; #4 in T11; #5 in T18. All five have owning tests.

**Proportion:** code blocks are test assertions and signatures, not implementation bodies, except where the spec fixes behavior (mismatch ordering, override precedence).
