import SwiftUI

struct OnboardingView: View {
    var onComplete: () -> Void
    private let features = ["SIMPLE", "FAST", "NO CATEGORIES"]
    private let titleWords = ["TRACK", "YOUR", "SPENDING"]
    
    @State private var showContent = false
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            centralIcon
                .opacity(showContent ? 1 : 0)
                .scaleEffect(showContent ? 1 : 0.8)
            
            VStack {
                GeometryReader { geometry in
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(0..<titleWords.count, id: \.self) { index in
                            Text(titleWords[index])
                                .font(.system(size: 64, weight: .black))
                                .foregroundColor(Color(white: 0.15))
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

                VStack(spacing: 30) {
                    featuresSection
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent ? 0 : 40)
                        .animation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.7), value: showContent)
                    
                    getStartedButton
                        .opacity(showContent ? 1 : 0)
                        .offset(y: showContent ? 0 : 20)
                        .animation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.9), value: showContent)
                }
                .padding(.bottom, 20)
            }
            .padding(.horizontal, 20)
        }
        .onAppear {
            showContent = true
        }
    }
}

// MARK: - UI Components
extension OnboardingView {
    
    private var centralIcon: some View {
        Image("iconMono")
            .resizable()
            .scaledToFit()
            .frame(width: 100, height: 100)
            .animation(.spring(response: 0.8, dampingFraction: 0.75).delay(0.5), value: showContent)
    }
    
    private var featuresSection: some View {
        HStack(spacing: 10) {
            ForEach(features, id: \.self) { feature in
                Text(feature)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.black))
                    .overlay(Capsule().stroke(Color.white.opacity(0.8), lineWidth: 1))
            }
        }
    }
    
    private var getStartedButton: some View {
        Button(action: onComplete) {
            Text("Get Started")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 60)
                .background(Capsule().fill(Color.white))
        }
    }
}

#Preview {
    OnboardingView(onComplete: {})
}
