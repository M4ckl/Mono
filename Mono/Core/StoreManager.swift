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
    
    private var updateListenerTask: Task<Void, Never>? = nil

    private init() {
        self.isPremium = UserDefaults.standard.bool(forKey: "isPremiumUser")
        self.updateListenerTask = observeTransactionUpdates()
        Task {
            await updateCustomerProductStatus()
        }
    }
    
    deinit {
        updateListenerTask?.cancel()
    }

    func loadProducts() async {
        do {
            self.products = try await Product.products(for: ["com.mono.plus.monthly"])
        } catch {
            print("Failed to load products: \(error)")
        }
    }
    
    func purchase(_ product: Product) async throws {
        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            let transaction = try checkVerified(verification)
            await updateCustomerProductStatus()
            await transaction.finish()
        case .userCancelled, .pending:
            break
        @unknown default:
            break
        }
    }
    
    func restorePurchases() async throws {
        try await AppStore.sync()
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
