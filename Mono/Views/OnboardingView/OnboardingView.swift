import SwiftUI

struct OnboardingView: View {
    var onComplete: () -> Void
    
    @State private var showContent = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    private let features: [LocalizedStringKey] = ["SIMPLE", "FAST", "UNLIMITED"]
    private let titleWords: [LocalizedStringKey] = ["TRACK", "YOUR", "SPENDING"]

    var body: some View {
        ZStack {
            Color.monoBackground.ignoresSafeArea()
            
            VStack {
                GeometryReader { geometry in
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(titleWords.indices, id: \.self) { index in
                            Text(titleWords[index])
                                .scaledFont(size: 64, weight: .black)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                                .foregroundStyle(.primary.opacity(0.85))
                                .offset(x: showContent || reduceMotion ? 0 : -geometry.size.width)
                                .opacity(showContent ? 1 : 0)
                                .animation(
                                    .spring(response: 0.8, dampingFraction: 0.75)
                                    .delay(Double(index) * 0.15 + 0.2),
                                    value: showContent
                                )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 40)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
                
                Spacer()
                
                VStack(spacing: 16) {
                    featuresSection
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent || reduceMotion ? 0 : 40)
                        .animation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.7), value: showContent)
                    
                    getStartedButton
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent || reduceMotion ? 0 : 20)
                        .animation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.9), value: showContent)
                }
                .padding(.bottom, 10)
            }
            .padding(.horizontal, 20)
            .readableColumn(maxWidth: 560)
        }
        .onAppear {
            showContent = true
        }
    }
}

extension OnboardingView {
    
    /// One row, or a column when large Dynamic Type sizes don't fit.
    private var featuresSection: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { featurePills }
            VStack(spacing: 10) { featurePills }
        }
    }

    private var featurePills: some View {
        ForEach(features.indices, id: \.self) { index in
            Text(features[index])
                .scaledFont(size: 11, weight: .bold, design: .rounded)
                .tracking(1)
                .foregroundStyle(.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .secondaryBlock(cornerRadius: 17)
        }
    }

    private var getStartedButton: some View {
        CapsuleButton(title: "GET STARTED", action: onComplete)
    }
}
