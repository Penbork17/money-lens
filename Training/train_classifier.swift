import Foundation
import CreateML
import NaturalLanguage
import CoreML

// Trains the shipped text classifier and writes ItemClassifier.mlmodel.
//
// Run from the repo root after `python3 Training/expand_variants.py`:
//   swift Training/train_classifier.swift
//
// Three numbers per candidate algorithm, all scored the way the app uses the
// model (a prediction below 0.5 confidence counts as "no answer" = wrong, since
// CoreMLItemClassifier drops it):
//   * receipt-style held-out — items never trained on, rendered the way POS
//     terminals print them. This is the leak-free number and picks the winner.
//   * grouped-val — the same held-out items in every variant form.
//   * real receipts — Training/receipt_eval.csv, strings as printed on the
//     photos in MoneyLensTests/Fixtures/Receipts. NOT leak-free: those photos
//     were used to find brands missing from the seed, so it measures coverage
//     of the brands seen so far, not generalization.
// The winner is retrained on the full set and shipped.
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
func table(_ name: String) throws -> MLDataTable {
    try MLDataTable(contentsOf: root.appendingPathComponent("Training/\(name).csv"))
}
func rows(_ name: String) throws -> [(String, String)] {
    let text = try String(contentsOf: root.appendingPathComponent("Training/\(name).csv"), encoding: .utf8)
    return text.split(whereSeparator: \.isNewline).dropFirst().compactMap { line in
        let f = line.split(separator: ",", maxSplits: 1).map(String.init)
        return f.count == 2 ? (f[0], f[1]) : nil
    }
}

let full = try table("expanded")
let train = try table("expanded_train")
let valRows = try rows("expanded_val")
let selectionRows = try rows("expanded_val_receipt")
let receiptRows = try rows("receipt_eval_decoded")
print("rows  full=\(full.rows.count)  train=\(train.rows.count)  val=\(valRows.count)  receipt-style=\(selectionRows.count)  receipts=\(receiptRows.count)")

func score(_ classifier: MLTextClassifier, _ cases: [(String, String)], verbose: Bool = false) throws -> Double {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mlmodel")
    try classifier.write(to: url)
    let model = try NLModel(mlModel: try MLModel(contentsOf: try MLModel.compileModel(at: url)))
    var correct = 0
    for (text, label) in cases {
        let top = model.predictedLabelHypotheses(for: text, maximumCount: 1).max { $0.value < $1.value }
        let answer = (top?.value ?? 0) >= 0.5 ? top?.key : nil
        if answer == label { correct += 1 }
        if verbose && answer != label {
            print(String(format: "    miss  %-45@ want %-11@ got %@ (%.2f)",
                         text, label, answer ?? "nil", top?.value ?? 0))
        }
    }
    return Double(correct) / Double(cases.count)
}

var candidates: [(String, MLTextClassifier.ModelAlgorithmType)] = [
    ("maxEnt", .maxEnt(revision: 1)),
    ("staticEmbedding", .transferLearning(.staticEmbedding, revision: 1)),
]
// BERT is opt-in (INCLUDE_BERT=1). Tried 2026-11-06 on 22.9k rows: 5h48m to
// train, receipt-style held-out 0.514 vs maxEnt 0.504 (within noise), but in
// the app it returned no answer for most items (end-to-end 23/43 vs 41/43)
// because its embedding model is an OS asset that isn't available on device
// without a download, which this offline app can't rely on. It also made
// confidently wrong calls (1.00 confidence) that skip the 0.5 safety cut-off.
// ONLY_MAXENT=1 skips the comparison (maxEnt has won every run so far).
if ProcessInfo.processInfo.environment["ONLY_MAXENT"] == "1" {
    candidates = [("maxEnt", .maxEnt(revision: 1))]
}
if ProcessInfo.processInfo.environment["INCLUDE_BERT"] == "1" {
    candidates.append(("bertEmbedding", .transferLearning(.bertEmbedding, revision: 1)))
}

var best: (name: String, algorithm: MLTextClassifier.ModelAlgorithmType, selection: Double)?
for (name, algorithm) in candidates {
    let probe = try MLTextClassifier(
        trainingData: train, textColumn: "text", labelColumn: "category",
        parameters: MLTextClassifier.ModelParameters(algorithm: algorithm))
    let selection = try score(probe, selectionRows)
    let val = try score(probe, valRows)
    let receipts = try score(probe, receiptRows)
    print(String(format: "%-16@ receipt-style held-out %.3f   grouped-val %.3f   real-receipts %.3f",
                 name, selection, val, receipts))
    if best == nil || selection > best!.selection { best = (name, algorithm, selection) }
}

guard let winner = best else { exit(1) }
let model = try MLTextClassifier(
    trainingData: full, textColumn: "text", labelColumn: "category",
    parameters: MLTextClassifier.ModelParameters(algorithm: winner.algorithm))
print("\nshipping \(winner.name); misses on real receipts (model alone, keyword map not applied):")
_ = try score(model, receiptRows, verbose: true)
let modelURL = root.appendingPathComponent("MoneyLens/Resources/ItemClassifier.mlmodel")
try model.write(to: modelURL)
print("wrote \(modelURL.path)")
