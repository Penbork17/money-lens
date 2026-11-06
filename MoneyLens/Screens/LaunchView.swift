import SwiftUI

struct LaunchView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        VStack(spacing: Theme.space(2)) {
            LensMark()
                .frame(width: 112, height: 112)
                .scaleEffect(appeared || reduceMotion ? 1 : 0.85)
                .opacity(appeared || reduceMotion ? 1 : 0)
            VStack(spacing: 4) {
                Text("Money Lens")
                    .font(Jost.title(size: 32))
                    .foregroundStyle(Theme.color.ink)
                Text("Every resibo, sorted.")
                    .font(Jost.body(size: 16))
                    .foregroundStyle(Theme.color.secondary)
            }
            .opacity(appeared || reduceMotion ? 1 : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.color.background.ignoresSafeArea())
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { appeared = true }
        }
    }
}
