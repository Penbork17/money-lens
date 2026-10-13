import SwiftUI

struct LaunchView: View {
    var body: some View {
        VStack(spacing: Theme.space(3)) {
            Circle()
                .strokeBorder(Theme.color.accent, lineWidth: 8)
                .frame(width: 64, height: 64)
            Text("Money Lens")
                .font(Jost.title(size: 28))
                .foregroundStyle(Theme.color.ink)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.color.base)
    }
}
