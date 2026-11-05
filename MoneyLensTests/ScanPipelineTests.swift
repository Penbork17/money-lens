import XCTest
import UIKit
@testable import MoneyLens

final class ScanPipelineTests: XCTestCase {
    private let receiptLines = [
        "MCDONALD'S",
        "1 Ckn McDo 150.00",
        "2 Fries 80.00",
        "Coke 55.00",
        "SUBTOTAL 285.00",
        "VAT 34.20",
        "TOTAL 319.20",
    ]

    /// Flat, full-frame receipt (no surrounding background, so no perspective correction).
    private func renderFlatReceipt() -> UIImage {
        let size = CGSize(width: 600, height: 400)
        return UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.white.setFill()
            UIBezierPath(rect: CGRect(origin: .zero, size: size)).fill()
            self.draw(lines: self.receiptLines, x: 20, y: 20, size: 22)
        }
    }

    /// Receipt on a dark surface: a clear white rectangle triggers detection.
    private func renderReceiptOnTable() -> UIImage {
        let size = CGSize(width: 900, height: 1200)
        return UIGraphicsImageRenderer(size: size).image { _ in
            UIColor(white: 0.15, alpha: 1).setFill()
            UIBezierPath(rect: CGRect(origin: .zero, size: size)).fill()
            let paper = CGRect(x: 120, y: 180, width: 660, height: 840)
            UIColor.white.setFill()
            UIBezierPath(rect: paper).fill()
            self.draw(lines: self.receiptLines, x: 150, y: 220, size: 30)
        }
    }

    /// Realistic layout: names left, prices right-aligned in a separate column,
    /// which Vision often reads as separate observations per row.
    private func renderRightAlignedReceipt() -> UIImage {
        let size = CGSize(width: 700, height: 500)
        return UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.white.setFill()
            UIBezierPath(rect: CGRect(origin: .zero, size: size)).fill()
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 26),
                .foregroundColor: UIColor.black,
            ]
            ("MCDONALD'S" as NSString).draw(at: CGPoint(x: 30, y: 30), withAttributes: attrs)
            ("1 Ckn McDo" as NSString).draw(at: CGPoint(x: 30, y: 90), withAttributes: attrs)
            ("150.00" as NSString).draw(at: CGPoint(x: 540, y: 90), withAttributes: attrs)
            ("SUBTOTAL" as NSString).draw(at: CGPoint(x: 30, y: 300), withAttributes: attrs)
            ("285.00" as NSString).draw(at: CGPoint(x: 540, y: 300), withAttributes: attrs)
            ("TOTAL" as NSString).draw(at: CGPoint(x: 30, y: 360), withAttributes: attrs)
            ("319.20" as NSString).draw(at: CGPoint(x: 540, y: 360), withAttributes: attrs)
        }
    }

    private func draw(lines: [String], x: CGFloat, y: CGFloat, size: CGFloat) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: size, weight: .regular),
            .foregroundColor: UIColor.black,
        ]
        for (i, line) in lines.enumerated() {
            (line as NSString).draw(at: CGPoint(x: x, y: y + CGFloat(i) * (size + 16)), withAttributes: attrs)
        }
    }

    private func runPipeline(_ image: UIImage, label: String) async throws -> ParsedReceipt {
        guard let input = CIImage(image: image) else { throw XCTSkip("no CIImage") }
        let detector = VisionRectangleDetector()
        let corrector = CIPerspectiveCorrector()
        var ciImage = input
        if let quad = try await detector.detect(in: input) {
            print("\(label) DETECTED_QUAD:", quad)
            ciImage = try corrector.correct(input, quadrilateral: quad)
        } else {
            print("\(label) DETECTED_QUAD: none")
        }
        guard let cg = CIContext().createCGImage(ciImage, from: ciImage.extent) else {
            throw XCTSkip("no CGImage after correction")
        }
        print("\(label) CORRECTED_SIZE:", cg.width, "x", cg.height)
        let lines = try await VisionTextRecognizer().recognizeText(in: cg)
        print("\(label) OCR_LINES:", lines)
        let parsed = try RegexReceiptParser().parse(lines: lines)
        print("\(label) PARSED total:", parsed.total as Any, "items:", parsed.lines.count)
        return parsed
    }

    func testFlatReceipt() async throws {
        let parsed = try await runPipeline(renderFlatReceipt(), label: "FLAT")
        XCTAssertEqual(parsed.total, Decimal(string: "319.20"))
        XCTAssertEqual(parsed.lines.count, 3, "item list must survive the pipeline")
    }

    func testReceiptOnTableWithPerspectiveCorrection() async throws {
        let parsed = try await runPipeline(renderReceiptOnTable(), label: "TABLE")
        XCTAssertEqual(parsed.total, Decimal(string: "319.20"), "total after perspective correction")
        XCTAssertEqual(parsed.lines.count, 3, "item list must survive perspective correction")
    }

    func testRightAlignedReceiptWithSeparateAmountColumn() async throws {
        let parsed = try await runPipeline(renderRightAlignedReceipt(), label: "RIGHT")
        XCTAssertEqual(parsed.total, Decimal(string: "319.20"), "total with right-aligned amount")
        XCTAssertEqual(parsed.lines.count, 1, "single-item receipt must still list its item")
    }

    /// Several items, names left and prices right-aligned — the common receipt
    /// shape. Verifies OCR row reconstruction keeps every item, not just the total.
    func testDenseRightAlignedReceiptKeepsAllItems() async throws {
        let lines = [
            "SAVEMORE",
            "1 Rice 60.50",
            "2 Milk 120.00",
            "3 Eggs 45.00",
            "1 Bread 82.00",
            "5 Noodles 22.95",
            "TOTAL 445.25",
        ]
        let size = CGSize(width: 700, height: 700)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.white.setFill()
            UIBezierPath(rect: CGRect(origin: .zero, size: size)).fill()
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 26),
                .foregroundColor: UIColor.black,
            ]
            for (i, line) in lines.enumerated() {
                let parts = line.split(separator: " ")
                let name = parts.dropLast().joined(separator: " ")
                let amount = String(parts.last ?? "")
                (name as NSString).draw(at: CGPoint(x: 30, y: 30 + CGFloat(i) * 60), withAttributes: attrs)
                (amount as NSString).draw(at: CGPoint(x: 540, y: 30 + CGFloat(i) * 60), withAttributes: attrs)
            }
        }

        let parsed = try await runPipeline(image, label: "DENSE")
        XCTAssertEqual(parsed.lines.count, 5, "every item line must be recovered")
    }
}
