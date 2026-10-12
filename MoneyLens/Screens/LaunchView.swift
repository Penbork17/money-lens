import SwiftUI

struct LaunchView: View {
    var body: some View {
        VStack(spacing: Theme.space(3)) {
            Circle()
                .strokeBorder(Theme.color.accent, lineWidth: 4)
                .frame(width: 60, height: 60)
            Text("Money Lens")
                .font(Jost.title(size: 28))
                .foregroundColor(Theme.color.ink)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.color.base)
    }
}
