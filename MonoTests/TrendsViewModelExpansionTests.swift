import Testing
import Foundation
@testable import Mono

@MainActor
struct TrendsViewModelExpansionTests {
    
    @Test func togglesBlocksIndependently() {
        let viewModel = TrendsViewModel(now: date(2026, 9, 15), calendar: calendar)
        let first = UUID(), second = UUID()
        
        #expect(!viewModel.isExpanded(first))
        viewModel.toggleBlock(first)
        viewModel.toggleBlock(second)
        #expect(viewModel.isExpanded(first) && viewModel.isExpanded(second))
        
        viewModel.toggleBlock(first)
        #expect(!viewModel.isExpanded(first) && viewModel.isExpanded(second))
    }
}
