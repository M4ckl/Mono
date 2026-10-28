import Foundation

/// The Settings → Backup file: every block with its full expense history, as JSON. Amounts are strings, so
/// `Decimal` round-trips exactly. Pure value type: `DataBackup` reads and writes the models.
nonisolated struct BackupArchive: Codable, Equatable, Sendable {
    static let currentVersion = 1
    /// A larger file is refused before it is decoded.
    static let maxFileSize = 50 * 1024 * 1024

    var version = BackupArchive.currentVersion
    var createdAt: Date
    var blocks: [Block]

    struct Block: Codable, Equatable, Sendable {
        var id: UUID
        var name: String
        var currency: String
        var order: Int
        var createdAt: Date
        var expenses: [Expense]
    }

    struct Expense: Codable, Equatable, Sendable {
        var id: UUID
        var amount: String
        var name: String?
        var date: Date
        var timeZoneID: String?
    }

    var expenseCount: Int {
        blocks.reduce(0) { $0 + $1.expenses.count }
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.formatted(Self.dateStyle))
        }
        return try encoder.encode(self)
    }

    /// Decodes and validates: a known version, known currencies, non-empty names, amounts from 0 to
    /// `ExchangeRate.maxConvertedAmount`. Anything else rejects the whole file, so nothing is half-restored.
    static func decode(_ data: Data) throws -> BackupArchive {
        guard data.count <= maxFileSize else { throw BackupError.unreadableFile }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            return try Date(text, strategy: dateStyle)
        }
        let archive: BackupArchive
        do {
            archive = try decoder.decode(BackupArchive.self, from: data)
        } catch {
            throw BackupError.unreadableFile
        }
        guard archive.version <= currentVersion else { throw BackupError.newerVersion }
        for block in archive.blocks {
            guard BlockName.normalized(block.name) != nil, Currency(rawValue: block.currency) != nil else {
                throw BackupError.invalidContent
            }
            guard block.expenses.allSatisfy({ amount(from: $0.amount) != nil }) else {
                throw BackupError.invalidContent
            }
        }
        return archive
    }

    /// `nil` unless the text is a plain number from 0 to `ExchangeRate.maxConvertedAmount`.
    static func amount(from text: String) -> Decimal? {
        guard let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")),
              !value.isNaN, value >= 0, value <= ExchangeRate.maxConvertedAmount else { return nil }
        return value.roundedToCents()
    }

    static func text(for amount: Decimal) -> String {
        NSDecimalNumber(decimal: amount).description(withLocale: Locale(identifier: "en_US_POSIX"))
    }

    /// The suggested file name, e.g. "Mono Backup 2026-10-28".
    static func fileName(on date: Date) -> String {
        "Mono Backup \(date.formatted(.iso8601.year().month().day()))"
    }

    private static let dateStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
}

nonisolated enum BackupError: LocalizedError, Equatable {
    case unreadableFile
    case newerVersion
    case invalidContent

    var errorDescription: String? {
        switch self {
        case .unreadableFile:
            String(localized: "This file isn't a Mono backup.")
        case .newerVersion:
            String(localized: "This backup was made by a newer version of Mono. Update the app first.")
        case .invalidContent:
            String(localized: "This backup is damaged. Nothing was changed.")
        }
    }
}
