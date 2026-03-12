import StoreKit
import SwiftUI

@Observable
class StoreManager {
    static let shared = StoreManager()
    
    var products: [Product] = []
    var isPremium: Bool = false {
        didSet {
            UserDefaults.standard.set(isPremium, forKey: "isPremiumUser")
        }
    }
    
    private var updates: Task<Void, Never>?

    init() {
        self.isPremium = UserDefaults.standard.bool(forKey: "isPremiumUser")
        self.updates = observeTransactionUpdates()
        Task {
            await updateCustomerProductStatus()
        }
    }

    func loadProducts() async {
        do {
            self.products = try await Product.products(for: ["com.mono.plus.monthly"])
        } catch {
            print("Failed to load products: \(error)")
        }
    }

    func purchase(_ product: Product) async {
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await updateCustomerProductStatus()
                await transaction.finish()
            default: break
            }
        } catch {
            print("Purchase failed")
        }
    }
    
    func restorePurchases() async {
        try? await AppStore.sync()
        await updateCustomerProductStatus()
    }

    @MainActor
    func updateCustomerProductStatus() async {
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result {
                if transaction.revocationDate == nil {
                    self.isPremium = true
                    return
                }
            }
        }
        self.isPremium = false
    }

    private func observeTransactionUpdates() -> Task<Void, Never> {
        Task.detached {
            for await _ in Transaction.updates {
                await self.updateCustomerProductStatus()
            }
        }
    }

    func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified: throw StoreError.failedVerification
        case .verified(let safe): return safe
        }
    }
}

enum StoreError: Error {
    case failedVerification
}
