import Foundation

/// What each kind of store mostly sells, used to weigh the model's answer:
/// "Natal Plus Cap" is far likelier to be medicine at Mercury Drug than
/// clothing, whatever the words suggest. The model's confidence for each
/// category is multiplied by the store's share and renormalized (Bayes' rule
/// with the store as prior knowledge).
///
/// Shares are rough judgments of a typical Philippine basket, not fitted to
/// any test data. Categories a store doesn't list get `floor`, so a confident
/// model can still name something unusual (batteries at a pharmacy).
enum StorePrior {
    static let floor = 0.02

    static func shares(for kind: Merchant.Kind) -> [CategoryID: Double]? {
        switch kind {
        case .pharmacy:
            [.health: 0.55, .essentials: 0.25, .groceries: 0.10, .household: 0.05]
        case .supermarket:
            [.groceries: 0.40, .produce: 0.15, .essentials: 0.15, .household: 0.15,
             .health: 0.03, .school: 0.02, .pets: 0.02, .hardware: 0.02, .electronics: 0.02]
        case .convenience:
            [.groceries: 0.60, .dining: 0.10, .essentials: 0.10, .household: 0.05, .bills: 0.05, .health: 0.05]
        case .department:
            [.shopping: 0.35, .essentials: 0.15, .household: 0.15, .groceries: 0.10,
             .electronics: 0.08, .leisure: 0.07, .school: 0.05, .furniture: 0.05]
        case .beauty:
            [.essentials: 0.80, .health: 0.10]
        default:
            nil   // single-purpose stores are handled by `forced` / `specialty`
        }
    }

    /// The model's probabilities weighed by the store, renormalized.
    static func apply(_ probabilities: [CategoryID: Double], kind: Merchant.Kind?) -> [CategoryID: Double] {
        guard let kind, let shares = shares(for: kind), !probabilities.isEmpty else { return probabilities }
        var weighted = probabilities.mapValues { $0 }
        for (id, p) in probabilities { weighted[id] = p * (shares[id] ?? floor) }
        let total = weighted.values.reduce(0, +)
        guard total > 0 else { return probabilities }
        return weighted.mapValues { $0 / total }
    }
}
