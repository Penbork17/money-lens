import Foundation

/// Philippine retail chains, keyed by the names that actually appear on their
/// receipts. Receipts there usually print the *operating company* rather than
/// the brand ("GOLDEN ARCHES DEVELOPMENT CORP" for McDonald's, "SUPERVALUE
/// INC." for SM Supermarket, "SANFORD MARKETING CORP" for Savemore), so each
/// store lists both.
///
/// The store decides categories in two ways:
/// * `forced`: everything bought there is that category (a Coke at McDonald's
///   is dining, anything at Meralco is a bill);
/// * `fallback`: used only when an item can't be categorized on its own
///   (an unreadable line at Mercury Drug is most likely health).
struct Merchant: Equatable {
    let name: String
    let kind: Kind
    let aliases: [String]

    enum Kind: String, CaseIterable, Equatable {
        case restaurant, supermarket, convenience, pharmacy, department, clothing
        case hardware, appliance, bookstore, toys, pets, fuel, telco, utility
        case transport, furniture, beauty, online

        /// Plain-language type, for the "what kind of store is this?" picker.
        var title: String {
            switch self {
            case .restaurant: "Restaurant, café or carinderia"
            case .supermarket: "Supermarket or palengke"
            case .convenience: "Convenience or sari-sari store"
            case .pharmacy: "Pharmacy or clinic"
            case .department: "Department store or mall"
            case .clothing: "Clothing or shoes"
            case .hardware: "Hardware or construction"
            case .appliance: "Gadgets and appliances"
            case .bookstore: "Books and school supplies"
            case .toys: "Toys, sports or entertainment"
            case .pets: "Pet shop or vet"
            case .fuel: "Gas station"
            case .telco: "Load, internet or telco"
            case .utility: "Electricity, water or bills"
            case .transport: "Fares and rides"
            case .furniture: "Furniture and home"
            case .beauty: "Beauty and personal care"
            case .online: "Online shop"
            }
        }

        /// Kinds offered when teaching the app a new store, most common first.
        static let pickerOrder: [Kind] = [
            .restaurant, .supermarket, .convenience, .pharmacy, .clothing, .hardware,
            .fuel, .department, .appliance, .bookstore, .beauty, .furniture,
            .pets, .toys, .utility, .telco, .transport, .online,
        ]
    }

    var forced: CategoryID? {
        switch kind {
        case .restaurant: .dining
        case .fuel, .transport: .transport
        case .telco, .utility: .bills
        default: nil
        }
    }

    /// Specialty shops sell almost only one category, so their category beats
    /// the model's guess (an "Airism Cotton Tee" at Uniqlo is clothing even
    /// though "cotton" suggests cotton buds). A matching keyword can still
    /// override it. Pharmacies and supermarkets are not specialists.
    var specialty: CategoryID? {
        switch kind {
        case .clothing: .shopping
        case .hardware: .hardware
        case .appliance: .electronics
        case .bookstore: .school
        case .toys: .leisure
        case .pets: .pets
        case .furniture: .furniture
        default: nil
        }
    }

    var fallback: CategoryID? {
        if let forced { return forced }
        switch kind {
        case .pharmacy: return .health
        case .clothing: return .shopping
        case .hardware: return .hardware
        case .appliance: return .electronics
        case .bookstore: return .school
        case .toys: return .leisure
        case .pets: return .pets
        case .furniture: return .furniture
        case .beauty: return .essentials
        case .supermarket, .convenience: return .groceries
        default: return nil
        }
    }
}

enum MerchantDirectory {
    /// The first known store named in the receipt header: the lines above the
    /// first priced line. Stopping there keeps an item such as "MANGO SHAKE
    /// 85.00" from being read as the store Mango.
    /// Stores the user taught the app are checked before the built-in list.
    static func find(in lines: [String], learned: [Merchant] = []) -> Merchant? {
        let learnedIndex = sortedIndex(learned)
        for line in lines.prefix(25) {
            if line.range(of: #"\d\.\d{2}\b"#, options: .regularExpression) != nil { break }
            let padded = " " + ItemKey.normalize(line) + " "
            guard padded.count > 2 else { continue }
            for (alias, merchant) in learnedIndex + index where padded.contains(alias) {
                return merchant
            }
        }
        return nil
    }

    /// Looks a merchant name up directly (e.g. one typed in Review).
    static func find(name: String, learned: [Merchant] = []) -> Merchant? {
        let padded = " " + ItemKey.normalize(name) + " "
        guard padded.count > 2 else { return nil }
        return (sortedIndex(learned) + index).first { padded.contains($0.0) }?.1
    }

    private static func sortedIndex(_ merchants: [Merchant]) -> [(String, Merchant)] {
        merchants
            .flatMap { store in ([store.name] + store.aliases).map { (" " + ItemKey.normalize($0) + " ", store) } }
            .filter { $0.0.count > 2 }
            .sorted { $0.0.count > $1.0.count }
    }

    /// Longest alias first so "robinsons supermarket" beats "robinsons".
    private static let index: [(String, Merchant)] = sortedIndex(stores)

    private static func m(_ name: String, _ kind: Merchant.Kind, _ aliases: String...) -> Merchant {
        Merchant(name: name, kind: kind, aliases: aliases)
    }

    static let stores: [Merchant] = [
        // fast food, restaurants, cafes, milk tea
        m("McDonald's", .restaurant, "mcdonalds", "mcdonald", "golden arches development", "mcdo"),
        m("Jollibee", .restaurant, "jollibee foods", "jollibee"),
        m("Chowking", .restaurant, "chowking"),
        m("Greenwich", .restaurant, "greenwich pizza"),
        m("Mang Inasal", .restaurant, "mang inasal"),
        m("Red Ribbon", .restaurant, "red ribbon"),
        m("KFC", .restaurant, "kentucky fried chicken", "kfc"),
        m("Shakey's", .restaurant, "shakeys", "shakey s"),
        m("Max's", .restaurant, "maxs restaurant", "max s restaurant"),
        m("Army Navy", .restaurant, "army navy burger"),
        m("Potato Corner", .restaurant, "potato corner"),
        m("Tokyo Tokyo", .restaurant, "tokyo tokyo"),
        m("Bonchon", .restaurant, "bonchon"),
        m("Yellow Cab", .restaurant, "yellow cab pizza"),
        m("Pizza Hut", .restaurant, "pizza hut"),
        m("Domino's", .restaurant, "dominos pizza", "domino s pizza"),
        m("Kenny Rogers", .restaurant, "kenny rogers roasters"),
        m("Andok's", .restaurant, "andoks", "andok s"),
        m("Chooks to Go", .restaurant, "chooks to go"),
        m("Goldilocks", .restaurant, "goldilocks"),
        m("Pancake House", .restaurant, "pancake house"),
        m("Starbucks", .restaurant, "starbucks", "rustan coffee"),
        m("Tim Hortons", .restaurant, "tim hortons"),
        m("Coffee Bean", .restaurant, "coffee bean and tea leaf", "cbtl"),
        m("Dunkin'", .restaurant, "dunkin donuts", "dunkin"),
        m("Krispy Kreme", .restaurant, "krispy kreme"),
        m("Pickup Coffee", .restaurant, "pickup coffee"),
        m("But First Coffee", .restaurant, "but first coffee"),
        m("CoCo", .restaurant, "coco fresh tea"),
        m("Macao Imperial", .restaurant, "macao imperial tea"),
        m("Gong Cha", .restaurant, "gong cha"),
        m("Samgyupsalamat", .restaurant, "samgyupsalamat"),
        m("Vikings", .restaurant, "vikings luxury buffet"),
        // supermarkets and hypermarkets
        m("SM Supermarket", .supermarket, "sm supermarket", "supervalue inc", "sm hypermarket", "super shopping market"),
        m("Savemore", .supermarket, "savemore", "sanford marketing"),
        m("Puregold", .supermarket, "puregold price club", "puregold"),
        m("Robinsons Supermarket", .supermarket, "robinsons supermarket", "robinsons easymart"),
        m("Waltermart", .supermarket, "waltermart", "walter mart"),
        m("Metro Supermarket", .supermarket, "metro supermarket", "metro retail stores"),
        m("Landers", .supermarket, "landers superstore"),
        m("S&R", .supermarket, "s r membership shopping", "s and r membership"),
        m("Shopwise", .supermarket, "shopwise"),
        m("Rustan's Supermarket", .supermarket, "rustans supermarket", "rustan s supermarket"),
        m("Marketplace", .supermarket, "marketplace by rustans"),
        m("Gaisano", .supermarket, "gaisano"),
        m("Super Metro", .supermarket, "super metro"),
        m("Prince Hypermart", .supermarket, "prince hypermart"),
        m("CityMall", .supermarket, "citymall"),
        m("Ever Supermarket", .supermarket, "ever supermarket"),
        m("Hi-Top", .supermarket, "hi top supermarket"),
        // convenience stores
        m("7-Eleven", .convenience, "philippine seven corp", "seven eleven", "7 eleven"),
        m("Alfamart", .convenience, "alfamart", "sm mart inc"),
        m("Ministop", .convenience, "ministop", "robinsons convenience"),
        m("Lawson", .convenience, "lawson"),
        m("Uncle John's", .convenience, "uncle johns", "uncle john s"),
        m("All Day", .convenience, "allday convenience", "all day convenience"),
        m("FamilyMart", .convenience, "familymart", "family mart"),
        // pharmacies
        m("Mercury Drug", .pharmacy, "mercury drug"),
        m("Watsons", .pharmacy, "watsons personal care"),
        m("Rose Pharmacy", .pharmacy, "rose pharmacy"),
        m("Southstar Drug", .pharmacy, "southstar drug"),
        m("The Generics Pharmacy", .pharmacy, "generics pharmacy", "tgp"),
        m("Generika", .pharmacy, "generika"),
        m("Watsons", .beauty, "watsons"),
        // malls, department stores
        m("SM Store", .department, "sm store", "sm department store", "shoemart"),
        m("Robinsons Department Store", .department, "robinsons department store"),
        m("Rustan's", .department, "rustans department", "rustan commercial"),
        m("Landmark", .department, "the landmark"),
        m("Metro Department Store", .department, "metro department store"),
        m("Daiso", .department, "daiso"),
        m("Miniso", .department, "miniso"),
        m("Japan Home", .department, "japan home"),
        // clothing and shoes
        m("Uniqlo", .clothing, "uniqlo"),
        m("Penshoppe", .clothing, "penshoppe", "golden abc"),
        m("Bench", .clothing, "bench suyen", "suyen corporation"),
        m("H&M", .clothing, "h m hennes", "hennes mauritz"),
        m("Zara", .clothing, "zara"),
        m("Cotton On", .clothing, "cotton on"),
        m("Bershka", .clothing, "bershka"),
        m("Mango", .clothing, "mango"),
        m("Oxygen", .clothing, "oxygen"),
        m("Folded & Hung", .clothing, "folded hung"),
        m("Bayo", .clothing, "bayo"),
        m("Kamiseta", .clothing, "kamiseta"),
        m("Regatta", .clothing, "regatta"),
        m("Giordano", .clothing, "giordano"),
        m("Gingersnaps", .clothing, "gingersnaps"),
        m("Nike", .clothing, "nike"),
        m("Adidas", .clothing, "adidas"),
        m("World Balance", .clothing, "world balance"),
        m("Bata", .clothing, "bata"),
        m("Charles & Keith", .clothing, "charles keith"),
        m("Skechers", .clothing, "skechers"),
        m("Decathlon", .toys, "decathlon"),
        m("Toby's Sports", .toys, "tobys sports", "toby s sports"),
        // hardware and home
        m("Ace Hardware", .hardware, "ace hardware"),
        m("Wilcon Depot", .hardware, "wilcon"),
        m("Handyman", .hardware, "handyman"),
        m("True Value", .hardware, "true value"),
        m("CW Home Depot", .hardware, "cw home depot"),
        m("AllHome", .hardware, "allhome", "all home"),
        m("Our Home", .furniture, "our home"),
        m("Mandaue Foam", .furniture, "mandaue foam"),
        m("Blims", .furniture, "blims"),
        m("IKEA", .furniture, "ikea"),
        m("SM Home", .furniture, "sm home"),
        // electronics and appliances
        m("SM Appliance Center", .appliance, "sm appliance"),
        m("Abenson", .appliance, "abenson"),
        m("Anson's", .appliance, "ansons", "anson s"),
        m("Silicon Valley", .appliance, "silicon valley"),
        m("Octagon", .appliance, "octagon computer"),
        m("PC Express", .appliance, "pc express"),
        m("Power Mac Center", .appliance, "power mac center"),
        m("Beyond the Box", .appliance, "beyond the box"),
        m("Samsung", .appliance, "samsung experience"),
        // books, toys, pets
        m("National Book Store", .bookstore, "national book store", "nbs"),
        m("Fully Booked", .bookstore, "fully booked"),
        m("Expressions", .bookstore, "expressions stationery"),
        m("Toy Kingdom", .toys, "toy kingdom"),
        m("Toys R Us", .toys, "toys r us"),
        m("SM Cinema", .toys, "sm cinema", "sm lifestyle entertainment"),
        m("Ayala Malls Cinemas", .toys, "ayala malls cinemas"),
        m("Timezone", .toys, "timezone"),
        m("Pet Express", .pets, "pet express"),
        m("Pet Warehouse", .pets, "pet warehouse"),
        m("Pet Plus", .pets, "petplus", "pet plus"),
        // fuel
        m("Petron", .fuel, "petron"),
        m("Shell", .fuel, "pilipinas shell", "shell"),
        m("Caltex", .fuel, "caltex", "chevron philippines"),
        m("Seaoil", .fuel, "seaoil"),
        m("Phoenix", .fuel, "phoenix petroleum"),
        m("Cleanfuel", .fuel, "cleanfuel"),
        m("Unioil", .fuel, "unioil"),
        m("Jetti", .fuel, "jetti"),
        m("Flying V", .fuel, "flying v"),
        // telco, utilities, transport
        m("Globe", .telco, "globe telecom"),
        m("Smart", .telco, "smart communications"),
        m("DITO", .telco, "dito telecommunity"),
        m("PLDT", .telco, "pldt"),
        m("Converge", .telco, "converge ict"),
        m("Sky", .telco, "sky cable"),
        m("Meralco", .utility, "meralco", "manila electric"),
        m("Maynilad", .utility, "maynilad"),
        m("Manila Water", .utility, "manila water"),
        m("VECO", .utility, "visayan electric"),
        m("Davao Light", .utility, "davao light"),
        m("Grab", .transport, "grabcar", "grab philippines"),
        m("Angkas", .transport, "angkas"),
        m("LRT", .transport, "light rail transit", "lrmc"),
        m("MRT-3", .transport, "mrt 3"),
        m("NLEX", .transport, "nlex corporation"),
        m("Cebu Pacific", .transport, "cebu pacific"),
        m("Philippine Airlines", .transport, "philippine airlines"),
        m("2GO", .transport, "2go travel"),
        // online marketplaces
        m("Shopee", .online, "shopee"),
        m("Lazada", .online, "lazada"),
        m("Zalora", .clothing, "zalora"),
        m("TikTok Shop", .online, "tiktok shop"),
    ]
}
