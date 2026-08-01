import Testing
import Foundation
@testable import Mono_Beta

@MainActor
struct TrendAnalysisTests {

    @MainActor private func makeTx(amount: Int, daysAgo: Int) -> ExpenseTransaction {
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: Date()) ?? Date()
        return ExpenseTransaction(amount: amount, date: date)
    }

    @Test func testRoutineStability() async throws {
        var transactions: [ExpenseTransaction] = []
        for i in 0..<30 {
            transactions.append(makeTx(amount: 100, daysAgo: i))
        }
        
        let result = TrendAnalysis.calculate(transactions: transactions, daysInPeriod: 30)
        
        let total = 3000
        
        #expect(result.needs == Int(Double(total) * 0.8))
        #expect(result.wants == Int(Double(total) * 0.2))
        #expect(result.extra == 0)
    }

    @Test func testVariableWants() async throws {
        var transactions: [ExpenseTransaction] = []
        for i in 0..<15 {
            transactions.append(makeTx(amount: i % 2 == 0 ? 100 : 500, daysAgo: i * 2))
        }
        
        let total = transactions.reduce(0) { $0 + $1.amount }
        let result = TrendAnalysis.calculate(transactions: transactions, daysInPeriod: 30)
        
        #expect(result.needs == Int(Double(total) * 0.3))
        #expect(result.wants == Int(Double(total) * 0.5))
        #expect(result.extra == Int(Double(total) * 0.2))
    }

    @Test func testRareBigPurchases() async throws {
        let transactions = [
            makeTx(amount: 5000, daysAgo: 5),
            makeTx(amount: 10000, daysAgo: 20)
        ]
        
        let total = 15000
        let result = TrendAnalysis.calculate(transactions: transactions, daysInPeriod: 30)
        
        #expect(result.extra == Int(Double(total) * 0.7))
        #expect(result.needs == Int(Double(total) * 0.1))
    }
}
