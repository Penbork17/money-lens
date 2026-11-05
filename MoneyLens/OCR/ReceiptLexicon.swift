import Foundation

/// Domain vocabulary for the OCR step. Passed to Vision as `customWords` so the
/// text recognizer's language model expects the brand names and Filipino product
/// words that dominate local receipts, instead of "correcting" them into
/// unrelated English words (e.g. reading "Dewberry" as "Downy").
///
/// Recognition-only: these bias the OCR, they do not imply a category. Keep it
/// to distinctive tokens; generic words already recognized well add no value.
enum ReceiptLexicon {
    static let words: [String] = [
        // restaurants / fast food
        "Jollibee", "McDonald's", "McDo", "Chowking", "Greenwich", "Shakey's",
        "Mang Inasal", "Jollibee", "Bonchon", "Chooks", "Andok's",
        // snacks / biscuits
        "Skyflakes", "Sky Flakes", "Rebisco", "Nissin", "Del Monte", "Gardenia",
        "Dewberry", "Fudgee Barr", "Cream-O", "Hansel", "Chippy", "Nova",
        "Piattos", "Boy Bawang", "Lucky Me", "Monde", "Maggi",
        "Jack n Jill", "JnJ", "Pic-A", "M.Y. San", "Mysan", "Kinder Joy",
        "Leslie's", "Marby",
        // meat / chilled
        "Bounty Fresh", "BFrsh", "Magnolia", "San Miguel", "Kremdensada",
        "Dutch Mill", "Yakult", "Lady's Choice", "Red Horse", "Monster",
        // dairy / beverages
        "Milo", "Nestle", "Bear Brand", "Alaska", "Carnation", "Selecta",
        "Sprite", "Coke", "Coca-Cola", "Pepsi", "Royal", "C2", "Zesto",
        "Cebuana", "Cream Silk",
        // pantry
        "Knorr", "Silver Swan", "Datu Puti", "Mama Sita's", "Century Tuna",
        "Purefoods", "Argentina", "Virginia",
        // household
        "Downy", "Tide", "Ariel", "Surf", "Zonrox", "Domex", "Joy",
        // personal care
        "Safeguard", "Palmolive", "Head & Shoulders", "Pantene", "Colgate",
        "Close-Up", "Dove", "Nivea", "Johnson's", "Colorista", "RDL",
        // pharmacy
        "Biogesic", "Bioflu", "Alaxan", "Betadine", "Neozep", "Medicol",
        "Solmux", "Tempra", "Kremil", "Paracetamol",
        // filipino product words
        "Turon", "Langka", "Liempo", "Bangus", "Tilapia", "Kalamansi",
        "Calamansi", "Sibuyas", "Bawang", "Kamatis", "Pancit", "Palabok",
        "Siopao", "Pandesal", "Kakanin",
    ]
}
