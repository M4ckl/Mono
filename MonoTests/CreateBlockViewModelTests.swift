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

    @Test func duplicateNameAsksBeforeCreating() throws {
        let container = try makeContainer()
        let repository = SwiftDataBlockRepository(context: container.mainContext)
        try repository.create(name: "Food", currency: .pln)
        let viewModel = CreateBlockViewModel(repository: repository)
        viewModel.name = " food "

        #expect(!viewModel.create())
        #expect(viewModel.showDuplicateAlert)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<SpendingBlock>()) == 1)

        #expect(viewModel.create(allowingDuplicate: true))
        #expect(try container.mainContext.fetchCount(FetchDescriptor<SpendingBlock>()) == 2)
    }

    @Test func uniqueNameDoesNotAskAndResetsForm() throws {
        let container = try makeContainer()
        let repository = SwiftDataBlockRepository(context: container.mainContext)
        try repository.create(name: "Food", currency: .pln)
        let viewModel = CreateBlockViewModel(repository: repository)
        viewModel.name = "Travel"

        #expect(viewModel.create())
        #expect(!viewModel.showDuplicateAlert)
        #expect(viewModel.name.isEmpty)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<SpendingBlock>()) == 2)
    }

    @Test func duplicateConfirmationKeepsNameUntilConfirmed() throws {
        let container = try makeContainer()
        let repository = SwiftDataBlockRepository(context: container.mainContext)
        try repository.create(name: "Food", currency: .pln)
        let viewModel = CreateBlockViewModel(repository: repository)
        viewModel.name = "FOOD"

        #expect(!viewModel.create())

        #expect(viewModel.name == "FOOD")
        #expect(viewModel.errorMessage == nil)
    }

    @Test func invalidNameNeverShowsDuplicateAlert() throws {
        let container = try makeContainer()
        let repository = SwiftDataBlockRepository(context: container.mainContext)
        let viewModel = CreateBlockViewModel(repository: repository)
        viewModel.name = "  "

        #expect(!viewModel.create())
        #expect(!viewModel.showDuplicateAlert)
    }

    @Test func failedLookupFallsThroughToCreateAndReportsItsError() {
        let viewModel = CreateBlockViewModel(repository: FailingBlockRepository())
        viewModel.name = "Food"

        #expect(!viewModel.create())

        #expect(!viewModel.showDuplicateAlert)
        #expect(viewModel.errorMessage != nil)
    }
}
