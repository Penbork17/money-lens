import SwiftUI

struct OnboardingView: View {
    @StateObject private var settings = AppSettings.shared
    @State private var step: OnboardingStep = .welcome
    @State private var selectedCurrency: String = "PHP"
    @Environment(\.dismiss) private var dismiss
    
    enum OnboardingStep {
        case welcome
        case currency
    }
    
    let currencies = ["PHP", "USD", "EUR", "GBP", "JPY", "AUD", "CAD", "CNY", "SGD", "HKD"]
    
    var body: some View {
        VStack(spacing: Theme.space(3)) {
            if step == .welcome {
                VStack(spacing: Theme.space(3)) {
                    Circle()
                        .strokeBorder(Theme.color.accent, lineWidth: 4)
                        .frame(width: 60, height: 60)
                    Text("Money Lens")
                        .font(Jost.title(size: 28))
                        .foregroundColor(Theme.color.ink)
                    Text("Track receipts fast")
                        .font(Jost.body(size: 17))
                        .foregroundColor(Theme.color.ink)
                    
                    Spacer()
                    
                    Button(action: {
                        selectedCurrency = settings.defaultCurrencyCode.isEmpty ? "PHP" : settings.defaultCurrencyCode
                        step = .currency
                    }) {
                        Text("Get Started")
                            .font(Jost.body(size: 17))
                            .foregroundColor(Theme.color.base)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Theme.color.accent)
                            .cornerRadius(Theme.radius)
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                VStack(spacing: Theme.space(3)) {
                    Text("Choose default currency")
                        .font(Jost.title(size: 28))
                        .foregroundColor(Theme.color.ink)
                        .multilineTextAlignment(.center)
                    
                    Text("This applies to new receipts only")
                        .font(Jost.body(size: 17))
                        .foregroundColor(Theme.color.ink)
                        .multilineTextAlignment(.center)
                    
                    ScrollView {
                        VStack(spacing: Theme.space(1)) {
                            ForEach(currencies, id: \.self) { currency in
                                Button(action: {
                                    selectedCurrency = currency
                                }) {
                                    HStack {
                                        Text(currency)
                                            .font(Jost.body(size: 17))
                                            .foregroundColor(Theme.color.ink)
                                        Spacer()
                                        if selectedCurrency == currency {
                                            Circle()
                                                .fill(Theme.color.accent)
                                                .frame(width: 12, height: 12)
                                        }
                                    }
                                    .padding(Theme.space(1))
                                    .frame(maxWidth: .infinity)
                                    .background(
                                        RoundedRectangle(cornerRadius: Theme.radius)
                                            .stroke(selectedCurrency == currency ? Theme.color.accent : Theme.color.ink.opacity(0.2), lineWidth: 2)
                                    )
                                }
                                .frame(height: 44)
                            }
                        }
                    }
                    
                    Spacer()
                    
                    Button(action: {
                        settings.defaultCurrencyCode = selectedCurrency
                        settings.hasOnboarded = true
                        dismiss()
                    }) {
                        Text("Done")
                            .font(Jost.body(size: 17))
                            .foregroundColor(Theme.color.base)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Theme.color.accent)
                            .cornerRadius(Theme.radius)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(Theme.space(3))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.color.base)
        .keyboardSafe()
    }
}

extension View {
    func keyboardSafe() -> some View {
        self
    }
}
