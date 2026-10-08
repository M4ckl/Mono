import SwiftUI

struct OnboardingView: View {
    var onComplete: () -> Void
    
    @State private var showContent = false
    
    private let features = ["SIMPLE", "FAST", "UNLIMITED"]
    private let titleWords = ["TRACK", "YOUR", "SPENDING"]

    var body: some View {
        ZStack {
            Color.monoBackground.ignoresSafeArea()
            
            VStack {
                GeometryReader { geometry in
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(0..<titleWords.count, id: \.self) { index in
                            Text(titleWords[index])
                                .font(.system(size: 64, weight: .black))
                                .foregroundStyle(.primary.opacity(0.85))
                                .offset(x: showContent ? 0 : -geometry.size.width)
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
                }
                
                Spacer()
                
                VStack(spacing: 16) {
                    featuresSection
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent ? 0 : 40)
                        .animation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.7), value: showContent)
                    
                    getStartedButton
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent ? 0 : 20)
                        .animation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.9), value: showContent)
                }
                .padding(.bottom, 10)
            }
            .padding(.horizontal, 20)
        }
        .onAppear {
            showContent = true
        }
    }
}

extension OnboardingView {
    
    private var featuresSection: some View {
        HStack(spacing: 10) {
            ForEach(features, id: \.self) { feature in
                Text(feature)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassCard(cornerRadius: 17)
            }
        }
    }

    private var getStartedButton: some View {
        CapsuleButton(title: "GET STARTED", action: onComplete)
    }
}
