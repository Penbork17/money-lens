import SwiftUI

/// A paper receipt with a zig-zag tear and the lens resting on it: the
/// idle state of the scan screen.
struct ReceiptIllustration: View {
    var body: some View {
        ZStack {
            ReceiptPaper()
                .fill(Theme.color.background)
                .overlay(
                    ReceiptPaper().stroke(Theme.color.hairline, lineWidth: 1.5)
                )
                .frame(width: 130, height: 170)
                .overlay(alignment: .top) {
                    VStack(alignment: .leading, spacing: 9) {
                        Capsule().fill(Theme.color.ink.opacity(0.75)).frame(width: 60, height: 7)
                        ForEach(0..<5, id: \.self) { row in
                            HStack {
                                Capsule().fill(Theme.color.secondary.opacity(0.35))
                                    .frame(width: [52, 40, 60, 34, 46][row], height: 5)
                                Spacer()
                                Capsule().fill(Theme.color.secondary.opacity(0.35)).frame(width: 22, height: 5)
                            }
                        }
                        HStack {
                            Capsule().fill(Theme.color.ink.opacity(0.75)).frame(width: 34, height: 6)
                            Spacer()
                            Capsule().fill(Theme.color.primary).frame(width: 30, height: 6)
                        }
                    }
                    .frame(width: 100)
                    .padding(.top, 20)
                }
                .rotationEffect(.degrees(-6))
            LensMark()
                .frame(width: 92, height: 92)
                .offset(x: 58, y: 34)
        }
    }
}

/// Receipt outline with a torn zig-zag bottom edge.
struct ReceiptPaper: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let teeth = 8
        let toothWidth = rect.width / CGFloat(teeth)
        let depth: CGFloat = 7
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + 6))
        path.addQuadCurve(to: CGPoint(x: rect.minX + 6, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - 6, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + 6), control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - depth))
        for tooth in 0..<teeth {
            let x = rect.maxX - CGFloat(tooth) * toothWidth
            path.addLine(to: CGPoint(x: x - toothWidth / 2, y: rect.maxY))
            path.addLine(to: CGPoint(x: x - toothWidth, y: rect.maxY - depth))
        }
        path.closeSubpath()
        return path
    }
}

/// The lens sweeping back and forth while a receipt is read.
struct ScanningLens: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweep = false

    var body: some View {
        LensMark()
            .rotationEffect(.degrees(sweep ? 8 : -8))
            .offset(x: sweep ? 6 : -6)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { sweep = true }
            }
            .accessibilityHidden(true)
    }
}
