import SwiftUI

struct Jost {
    static func body(size: CGFloat = 17) -> Font {
        return Font.custom("Jost", size: size)
    }
    
    static func title(size: CGFloat = 34) -> Font {
        return Font.custom("Jost", size: size).weight(.semibold)
    }
}
