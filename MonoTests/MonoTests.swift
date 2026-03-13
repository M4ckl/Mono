import Testing
import Foundation
@testable import Mono

@MainActor
struct TrendAnalysisTests {

    // Helper method to generate a transaction with a specific date in the past
    @MainActor private func makeTx(amount: Int, daysAgo: Int) -> ExpenseTransaction {
        // Calculate date: current date minus N days
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: Date()) ?? Date()
        return ExpenseTransaction(amount: amount, date: date)
    }

    // TEST 1: Ideal Routine (NEEDS Scenario)
    // Validates stable spending: 100 units every single day for a month.
    // Expected distribution: 80% Needs, 20% Wants, 0% Extra.
    @Test func testRoutineStability() async throws {
        var transactions: [ExpenseTransaction] = []
        for i in 0..<30 {
            transactions.append(makeTx(amount: 100, daysAgo: i))
        }
        
        // Execute the analysis algorithm
        let result = TrendAnalysis.calculate(transactions: transactions, daysInPeriod: 30)
        
        let total = 3000 // Total sum for 30 days
        
        // Verify shares based on stable high-frequency pattern
        #expect(result.needs == Int(Double(total) * 0.8)) // Should be 2400
        #expect(result.wants == Int(Double(total) * 0.2)) // Should be 600
        #expect(result.extra == 0)
    }

    // TEST 2: Moderate Frequency & High Volatility (WANTS Scenario)
    // Validates inconsistent spending: 15 transactions over 30 days with fluctuating amounts.
    // Expected distribution: 30% Needs, 50% Wants, 20% Extra.
    @Test func testVariableWants() async throws {
        var transactions: [ExpenseTransaction] = []
        // Generate 15 purchases alternating between 100 and 500
        for i in 0..<15 {
            transactions.append(makeTx(amount: i % 2 == 0 ? 100 : 500, daysAgo: i * 2))
        }
        
        let total = transactions.reduce(0) { $0 + $1.amount }
        let result = TrendAnalysis.calculate(transactions: transactions, daysInPeriod: 30)
        
        // Verify weights for volatile lifestyle behavior
        #expect(result.needs == Int(Double(total) * 0.3))
        #expect(result.wants == Int(Double(total) * 0.5))
        #expect(result.extra == Int(Double(total) * 0.2))
    }

    // TEST 3: Rare Large Purchases (EXTRA Scenario)
    // Simulates infrequent behavior: only 2 large transactions for the entire month.
    // Expected distribution: 10% Needs, 20% Wants, 70% Extra.
    @Test func testRareBigPurchases() async throws {
        let transactions = [
            makeTx(amount: 5000, daysAgo: 5),
            makeTx(amount: 10000, daysAgo: 20)
        ]
        
        let total = 15000
        let result = TrendAnalysis.calculate(transactions: transactions, daysInPeriod: 30)
        
        // Verify classification as anomalous/large expense
        #expect(result.extra == Int(Double(total) * 0.7)) // Should be 10500
        #expect(result.needs == Int(Double(total) * 0.1)) // Should be 1500
    }
}
