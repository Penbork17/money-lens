import SwiftUI

/// Jost type scale. Every size is relative to a system text style so it
/// follows the user's Dynamic Type setting.
struct Jost {
    static func display(size: CGFloat = 40) -> Font {
        .custom("Jost", size: size, relativeTo: .largeTitle).weight(.semibold)
    }

    static func title(size: CGFloat = 28) -> Font {
        .custom("Jost", size: size, relativeTo: .title).weight(.semibold)
    }

    static func headline(size: CGFloat = 17) -> Font {
        .custom("Jost", size: size, relativeTo: .headline).weight(.medium)
    }

    static func body(size: CGFloat = 17) -> Font {
        .custom("Jost", size: size, relativeTo: .body)
    }

    static func caption(size: CGFloat = 14) -> Font {
        .custom("Jost", size: size, relativeTo: .caption)
    }
}
