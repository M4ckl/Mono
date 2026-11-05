import Foundation
import Observation
import os

/// The one place that creates blocks: used by the inline form (no blocks yet) and the Blocks sheet.
@Observable
final class CreateBlockViewModel {
    /// Cut to `BlockName.maxLength` as it's typed.
    var name: String = "" {
        didSet {
            let limited = BlockName.limited(name)
            if limited != name { name = limited }
        }
    }
    var selectedCurrency: Currency
    var errorMessage: String?
    /// Set when the name matches an existing block; the form asks before `create(allowingDuplicate: true)`.
    var showDuplicateAlert = false

    private let repository: any BlockRepository
    /// The first main currency from Settings, read each time the form resets.
    private let defaultCurrency: () -> Currency
    /// The default the form last started from, to tell an untouched currency from one the user picked.
    private var startingCurrency: Currency

    init(repository: any BlockRepository, defaultCurrency: @escaping () -> Currency = { .pln }) {
        self.repository = repository
        self.defaultCurrency = defaultCurrency
        let currency = defaultCurrency()
        self.selectedCurrency = currency
        self.startingCurrency = currency
    }

    /// After Settings changes the default currency: an untouched form follows it; a currency the user picked stays.
    func syncDefaultCurrency() {
        let newDefault = defaultCurrency()
        if selectedCurrency == startingCurrency { selectedCurrency = newDefault }
        startingCurrency = newDefault
    }

    var isValid: Bool {
        BlockName.normalized(name) != nil
    }

    /// Returns `false` on failure or when a duplicate name needs confirming, so the form stays open.
    /// Resets the form on success: the inline form keeps its view model.
    @discardableResult
    func create(allowingDuplicate: Bool = false) -> Bool {
        guard isValid else { return false }
        if !allowingDuplicate && isDuplicateName {
            showDuplicateAlert = true
            return false
        }
        do {
            try repository.create(name: name, currency: selectedCurrency)
            name = ""
            selectedCurrency = defaultCurrency()
            startingCurrency = selectedCurrency
            return true
        } catch {
            Logger.persistence.error("Create block failed: \(error)")
            errorMessage = error.userMessage
            return false
        }
    }

    /// A failed lookup doesn't block creating: `create` reports its own errors.
    private var isDuplicateName: Bool {
        do {
            return try repository.containsBlock(named: name)
        } catch {
            Logger.persistence.error("Duplicate name check failed: \(error)")
            return false
        }
    }
}
