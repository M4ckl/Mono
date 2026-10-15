import Testing
import Foundation
import SwiftData
@testable import Mono

@MainActor
struct CreateBlockViewModelTests {

    @Test func whitespaceNameIsInvalidAndNotSaved() throws {
        let container = try makeContainer()
        let viewModel = CreateBlockViewModel(repository: SwiftDataBlockRepository(context: container.mainContext))
        viewModel.name = "   "

        #expect(!viewModel.isValid)
        #expect(!viewModel.create())
        #expect(try container.mainContext.fetchCount(FetchDescriptor<SpendingBlock>()) == 0)
    }

    @Test func createSavesTrimmedNameAndCurrency() throws {
        let container = try makeContainer()
        let viewModel = CreateBlockViewModel(repository: SwiftDataBlockRepository(context: container.mainContext))
        viewModel.name = " Travel "
        viewModel.selectedCurrency = .eur

        #expect(viewModel.create())

        let block = try #require(try container.mainContext.fetch(FetchDescriptor<SpendingBlock>()).first)
        #expect(block.name == "Travel")
        #expect(block.currencyCode == .eur)
    }
}
