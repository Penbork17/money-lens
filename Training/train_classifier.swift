import Foundation
import CreateML

// Trains the shipped text classifier on the full synthetic set and writes
// ItemClassifier.mlmodel. The reported validation accuracy is INFLATED:
// CreateML splits rows, so variants of one base item leak across train/val.
// Honest grouped-split estimate is ~0.54-0.59 (see task-7b-diagnostics.md).
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let dataURL = root.appendingPathComponent("Training/expanded.csv")
let modelURL = root.appendingPathComponent("MoneyLens/Resources/ItemClassifier.mlmodel")

let data = try MLDataTable(contentsOf: dataURL)
print("rows: \(data.rows.count)  columns: \(data.columnNames)")

let classifier = try MLTextClassifier(trainingData: data, textColumn: "text", labelColumn: "category")

// MLClassifierMetrics has no `.classification` member on this toolchain.
let train = 1 - classifier.trainingMetrics.classificationError
let valid = 1 - classifier.validationMetrics.classificationError
print(String(format: "training accuracy:   %.4f", train))
print(String(format: "validation accuracy: %.4f (INFLATED - row-level leakage)", valid))

try classifier.write(to: modelURL)
print("wrote \(modelURL.path)")
