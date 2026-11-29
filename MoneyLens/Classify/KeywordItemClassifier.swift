import Foundation

/// Curated, high-precision brand/keyword → category map, consulted before the
/// trained model. The model is weak on the short, noisy strings real receipts
/// produce; unambiguous brands and staples are better served deterministically.
/// Terms are matched against `ItemKey.normalize` output.
///
/// It only answers when the answer is unambiguous, in three tiers:
///   1. a restaurant brand anywhere in the line → dining;
///   2. otherwise multi-word phrases, so "corned beef" (groceries) beats
///      "beef" (produce);
///   3. otherwise single words.
/// Within a tier, if the matches point at different categories it returns
/// nil and leaves the call to the trained model, which weighs every word
/// instead of trusting whichever word happened to be listed first. The one
/// exception: a processed-food noun next to a produce word ("Coco Mango
/// Pudding", "Banana Catsup") is groceries, since the produce is the flavour.
enum KeywordItemClassifier {
    /// How sure a keyword match is: a restaurant brand or a multi-word phrase
    /// ("corned beef") is specific; a lone word ("pork", "banana") can be part
    /// of something else ("Pork and Beans", "Banana Catsup").
    enum Strength { case brand, phrase, word }

    static func classify(_ name: String) -> CategoryID? {
        match(name)?.category
    }

    static func match(_ name: String) -> (category: CategoryID, strength: Strength)? {
        let key = ItemKey.normalize(name)
        guard !key.isEmpty else { return nil }
        let tokens = Set(key.split(separator: " ").map(String.init))
        let padded = " \(key) "
        let matches = entries.filter { entry in
            entry.term.contains(" ") ? padded.contains(" \(entry.term) ") : tokens.contains(entry.term)
        }
        if matches.contains(where: { restaurantBrands.contains($0.term) }) { return (.dining, .brand) }
        let phrases = Set(matches.filter { $0.term.contains(" ") }.map(\.category))
        if !phrases.isEmpty { return phrases.count == 1 ? phrases.first.map { ($0, .phrase) } : nil }
        let words = Set(matches.map(\.category))
        // "Papa Banana Catsup", "Potato Crisp", "Chicken Sotanghon": the
        // fruit, vegetable or meat is a flavour; the processed-food noun says
        // what the product is.
        if words.contains(.produce), matches.contains(where: { processedFood.contains($0.term) }),
           words.subtracting([.produce]) == [.groceries] {
            return (.groceries, .phrase)
        }
        return words.count == 1 ? words.first.map { ($0, .word) } : nil
    }

    /// Words naming a packaged or processed food. Next to a produce word they
    /// win, because the produce word is only the flavour.
    private static let processedFood: Set<String> = [
        "catsup", "ketchup", "chips", "chip", "crisp", "crisps", "crackers", "noodles",
        "sotanghon", "bihon", "canton", "wafer", "biscuit", "biscuits", "cookies",
        "snack", "snacks", "flavor", "flavour", "juice", "jam", "sauce", "candy",
        "pudding", "cake", "cereal", "oats", "soup", "spread", "powder", "drink",
    ]

    private struct Entry {
        let term: String
        let category: CategoryID
    }

    /// A restaurant's name settles the category whatever the item is.
    private static let restaurantBrands: Set<String> = [
        "jollibee", "mcdonald", "mcdo", "chowking", "mang inasal",
        "greenwich", "shakeys", "starbucks",
    ]

    private static let entries: [Entry] = [
        // dining — restaurants, prepared food, drinks
        .init(term: "fried chicken", category: .dining),
        .init(term: "milk tea", category: .dining),
        .init(term: "soft drinks", category: .dining),
        .init(term: "burger steak", category: .dining),
        .init(term: "ice cream", category: .dining),
        .init(term: "jollibee", category: .dining),
        .init(term: "mcdonald", category: .dining),
        .init(term: "mcdo", category: .dining),
        .init(term: "chowking", category: .dining),
        .init(term: "mang inasal", category: .dining),
        .init(term: "greenwich", category: .dining),
        .init(term: "shakeys", category: .dining),
        .init(term: "starbucks", category: .dining),
        .init(term: "burger", category: .dining),
        .init(term: "fries", category: .dining),
        .init(term: "sandwich", category: .dining),
        .init(term: "pizza", category: .dining),
        .init(term: "spaghetti", category: .dining),
        .init(term: "pancit", category: .dining),
        .init(term: "palabok", category: .dining),
        .init(term: "siopao", category: .dining),
        .init(term: "donut", category: .dining),
        .init(term: "turon", category: .dining),
        .init(term: "meal", category: .dining),

        // produce — fresh market: produce, meat, seafood, eggs
        .init(term: "kalamansi", category: .produce),
        .init(term: "calamansi", category: .produce),
        .init(term: "banana", category: .produce),
        .init(term: "tomato", category: .produce),
        .init(term: "kamatis", category: .produce),
        .init(term: "onion", category: .produce),
        .init(term: "sibuyas", category: .produce),
        .init(term: "garlic", category: .produce),
        .init(term: "bawang", category: .produce),
        .init(term: "potato", category: .produce),
        .init(term: "carrot", category: .produce),
        .init(term: "cabbage", category: .produce),
        .init(term: "mango", category: .produce),
        .init(term: "pork", category: .produce),
        .init(term: "beef", category: .produce),
        .init(term: "chicken", category: .produce),
        .init(term: "tilapia", category: .produce),
        .init(term: "bangus", category: .produce),
        .init(term: "shrimp", category: .produce),
        .init(term: "fish", category: .produce),
        .init(term: "egg", category: .produce),
        .init(term: "eggs", category: .produce),

        // groceries — packaged food and pantry staples
        .init(term: "instant noodles", category: .groceries),
        .init(term: "cooking oil", category: .groceries),
        .init(term: "soy sauce", category: .groceries),
        .init(term: "corned beef", category: .groceries),
        .init(term: "evaporated milk", category: .groceries),
        .init(term: "condensed milk", category: .groceries),
        .init(term: "peanut butter", category: .groceries),
        .init(term: "rice", category: .groceries),
        .init(term: "canned", category: .groceries),
        .init(term: "sardines", category: .groceries),
        .init(term: "tuna", category: .groceries),
        .init(term: "noodles", category: .groceries),
        .init(term: "vinegar", category: .groceries),
        .init(term: "sugar", category: .groceries),
        .init(term: "salt", category: .groceries),
        .init(term: "flour", category: .groceries),
        .init(term: "cereal", category: .groceries),
        .init(term: "biscuits", category: .groceries),
        .init(term: "crackers", category: .groceries),
        .init(term: "bread", category: .groceries),
        .init(term: "sky flakes", category: .groceries),
        .init(term: "skyflakes", category: .groceries),
        .init(term: "nissin", category: .groceries),
        .init(term: "del monte", category: .groceries),
        .init(term: "gardenia", category: .groceries),
        .init(term: "green tea", category: .groceries),
        .init(term: "tea", category: .groceries),
        .init(term: "dewberry", category: .groceries),
        .init(term: "sprite", category: .groceries),
        .init(term: "coke", category: .groceries),
        .init(term: "chips", category: .groceries),
        .init(term: "snacks", category: .groceries),
        .init(term: "jack n jill", category: .groceries),
        .init(term: "dutch mill", category: .groceries),
        .init(term: "lady choice", category: .groceries),
        .init(term: "red horse", category: .groceries),
        .init(term: "lucky me", category: .groceries),
        .init(term: "yakult", category: .groceries),
        .init(term: "kremdensada", category: .groceries),
        .init(term: "mayonnaise", category: .groceries),
        .init(term: "pudding", category: .groceries),
        .init(term: "chippy", category: .groceries),
        .init(term: "piattos", category: .groceries),
        .init(term: "rebisco", category: .groceries),
        .init(term: "nescafe", category: .groceries),
        .init(term: "kopiko", category: .groceries),
        .init(term: "milo", category: .groceries),
        .init(term: "beer", category: .groceries),
        .init(term: "catsup", category: .groceries),
        .init(term: "ketchup", category: .groceries),
        .init(term: "crisp", category: .groceries),
        .init(term: "crisps", category: .groceries),
        .init(term: "sotanghon", category: .groceries),
        .init(term: "bihon", category: .groceries),
        .init(term: "wafer", category: .groceries),
        .init(term: "biscuit", category: .groceries),
        .init(term: "cookies", category: .groceries),
        .init(term: "oats", category: .groceries),
        .init(term: "snack", category: .groceries),
        .init(term: "flavor", category: .groceries),
        .init(term: "juice", category: .groceries),
        .init(term: "sauce", category: .groceries),

        // household — cleaning and laundry
        .init(term: "fabric conditioner", category: .household),
        .init(term: "dishwashing", category: .household),
        .init(term: "garbage bag", category: .household),
        .init(term: "trash bag", category: .household),
        .init(term: "detergent", category: .household),
        .init(term: "bleach", category: .household),
        .init(term: "downy", category: .household),
        .init(term: "zonrox", category: .household),
        .init(term: "ariel", category: .household),
        .init(term: "surf", category: .household),
        .init(term: "tide", category: .household),
        // paper goods sit in household, matching seed_items.csv
        .init(term: "toilet paper", category: .household),
        // kitchen and storage ware
        .init(term: "chopping board", category: .household),
        .init(term: "stock box", category: .household),
        .init(term: "storage box", category: .household),
        .init(term: "food tong", category: .household),
        .init(term: "water dipper", category: .household),
        .init(term: "tray", category: .household),
        .init(term: "basin", category: .household),
        .init(term: "canister", category: .household),
        .init(term: "dipper", category: .household),
        .init(term: "tong", category: .household),
        .init(term: "peeler", category: .household),
        .init(term: "container", category: .household),
        .init(term: "pail", category: .household),
        .init(term: "hanger", category: .household),
        .init(term: "broom", category: .household),
        .init(term: "dustpan", category: .household),
        .init(term: "mop", category: .household),
        .init(term: "sponge", category: .household),
        .init(term: "ladle", category: .household),
        .init(term: "colander", category: .household),
        .init(term: "tissue", category: .household),

        // essentials — personal care
        .init(term: "head shoulders", category: .essentials),
        .init(term: "safeguard", category: .essentials),
        .init(term: "colorista", category: .essentials),
        .init(term: "sulfur", category: .essentials),
        .init(term: "toothpaste", category: .essentials),
        .init(term: "toothbrush", category: .essentials),
        .init(term: "shampoo", category: .essentials),
        .init(term: "deodorant", category: .essentials),
        .init(term: "sanitary", category: .essentials),
        .init(term: "diaper", category: .essentials),
        .init(term: "lotion", category: .essentials),
        .init(term: "soap", category: .essentials),

        // health — medicine and pharmacy
        .init(term: "vitamin c", category: .health),
        .init(term: "face mask", category: .health),
        .init(term: "biogesic", category: .health),
        .init(term: "paracetamol", category: .health),
        .init(term: "bioflu", category: .health),
        .init(term: "alaxan", category: .health),
        .init(term: "caplet", category: .health),
        .init(term: "betadine", category: .health),
        .init(term: "medicine", category: .health),
        .init(term: "vitamins", category: .health),
        .init(term: "bandage", category: .health),
        .init(term: "pharmacy", category: .health),

        // electronics — devices and accessories
        .init(term: "extension cord", category: .electronics),
        .init(term: "light bulb", category: .electronics),
        .init(term: "powerbank", category: .electronics),
        .init(term: "battery", category: .electronics),
        .init(term: "batteries", category: .electronics),
        .init(term: "charger", category: .electronics),
        .init(term: "earphones", category: .electronics),
        .init(term: "headset", category: .electronics),
        .init(term: "cable", category: .electronics),

        // hardware — tools and building supplies
        .init(term: "electrical tape", category: .hardware),
        .init(term: "screwdriver", category: .hardware),
        .init(term: "sandpaper", category: .hardware),
        .init(term: "plywood", category: .hardware),
        .init(term: "hammer", category: .hardware),
        .init(term: "cement", category: .hardware),
        .init(term: "nails", category: .hardware),
        .init(term: "screws", category: .hardware),
        .init(term: "wrench", category: .hardware),
        .init(term: "paint", category: .hardware),

        // furniture
        .init(term: "mattress", category: .furniture),
        .init(term: "cabinet", category: .furniture),
        .init(term: "table", category: .furniture),
        .init(term: "chair", category: .furniture),
        .init(term: "sofa", category: .furniture),
        .init(term: "shelf", category: .furniture),
        .init(term: "desk", category: .furniture),
        .init(term: "bed", category: .furniture),

        // shopping — apparel and general retail
        .init(term: "sneakers", category: .shopping),
        .init(term: "slippers", category: .shopping),
        .init(term: "backpack", category: .shopping),
        .init(term: "shirt", category: .shopping),
        .init(term: "shoes", category: .shopping),
        .init(term: "pants", category: .shopping),
        .init(term: "shorts", category: .shopping),
        .init(term: "socks", category: .shopping),
        .init(term: "dress", category: .shopping),
        .init(term: "jacket", category: .shopping),
        .init(term: "bag", category: .shopping),
        .init(term: "eco bag", category: .household),
        .init(term: "green bag", category: .household),
        .init(term: "jeans", category: .shopping),
        .init(term: "tee", category: .shopping),
        .init(term: "blouse", category: .shopping),
        .init(term: "hoodie", category: .shopping),
        .init(term: "sandals", category: .shopping),
        .init(term: "uniqlo", category: .shopping),
        .init(term: "penshoppe", category: .shopping),

        // services
        .init(term: "haircut", category: .services),
        .init(term: "laundry", category: .services),
        .init(term: "plumber", category: .services),
        .init(term: "barber", category: .services),

        // transport — fuel, fares, tolls
        .init(term: "gasoline", category: .transport),
        .init(term: "diesel", category: .transport),
        .init(term: "unleaded", category: .transport),
        .init(term: "kerosene", category: .transport),
        .init(term: "parking", category: .transport),
        .init(term: "toll", category: .transport),
        .init(term: "fare", category: .transport),
        .init(term: "beep card", category: .transport),
        .init(term: "angkas", category: .transport),
        .init(term: "engine oil", category: .transport),
        .init(term: "motor oil", category: .transport),

        // bills — utilities, load, internet, subscriptions, rent
        .init(term: "load", category: .bills),
        .init(term: "prepaid", category: .bills),
        .init(term: "postpaid", category: .bills),
        .init(term: "meralco", category: .bills),
        .init(term: "maynilad", category: .bills),
        .init(term: "manila water", category: .bills),
        .init(term: "electric bill", category: .bills),
        .init(term: "water bill", category: .bills),
        .init(term: "pldt", category: .bills),
        .init(term: "converge", category: .bills),
        .init(term: "netflix", category: .bills),
        .init(term: "spotify", category: .bills),
        .init(term: "rent", category: .bills),
        .init(term: "gasul", category: .bills),

        // school & office
        .init(term: "tuition", category: .school),
        .init(term: "notebook", category: .school),
        .init(term: "ballpen", category: .school),
        .init(term: "bond paper", category: .school),
        .init(term: "pad paper", category: .school),
        .init(term: "pencil", category: .school),
        .init(term: "crayons", category: .school),
        .init(term: "eraser", category: .school),
        .init(term: "textbook", category: .school),

        // pets
        .init(term: "dog food", category: .pets),
        .init(term: "cat food", category: .pets),
        .init(term: "cat litter", category: .pets),
        .init(term: "pedigree", category: .pets),
        .init(term: "whiskas", category: .pets),
        .init(term: "royal canin", category: .pets),

        // leisure — toys, games, cinema
        .init(term: "movie ticket", category: .leisure),
        .init(term: "cinema", category: .leisure),
        .init(term: "lego", category: .leisure),
        .init(term: "hot wheels", category: .leisure),
        .init(term: "nerf", category: .leisure),
    ]
}
