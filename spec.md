# Mono — Technical Specification

> The project's main technical reference. It describes **what the app is**, **how it is built today**, and **the architecture and stack it is moving to**. When code and this document disagree, fix one of them; don't let them drift apart.
>
> Status legend: ✅ in place · 🟡 partially in place · 🔲 target (not done yet)

---

## 1. Product

Mono is a minimalist, **local-first** iOS personal finance tracker. No backend, no account, no third-party dependencies. All data stays on the device.

Core concepts:

| Concept | Description |
|---|---|
| **Spending block** | A user-named spending category with its own currency (e.g. "Food · PLN"). The user sets the order of blocks. |
| **Expense** | An amount logged against one block at a point in time. Always stored in the block's currency. |
| **Trends** | A month-by-month view of each block: total spent, a per-day spending line chart, and a heuristic needs / extra / wants split. |

### 1.1 Feature scope

| # | Feature | Status |
|---|---|---|
| F1 | Onboarding shown on first launch (`hasSeenOnboarding`) | ✅ |
| F2 | Create a block (name + currency); inline when there are no blocks, as a sheet otherwise | ✅ |
| F3 | Quick expense entry on the main screen: amount, entry currency, target block; commit by dragging the knob of the slide-to-add button to the right end | ✅ |
| F4 | Convert the entry currency to the block currency on save | ✅ (hard-coded rates) |
| F5 | Blocks list showing today's total and a comparison with yesterday | ✅ |
| F6 | Edit mode: long-press jiggle, delete one block, delete all, drag to reorder | ✅ |
| F7 | Edit a block: rename, change currency and convert past transactions at a user-adjustable rate; latest 5 transactions with swipe-to-delete; full history (sort by date or amount, swipe-to-delete) | ✅ |
| F8 | Trends: month + year picker sheet from a bottom button (2 years back up to December 2100), one collapsible glass card per block (collapsed: name + month total; expanded: total on the leading edge, needs/extra/wants, per-day line chart — tap a day to see its total) | ✅ |
| F9 | View, edit and delete individual transactions | 🟡 History list, swipe-to-delete and an optional expense name (V3) are in place; editing a transaction is 🔲 |
| F10 | Themes ("6 themes, one style" per README) | 🔲 |
| F11 | Localization (String Catalog) | ✅ `Localizable.xcstrings`: English source + pl, de, hi, es, ru, uk. Language is picked in Settings (`AppLanguage`, default System; a `SettingsMenuPicker` system menu; its label detached on the locale re-render / fast scroll, so the choice applies ~0.45s after the menu closes and the `settlesMenus()` scroll view holds still meanwhile): the root sets `.environment(\.locale)` so `Text` switches at once, and `AppleLanguages` is written so `String(localized:)` follows from the next launch |
| F12 | **iCloud Backup** (Settings → iCloud Backup): **Back Up Now** encodes every block with its full expense history as a `BackupArchive` (v1 JSON: ids, names, currency codes, order, `createdAt`; per expense id, amount as a string so `Decimal` round-trips, name, date with fractional seconds, `timeZoneID`) and saves it to the user's **private CloudKit database** (`CloudKitBackupStore`, container `iCloud.mikhailromaniuk.Mono`, one `Backup` record with the fixed id `latest-backup` — no query index needed — holding the JSON as a `CKAsset` plus `createdAt` / `blockCount` / `expenseCount`). One backup per iCloud account; a new one replaces it. **Back Up Daily** (off by default) backs up on activation when the last backup from this iPhone is older than 24 h (`CloudBackup.backUpIfDue`). An empty store is never backed up (`nothingToBackUp`), so a fresh install can't wipe the iCloud copy. **Restore from iCloud** shows the backup's date and counts in "Restore from iCloud?", then downloads, validates the whole archive (≤ 50 MB, known version, known currencies, non-empty names, amounts 0…`ExchangeRate.maxConvertedAmount`) and `DataBackup.restore` replaces all data in one save (rolled back on failure; ids kept so widget settings still match). Settings stay. Errors: not signed in, offline, iCloud full, no backup, not set up (`iCloudNotSetUp`: bad container / entitlement, or the schema missing in this environment). Backups and restores run one at a time (`CloudBackup` queues them), so a daily backup can't upload pre-restore data after a restore. Errors are logged as domain + code only (`Error.logDescription`). **Release checklist: deploy the CloudKit schema (`Backup` record type) to Production in the CloudKit Console after any change to it** — TestFlight / App Store builds use Production, where record types are never auto-created, so every backup fails until it's deployed; Xcode builds use Development, a separate database. **Backup history and shrink protection:** every backup is also saved to one of the fixed history records `backup-slot-0…4` (same `Backup` type and fields, no query, so no schema change) in the same `modifyRecords` call as `latest-backup`; the slot is the first missing one, else the oldest, and a latest backup no slot holds yet (made by an older version) is copied into a slot first (`BackupHistory`). Settings → iCloud Backup → Restore an earlier backup lists them (confirm, then `DataBackup.restore`). An automatic backup that would be much smaller than iCloud's (`BackupShrinkCheck`: iCloud ≥ 10 expenses and local < half, or ≥ 4 blocks and local < half) is skipped and sets `CloudBackupSettings.isAutomaticPaused` (a note in the card; cleared by any successful backup or restore); Back Up Now asks "Replace the iCloud backup?" first. Later: restore offer during onboarding, delete iCloud backup | ✅ |
| F13 | ~~Expense name suggestions~~: removed (Oct 2026) — the keyboard bar broke the layout. The name and amount fields share one focus value (`ExpenseEntryCard.Field`), so switching between them only changes the keyboard type | — |
| F14 | Home-screen widget (`MonoWidget` extension). Small: top-left "TOTAL SPENT" (all blocks) or "SPENT <BLOCK>" (one block), "IN <MONTH>" on a second line, over amount + currency (no THIS MONTH header); every amount is in the widget currency and the text follows the app language (`WidgetSnapshot.languageCode` → `\.locale`). Medium: the same, a small chart top-right and NEEDS/EXTRA/WANTS pills below. Large: 2–3 chosen blocks, each laid out like medium. Tapping opens the expense entry (`mono://add-expense`, amount focused). Configured in Settings → Widget (source per small/medium, large blocks, widget currency); language and widget changes refresh it | ✅ |
| F15 | **Voice entry (planned, not in the app)**: a mic button on the expense card opens a sheet that listens and turns speech like "35 on groceries and 15 on coffee" into expenses, on every iPhone (no Apple Intelligence). Plan: on-device transcription with **Speech** `SpeechAnalyzer` (`SpeechTranscriber`, else `DictationTranscriber`; app language; block names as contextual strings) → a pure, local rule parser (digits / decimals / thousands, spelled-out numbers via `NumberFormatter.spellOut` only when no digits were said, currencies from symbols and words, filler words dropped; word lists per language) → block matching (same name, prefix, shared stem, close spelling, shared categories like coffee ↔ Restaurants, then `NLEmbedding` closeness; no match = new block named after the item; an amount alone = the selected block). Settings → Voice entry: Mic button (hide) and Review before saving (editable drafts vs. saved at once); a block that doesn't exist is always asked about before it's created. Needs `NSMicrophoneUsageDescription`; audio never stored, transcripts parsed on device and never logged; no server speech recognition or cloud LLMs. A first version was built (Oct 2026) and removed before release; it is kept in `git stash` "voice-entry" | 🔲 |

### 1.2 Non-goals
- No server sync, analytics SDKs or remote config. The only cloud use is the optional iCloud Backup (F12) to the user's own private CloudKit database; live iCloud sync would be optional and comes later (see §9).
- No live exchange-rate feeds for now. Rates are static and the user can override them.

---

## 2. Platform & toolchain

| Item | Value |
|---|---|
| Platform | iOS, iPhone only (`TARGETED_DEVICE_FAMILY = 1`), **including iPhone Duo** (outer display, inner display, partially folded; every pose). Layout rules: §8.4 |
| Orientations | **Portrait only** on iPhone (`INFOPLIST_KEY_UISupportedInterfaceOrientations = UIInterfaceOrientationPortrait`, app target, Debug + Release; landscape was turned off by the user, T-101). The `_iPad` orientation key is still set but has no effect (`TARGETED_DEVICE_FAMILY = 1`). The iPhone Duo inner display still resizes and can be held wide, so the layout must still adapt (§8.4) |
| SDK | Xcode 27.1 / iOS SDK 27.1 (needed for `ArrangementView` and `toolbarVerticalEdge`; runtime-gated with `#available(iOS 27.1, *)`, §8.4) |
| Deployment target | **iOS 26.6**, set once at the project level ✅ (Liquid Glass `.glassEffect` needs iOS 26 or later) |
| Xcode project | `Mono.xcodeproj` |
| Targets | `Mono` (app), `MonoTests` (unit), `MonoUITests` (UI) |
| Schemes | `Mono` |
| Info.plist | Fully generated (`GENERATE_INFOPLIST_FILE`, `INFOPLIST_KEY_*` build settings); no plist file. Launch screen: `Launch Screen.storyboard` |
| Bundle IDs | App: `mikhailromaniuk.Mono` (Debug and Release); `mikhailromaniuk.MonoTests`, `mikhailromaniuk.MonoUITests` |
| App category | `public.app-category.finance` |
| Source layout | `Mono/` is a **file-system-synchronized group**. New files on disk are picked up automatically, with no `project.pbxproj` edits |
| Dependencies | None (Apple frameworks only). This is a hard rule |

### 2.1 Swift / compiler settings

| Setting | Current | Target |
|---|---|---|
| `SWIFT_VERSION` | 6.0 ✅ | keep (strict concurrency checking on) |
| `SWIFT_DEFAULT_ACTOR_ISOLATION` | `MainActor` ✅ | keep |
| `SWIFT_APPROACHABLE_CONCURRENCY` | `YES` ✅ | keep |

Because default isolation is `MainActor`, every type is main-actor isolated unless it is marked `nonisolated`. Pure logic types (services, value types) that should run anywhere must be marked `nonisolated` explicitly.

### 2.2 Build & test

```bash
# Build
xcodebuild -project Mono.xcodeproj -scheme Mono \
  -destination 'platform=iOS Simulator,name=iPhone Air,OS=27.0' build

# All unit tests
xcodebuild -project Mono.xcodeproj -scheme Mono \
  -destination 'platform=iOS Simulator,name=iPhone Air,OS=27.0' test -only-testing:MonoTests

# One suite / test (Swift Testing names)
xcodebuild ... test -only-testing:MonoTests/TrendAnalysisTests
```

Use any installed **iOS 27** simulator (`xcrun simctl list devices`) (the app targets 26.6, so 26.6+ simulators also work).

---

## 3. Technology stack

"Modern Swift stack" in this project means the following. Use the right-hand column; don't introduce the left.

| Concern | Use | Don't use |
|---|---|---|
| UI | **SwiftUI** | UIKit views / storyboards (except the launch storyboard) |
| Observation | **Observation** (`@Observable`, `@Bindable`, `@State` ownership) | `ObservableObject`, `@Published`, `@StateObject`, `@ObservedObject`, Combine |
| Persistence | **SwiftData** (`@Model`, `@Query`, `ModelContext`, `VersionedSchema`) | Core Data, `UserDefaults` for domain data, files |
| Concurrency | **Swift Concurrency** (`async/await`, `Task`, `Task.sleep(for:)`, `.task {}` modifier), Swift 6 strict checking | `DispatchQueue.main.asyncAfter`, GCD, completion handlers |
| Navigation | `NavigationStack` + `navigationDestination`, `sheet`, `fullScreenCover`; `paneSheet` where a screen can sit in a two-pane pane; the block editor is pushed in the Blocks pane (§8.4.2) | `NavigationView` |
| Charts | **Swift Charts** for standard charts. Exception by decision: the Trends day chart is a custom `Canvas` monotone spline with edge overrun (`SpendingLineChart`), a look Swift Charts can't reproduce | custom drawing for standard charts |
| Haptics | **`.sensoryFeedback(_:trigger:)`** in views | `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator` |
| Formatting | **`FormatStyle`** (`.formatted(...)`, `Decimal.FormatStyle.Currency`, `Date.FormatStyle`) | creating `DateFormatter` / `NumberFormatter` on the fly |
| Money | **`Decimal`** | `Double` for stored amounts |
| Visual style | **Liquid Glass** (`.glassEffect`) via the shared `glassCard()` / `CapsuleButton` | ad-hoc card/button styles |
| Small settings | `@AppStorage` | — |
| Localization | **String Catalog** (`Localizable.xcstrings`) ✅ | hard-coded user-facing strings |
| Testing | **Swift Testing** (`import Testing`, `@Test`, `#expect`) for unit tests; XCTest only for UI tests | XCTest for new unit tests |
| Logging | `os.Logger` | `print` |

---

## 4. Architecture: MVVM

### 4.1 Layers

```
┌──────────────────────────────────────────────────────────┐
│  App            composition root: ModelContainer, DI     │
├──────────────────────────────────────────────────────────┤
│  Views          SwiftUI. Layout, animation, gestures,    │
│                 haptics, @Query reads. No business logic │
├──────────────────────────────────────────────────────────┤
│  ViewModels     @Observable @MainActor final classes.    │
│                 Screen state + user intents. No SwiftUI  │
├──────────────────────────────────────────────────────────┤
│  Services       Repositories (persistence), converters,  │
│                 analytics. Protocol-based, testable      │
├──────────────────────────────────────────────────────────┤
│  Models         SwiftData @Model + domain value types    │
└──────────────────────────────────────────────────────────┘
```

Dependencies point **downward only**. Views know ViewModels, ViewModels know Services and Models, and Services know Models. Nothing below a layer imports anything above it.

### 4.2 Layer rules

**Views**
- Read lists reactively with **`@Query`**. This is SwiftData's live-update mechanism and the one sanctioned way for views to touch the store directly. Pass query results into ViewModel methods where logic needs them.
- **Never write** to `ModelContext` directly. Every insert, delete and mutation goes through a ViewModel intent.
- Own all presentation concerns: `withAnimation`, transitions, gestures, `@FocusState`, `.sensoryFeedback`.
- Hold the ViewModel in `@State private var viewModel`, and pass it to children as a plain property, or with `@Bindable` when children need bindings.
- Keep views small. Split out a subview once a `body` passes about 80 lines, and use `private extension` blocks for sections (the existing convention).

**ViewModels**
- `@Observable final class XxxViewModel`. Main-actor isolated (the default).
- `import Foundation` + `Observation` (and `SwiftData` when they handle models). **Don't import `SwiftUI`**. They must not reference `withAnimation`, `DragGesture.Value`, `Color`, `CGFloat` layout constants or UIKit haptics. A view that wants animation wraps the intent call: `withAnimation { viewModel.delete(block) }`.
- Expose **state** (stored properties, read-only where possible with `private(set)`), **derived state** (computed properties) and **intents** (methods named after the user action: `addExpense()`, `deleteBlock(_:)`, `moveBlock(from:to:)`).
- Receive dependencies through `init` as **protocols** (see §6), never as concrete singletons.
- Use `Task` + `try await Task.sleep(for:)` for time-based state (toasts, "ADDED" label), and store the task so it can be cancelled.

**Services**
- Hold business rules that are not tied to one screen: persistence, currency conversion, aggregation, trend analysis.
- Pure calculators (`TrendAnalysis`, chart aggregation) are `nonisolated` structs or enums with static functions that take value inputs. They are trivially testable.

**Models**
- SwiftData `@Model` classes hold persisted data and *cheap* derived values only.
- Domain value types (`Currency`, `SpendingEntry`, `DayPoint`) are `struct`/`enum`, `Sendable`, `Hashable`.

### 4.3 Dependency injection ✅

`MonoApp` opens the store after the first frame and injects one `ModelContainer` and one `AppDependencies`:

```swift
@main
struct MonoApp: App {
    @State private var store: StoreState = .loading      // .loading → LaunchView, .failed → DatabaseErrorView

    var body: some Scene {
        WindowGroup {
            switch store {
            case .ready(let container, let dependencies, let mainViewModel):
                MonoMainView(viewModel: mainViewModel)     // or OnboardingView first
                    .modelContainer(container)
                    .environment(dependencies)
            /* … */
            }
        }
        // .task { openStore() }: ModelContainer.mono() → AppDependencies(context:) → MonoMainViewModel
    }
}

@Observable final class AppDependencies {
    let blocks: any BlockRepository
    let expenses: any ExpenseRepository
    let converter: any CurrencyConverter
    let settings: any SettingsStore
    // init(context:) builds the SwiftData-backed implementations
}
```

Screens create their ViewModel from the environment once, in `init`. `State(initialValue:)` is evaluated only on first creation:

```swift
// MonoMainView, in the action that opens Blocks:
blocksViewModel = BlocksViewModel(repository: deps.blocks, expenses: deps.expenses,
                                  converter: deps.converter, defaultCurrency: defaultCurrency)

struct BlocksView: View {
    @State private var viewModel: BlocksViewModel
    init(viewModel: BlocksViewModel) { _viewModel = State(initialValue: viewModel) }
}
```

Previews and tests inject in-memory or fake implementations the same way.

> **Current state ✅:** `MonoApp` doesn't open the store in `init`: it shows `LaunchView` (a SwiftUI copy of the launch storyboard) and opens it in `.task` after the first frame, so a backup or migration never holds the system launch screen. It stays on the main actor because the schema models and the migration stage are main-actor isolated. `App/AppDependencies.swift` holds the SwiftData repositories and the converter. Parent views read it from the environment and build child ViewModels (`MonoApp` → `MonoMainView`, `MonoMainView` → `BlocksView`; `BlocksViewModel.edit(_:)` builds the `EditBlockViewModel` once per open). No view touches `ModelContext`.

---

## 5. Data model

### 5.1 Persisted (SwiftData)

```
SpendingBlock 1 ───< * ExpenseTransaction
              (cascade delete, inverse: ExpenseTransaction.block)
```

**`SpendingBlock`** (`Models/SpendingBlock.swift`)

| Property | Type (current) | Type (target) | Notes |
|---|---|---|---|
| `id` | `UUID` | `UUID` | Stable identity for UI (`Identifiable`) |
| `name` | `String` | `String` | Non-empty after trimming whitespace: `BlockName.normalized` is the one rule; the repository stores the trimmed name and throws `.emptyName` ✅ |
| `currency` | `String` (raw `Currency`) + `currencyCode: Currency?` (nil + logged fault if unknown) ✅ | same | See §5.3 |
| `order` | `Int` | `Int` | User sort order. 0-based, contiguous (delete renumbers) ✅ |
| `createdAt` | `Date` ✅ (V2; `distantPast` for migrated blocks) | same | Tie-breaker: lists sort by `SpendingBlock.displayOrder` = `order`, then `createdAt` |
| `transactions` | `[ExpenseTransaction]` | same | `@Relationship(deleteRule: .cascade, inverse: \ExpenseTransaction.block)` |

Computed: `totals(on:calendar:)` (day + previous day, for the card) built on `total(onDayOf:calendar:)`, which judges each expense by its own entry time zone; `isAlive` (`false` once deleted, so a view animating out never reads a deleted model).

**`ExpenseTransaction`** (`Models/ExpenseTransaction.swift`)

| Property | Type (current) | Type (target) | Notes |
|---|---|---|---|
| `id` | `UUID` | `UUID` | |
| `amount` | `Decimal` ✅ (computed over stored `value`; V1's `Double` column is kept as `legacyAmount`) | same | Always in the **block's** currency, > 0, rounded to 2 decimal places |
| `timeZoneID` | `String?` ✅ (V2) | same | Time zone at entry; `nil` for migrated expenses (fall back to the current one) |
| `date` | `Date` | `Date` | Time of entry |
| `name` | `String?` ✅ (V3) | same | Optional expense name, stored through `ExpenseName.normalized` (blank → `nil`) |
| `block` | `SpendingBlock?` | same | Inverse of `transactions` |

Container: `ModelContainer.mono()` (`Models/MonoMigrationPlan.swift`) opens `Schema(versionedSchema: CurrentSchema.self)` with `MonoMigrationPlan`; tests use `.mono(inMemory: true)`.

### 5.2 Schema versioning ✅ (baseline in place)

- ✅ `SchemaV1` (`Models/SchemaV1.swift`) holds a frozen copy of the shipped models; the current models live in `SpendingBlock.swift` / `ExpenseTransaction.swift` under `SchemaV3` (`SchemaV2` is now frozen too). `SpendingBlock` / `ExpenseTransaction` are typealiases of `CurrentSchema.*`; helpers (`currencyCode`, `total`, `entry`) live in extensions on the aliases, so they follow a version bump. Never edit a shipped schema's models.
- ✅ `SchemaV2`: `ExpenseTransaction.value: Decimal` + `timeZoneID`, `SpendingBlock.createdAt`. Stage V1 → V2 is custom: lightweight rename `amount` → `legacyAmount`, then `didMigrate` copies it into `value` via `Decimal(storedDouble:)` (rounded to cents) and compacts `order`. `PersistenceTests` builds a real V1 store and migrates it.
- ✅ `SchemaV3` (current): adds `ExpenseTransaction.name: String?`. Stage V2 → V3 is lightweight; `PersistenceTests` builds a real V2 store and migrates it.
- Every later change adds a `SchemaV4` and a `MigrationStage` in `MonoMigrationPlan: SchemaMigrationPlan`. A column type can't change in place: add a new attribute and copy in `didMigrate`.
- **Never ship a model change without a migration stage.** Users' local data is the only copy.

### 5.3 Currency

`Models/Currency.swift`: `enum Currency: String, CaseIterable` — the currency library: USD, EUR, PLN, GBP, UAH, JPY, CHF, AUD, RUB, BYN, INR (+ localized `name`). Adding a case needs no migration (stored as the raw code).

- **Main currencies**: the user picks 3–5 in Settings (`SettingsStore.mainCurrencies`, `@AppStorage("mainCurrencies")` as comma-separated codes, parsed by `MainCurrencies.decode`, default PLN/USD/EUR). `CurrencyPicker` lists only these, plus the current selection if it isn't one of them.

- Store it as a `String` raw value in SwiftData, but **expose it typed** through `SpendingBlock.currencyCode` ✅. Pickers use the main currencies; there are no string-typed currency lists ✅.
- Default currency for new blocks: the first main currency (`defaultCurrency` closure injected into `CreateBlockViewModel`).
- **User rates** ✅: Settings → Currencies lets the user set a rate per currency, given in the primary main currency (`ExchangeRates`: `base` + units of `base` per 1 unit; stored by `UserDefaultsSettingsStore.exchangeRates` under the `exchangeRates` key as `PLN|USD=4.1,EUR=4.35`; editing rebases the stored rates to the current primary, keeping the old base's value when the new base had a user rate). The app's converter is `UserRatesConverter` (`Mutex`-guarded `ExchangeRates` over the static rates; only pairs with a user rate leave the static ones); `AppDependencies.applyExchangeRates` swaps the rates and refreshes the widget. An empty field uses the static rate (its placeholder).
- Built-in exchange rates are hard-coded in `StaticRatesConverter` (`Services/StaticRatesConverter.swift`) ✅:

| From → To | Rate |
|---|---|
| USD → EUR | 0.92 |
| EUR → USD | 1.08 |
| USD → PLN | 4.00 |
| PLN → USD | 0.25 |
| EUR → PLN | 4.30 |
| PLN → EUR | 0.23 |
| same → same | 1.0 |
| any other pair | via USD: `perUSD[to] / perUSD[from]`, rounded to 4 dp |

✅ The rates are disclosed in the UI: `ExpenseEntryCard` shows "Converted to X at fixed approximate rates" whenever the entry currency differs from the block's, and the Edit Block ratio card says the rates are fixed approximations. The App Store description must say this too.

✅ They sit behind `protocol CurrencyConverter { func rate(from: Currency, to: Currency) -> Decimal }`, so a live or user-defined rate source can replace them without touching ViewModels.

### 5.4 Transient value types
- `DayPoint { day, amount, isFuture }` holds one day of the Trends line chart.
- `TrendAnalysis { needs, wants, extra }` is the output of the analysis service.
- `SpendingEntry { amount, date }` is a `Sendable` snapshot of a transaction (`ExpenseTransaction.entry`) used as input to the pure services.

✅ Ids are stable (`weekNumber`, `date`), not `UUID()` on every build.

### 5.5 Money rules
- ✅ Store amounts as `Decimal` (whole stack: `SpendingEntry`, `DayPoint`, `TrendAnalysis`, totals; `DayPoint.plotValue` is the only `Double`, for drawing). Convert user input with `Decimal(string:locale:)` and accept both `,` and `.` as the decimal separator.
- Round to **2 fractional digits** with `Decimal.roundedToCents()` (`.plain`, 1.005 → 1.01) **at write time**, after currency conversion.
- Display with `FormatStyle` (`amount.formatted(.number.precision(.fractionLength(0...2)))` or a currency style).
- Amounts must be greater than 0. Reject empty, zero and negative input in the ViewModel (`canSave`).

---

## 6. Services ✅

```swift
protocol BlockRepository {
    func create(name: String, currency: Currency) throws -> SpendingBlock   // appends at order = max(order) + 1
    func rename(_ block: SpendingBlock, to name: String) throws
    func changeCurrency(_ block: SpendingBlock, to: Currency, rate: Decimal) throws // converts all transactions
    func reorder(_ blocks: [SpendingBlock]) throws                           // rewrites order 0..n-1
    func delete(_ block: SpendingBlock) throws                               // cascades
    func deleteAll() throws
}

protocol ExpenseRepository {
    func add(amount: Decimal, in currency: Currency, name: String?, to block: SpendingBlock, at date: Date) throws // name → ExpenseName.normalized
    func delete(_ transaction: ExpenseTransaction) throws
}

protocol CurrencyConverter {
    func rate(from: Currency, to: Currency) -> Decimal
}
```

- SwiftData implementations wrap `ModelContext`. **Every write saves immediately** through `ModelContext.saveOrRollback()` (rolls back pending changes if the save fails), so nothing depends on autosave. Failures surface as `PersistenceError` / store errors; ViewModels log them, set `errorMessage` (`Error.userMessage`) and views show it with `.errorAlert(_:)`.
- `ExpenseRepository.add` throws `.amountTooSmall` if the converted amount rounds to 0.00.
- `BlockRepository.changeCurrency` only accepts rates in `ExchangeRate.allowed` (0.001…1000, `.rateOutOfRange`) and refuses rates that would round a non-zero amount to 0.00 (`.conversionZeroesAmounts`); nothing changes in either case. `EditBlockView` asks for confirmation before converting.
- `ExpenseRepository.add` performs conversion with the converter, rounds to 2 decimal places and stores `TimeZone.current`. A block with an unknown currency throws `.unknownCurrency` (no guessed rate); `changeCurrency` with a user-entered rate is the way out.
- A failed write never leaves screen state wrong: create returns `false` (the sheet stays open), a failed reorder restores `localBlocks`, and `EditBlockViewModel` converts the currency before renaming.

### 6.1 TrendAnalysis (`Services/TrendAnalysis.swift`) ✅

A pure median-based heuristic. Input: a block's transactions for one period and `Floors` in the block's currency (`TrendsViewModel` converts them with the injected `CurrencyConverter`).

1. If there are no transactions, return `(0, 0, 0)`.
2. `median` of all amounts. `needsLimit = max(median × 1.2, floors.needs)`, `wantsLimit = max(median × 3, floors.wants)`. ✅ Floors are 30 / 100 PLN converted with the app's converter (`UserRatesConverter`: the user's rates, else the static ones; `Floors.for(currency)` with static rates: EUR 6.90 / 23, USD 7.50 / 25). Saving new rates clears Trends' summary cache (`refreshToday()`); an unknown currency keeps the PLN values.
3. Per transaction:

| Amount | needs | wants | extra |
|---|---|---|---|
| `≤ needsLimit` (usual) | amount | — | — |
| `≤ wantsLimit` (above usual) | needsLimit | amount − needsLimit | — |
| `> wantsLimit` (anomaly) | needsLimit | wantsLimit − needsLimit | amount − wantsLimit |

4. needs + wants + extra always equals the period total.

✅ The input is `[SpendingEntry]`, and the service is `nonisolated`, so tests don't need SwiftData (`TrendAnalysisTests` covers two worked scenarios).

### 6.2 Chart aggregation (`Services/SpendingAggregator.swift`) ✅
- **Days of month:** `daysOfMonth` returns one `DayPoint` per calendar day of the month (28–31), summing that day's entries. A day is `isFuture` if it starts after today.
- **Month summary:** `monthSummary` returns the month's entries, the total and `TrendAnalysis`. `TrendsViewModel.summary(for:)` / `days(for:)` call it with the view model's `calendar` and `now`; `TrendBlockCard` only displays the result.
- `now` and `calendar` are parameters. `DayPoint.date` feeds the tapped-day title. The selected chart day is view state (`TrendBlockCard`).

---

## 7. Screens & ViewModels

Navigation map:

```
MonoApp
 ├─ OnboardingView                (until hasSeenOnboarding == true)
 └─ MonoMainView
     ├─ single / createOnly  [NavigationStack]   (portrait phone)
     │   ├─ CreateBlockForm       (inline, when no blocks exist)
     │   ├─ ExpenseEntryCard + SlideToConfirmButton
     │   ├─ toolbar ◀ TrendsView  (content slides in from the left inside the stack; the bar stays and morphs)
     │   │    ├─ SettingsView     (sheet, gear button)
     │   │    └─ MonthYearPickerSheet (sheet)
     │   └─ toolbar ▶ BlocksView  (navigationDestination push)
     │        ├─ CreateBlockView  (sheet, [.height(scaled), .large])
     │        └─ EditBlockView    (fullScreenCover(item:)) ▶ TransactionHistoryView (push)
     └─ twoPane  (regular width ∧ wider than tall = Duo inner held wide; ArrangementView .split on 27.1+, HStack before)
         ├─ Blocks pane  [own NavigationStack]
         │   ├─ BlocksView        (pane root, principal ScreenTitle("BLOCKS"), leading Settings gear)
         │   ├─ SettingsView      (in the pane, over BlocksView)
         │   ├─ CreateBlockView   (paneSheet, inside the pane)
         │   └─ EditBlockView     (pushed in the pane, own Back) ▶ TransactionHistoryView (push)
         └─ Trends pane  [own NavigationStack]  TrendsView, principal ScreenTitle("TRENDS"); MonthYearPickerSheet (paneSheet, inside the pane)
```

Layout modes (`createOnly` / `single` / `twoPane`) are defined in §8.4.1. Two-pane has no expense entry.

| Screen | View files | ViewModel | Responsibilities |
|---|---|---|---|
| Onboarding | `Views/OnboardingView/OnboardingView.swift` | — (stateless) | Animated intro and "Get Started" → sets `hasSeenOnboarding` |
| Main (expense entry) | `Views/MonoMainView/MonoMainView.swift`, `Components/ExpenseEntryCard.swift`, `Components/CreateBlockForm.swift` | `MonoMainViewModel` | Amount input (digits, `.` and `,` only), entry currency, selected block (kept valid as blocks change, defaults to the first; selecting a block resets the currency to the block's). Commit only via `SlideToConfirmButton`: drag the knob ≥85% of the track; the knob stays at the end with a checkmark and "ADDED" for 1.5 s, then springs back. With no blocks, `CreateBlockForm` (single name + currency row above the create button) is shown; creating the first block transitions to the expense card with a spring (form slides down, card scales in). Every iPhone and the Duo inner display held tall (`single` / `createOnly`); two-pane (Duo inner held wide) shows Blocks + Trends instead (§8.4.2). Compacts when offered less than a scaled 320pt (§8.4.4) |
| Blocks | `Views/MonoMainView/BlocksView.swift`, `Components/SpendingCard.swift` | `BlocksViewModel` | List of blocks with today vs. yesterday. Title: principal `ScreenTitle("BLOCKS")` (`navigationTitle("BLOCKS")` kept for the back label and the `navigationBars["BLOCKS"]` identifier). Pushed in `single` (system back, hidden only in edit mode; swipe right also goes back); the leading pane root in two-pane (no back, no swipe; leading Settings gear outside edit mode). Create = `paneSheet`, Edit block = pushed in the pane in two-pane, `fullScreenCover` otherwise; Create sheet has one `.height` detent (`.large` made it jump to full height with the keyboard). Edit mode (long-press 0.5 s → jiggle, delete badges, Delete All `trash` destructive `.topBarLeading` + Done `checkmark` `.pinnedTrailing`; the list still scrolls), delete one (alert + 2 s "Deleted" toast), delete all (alert), drag to reorder (after a 0.5 s long press, also straight from outside edit mode; scroll disabled only while dragging; holding near the top/bottom edge auto-scrolls). Creating a block with an existing name (case-insensitive) asks to confirm first |
| Create block | `Components/CreateBlockView.swift` → `CreateBlockForm` (also inline on the main screen) | `CreateBlockViewModel(repository:defaultCurrency:)` | Name (required, `BlockName`) and currency (default: first main currency). The one place blocks are created: `create()` returns `false` and sets `errorMessage` on failure, so the form stays open. Parents build it with `makeCreateBlockViewModel()` |
| Edit block | `Components/EditBlockView.swift` (`ScrollView` + `SwipeToDeleteRow`) | `EditBlockViewModel` | Close = `chevron.left` "Back" at `.cancellationAction`, always `dismiss` (pops in the pane, where the system back is hidden; closes the cover in `single`). Rename. Currency menu; the ratio card is always shown and its rate field unlocks once a different currency is picked (pre-filled with the default rate). Save multiplies **every past transaction** by the rate. Latest 5 transactions (`TransactionRow` in `SwipeToDeleteRow`) and "more" → History. "SAVE CHANGES" only appears once the name or currency changed |
| Transaction history | `Components/TransactionHistoryView.swift`, `Components/RecentTransactionsList.swift` | `TransactionHistoryViewModel` (owned by `EditBlockViewModel.history`) | Latest 5 (`recent`) on Edit block and all transactions here; segmented sort (date: newest first, ties largest first; amount: largest first, ties newest first; then by id); the one swipe-to-delete path for both lists |
| Settings | `Views/SettingsView/SettingsView.swift` (sheet), `CurrenciesSettingsView.swift`, `WidgetSettingsView.swift` (push), `SettingsComponents.swift`, `SettingsSubpage.swift` | `SettingsViewModel(store:refreshWidget:applyRates:eraseAllData:cloudBackup:)` | Opened by the leading gear button while Trends is shown (`single`, sheet), or by the Blocks pane's leading gear (two-pane, shown in place inside the Blocks pane, `SettingsView(onClose:)`). Close = `xmark` at `.cancellationAction`. Scroll views (Settings, Widget) hide indicators. Sections are glass cards (`SettingsCard`, or the same layout by hand for iCloud Backup and Data) of gray `SettingsValueRow`s (`SettingsComponents.swift`); pushed pages use `SettingsSubpage` (glass Back, swipe right). Main currencies = one row "Currencies" with the codes comma-separated, pushing `CurrenciesSettingsView` (toggle 3–5 from the library, long-press drag of the row itself to reorder the main ones — the top one is the default —, a rate field per non-primary currency; typed rates are `SettingsViewModel.rateDrafts` until the SAVE RATES button, dropped when the default currency changes), language = `SettingsMenuPicker` (System + 8 languages, fixed order), Appearance (Lighter Glass: dark mode only, `\.usesLighterGlass` set in `MonoApp`, read by `glassCard()` / `secondaryBlock()` / `GlassCircleButton`), Widget page (`WidgetSettings`: small and medium source = all blocks or one block, each a `SettingsMenuPicker` row, a deleted block falls back to all; theme = automatic / light / dark (`WidgetSnapshot.appearance`, forced only in full-color rendering); large = 2–3 blocks in chosen order, topped up with the first blocks; total currency (menu picker), default = first main currency; every widget, language or followed main-currency change calls `refreshWidget` → `WidgetSync.scheduleRefresh`), About card with plain Privacy Policy and Support rows, then the Data card with Erase All Data at the bottom (confirmation alert, closes Settings on success) (`AppLinks`); Last backup stays on one line (shorter date, then shrink) |
| Widget | `MonoWidget/` extension (`MonoWidget`, `MonoTimelineProvider`, `MonoWidgetView`, `WidgetLineChart`, `WidgetSnapshot+Samples`, own `PrivacyInfo.xcprivacy`) | — | Reads only `WidgetSnapshot` (one `Panel` each for small and medium, 2–3 for large; JSON in the App Group `group.mikhailromaniuk.Mono`), never the SwiftData store. The app's `WidgetSync` (in `AppDependencies.widgetSync`, off for UI tests) reads the models on the main actor, builds with `WidgetSnapshotBuilder` (pure; parts are rounded so needs + extra + wants = total) and writes in the background, serialized; it runs after every `ModelContext.didSave` and setting change (debounced 0.3 s) on launch, and on activation only when the day changed (`refreshIfNewDay` from `onDayChange`), skipping a rebuild superseded by a newer one, then reloads the timeline. The file is written with `.completeFileProtectionUntilFirstUserAuthentication` so the widget can read it while the device is locked. A widget tap is handled once (`takeEntryRequest`) and ignored during onboarding. The timeline has an entry now and at midnight; `WidgetSnapshot.current(at:)` zeroes a past month's snapshot. The widget has its own `Localizable.xcstrings` |
| Trends | `Views/TrendsView/TrendsView.swift`, `Components/TrendBlockCard.swift`, `Components/SpendingLineChart.swift`, `Components/AnalysisBlock.swift`, `Components/MonthYearPickerSheet.swift` | `TrendsViewModel` | `TrendsView(viewModel:onClose:)` (no header of its own). Two-pane: the trailing pane (`onClose: nil`, no close / swipe-to-close), in its own `NavigationStack` with a principal `ScreenTitle("TRENDS")` (identifier `trendsPaneHeader`): same bar height and scroll edge effect as the Blocks pane. With a vertical bar (Duo outer display) the `single` overlay's title is the main bar's principal `ScreenTitle("TRENDS")`. Month button is always a bottom `safeAreaInset`; the picker opens with `paneSheet`. `single`: opened by the top-left button or a right swipe on the expense card; only the content slides in from the left while the main top bar stays: TODAY slides out right as TRENDS arrives from the left, and the trailing Blocks button becomes a `chevron.right` back button (closes; so does a left swipe while no chart is expanded). Bottom `CapsuleButton` shows the month/year and opens a wheel picker sheet (selection clamped to −24 months … December 2100; the wheels edit a draft applied only on DONE). Off the current month, a `SolidCircleButton` back arrow beside it returns to the current month. `MonoMainView` keeps one `TrendsViewModel` per session, so Trends reopens on the picked month. One collapsible glass card per block (expanded set lives in `TrendsViewModel`): collapsed shows name + month total; expanded moves the total to the leading edge and adds bordered needs/extra/wants pills and a scrollable per-day spline chart centred on today |

### 7.1 Reordering contract (Blocks)
- `BlocksViewModel.localBlocks` mirrors the `@Query` result. `syncBlocks` updates it **only when not dragging and not in edit mode**, so live store updates can't fight the gesture. `endEditMode(with:)` re-syncs when edit mode ends.
- Cards can differ in height (a wrapped `AmountLabel`, Dynamic Type), so `BlocksView` measures each card (`onGeometryChange`) into `cardHeights[id]`. Scroll is disabled only while a card is dragged (a swipe still scrolls in edit mode); taps don't open the editor and the press dimming is off in edit mode.
- The drag offset is mapped to an index by walking past each neighbour once the drag covers half of its height + 20pt spacing. While dragging, the other cards shift by ± the dragged card's height + spacing. On drag end, the array is reordered and `order` is rewritten as `0…n-1`.
- ✅ Gesture math (`DragGesture`, `cardHeights`, the offset in the private `DraggableRow` so a drag frame re-renders one row) and haptics (`.sensoryFeedback`) live in the view. The ViewModel exposes `beginDrag(_:)`, `updateDrag(toIndex:)`, `endDrag()` (calls `BlockRepository.reorder`) and `shift(at:)` (−1/0/+1, by index so a drag frame is O(n)).

### 7.2 Logic moved out of views ✅
- Month totals and chart days come from `TrendsViewModel` (no `Equatable` card wrappers). `SpendingCardContent` is the one deliberate `.equatable()` view; its `==` compares a copied `blockID`, so it never touches the model off the main actor.
- Blocks are created only through `CreateBlockViewModel` → `BlockRepository`.
- Input sanitising lives in the view models (`amountString` / `exchangeRateString` `didSet`, both via `AmountInput.sanitized`: one separator, so "1.2.3" can't parse as 1.2; the rate allows 4 integer + 4 fraction digits); picking a currency on Edit block pre-fills the rate there too.
- Today vs yesterday is `DayComparison`; views only map it to icon / text / colour.
- Views change screen state through intents (`openTrends`, `openBlocks`, `enterEditMode`, `edit(_:)`, `startCreatingBlock`, `requestDeleteAll`, `openHistory`, `openMonthPicker`). Flags stay settable only where a SwiftUI binding needs to clear them on dismiss.
- The success haptic after saving a block plays on `BlocksView` (`BlocksViewModel.savedCount`), since the edit screen is already dismissing.
- Every screen sorts blocks by `SpendingBlock.displayOrder`.

### 7.3 Legacy ✅
`AddExpenseView`, `AddExpenseViewModel` and `BlockSelectionChip` have been deleted.

---

## 8. Design system

Shared UI lives in `Views/Components/`. **Always prefer these over new ad-hoc styles.**

| Component | API | Use |
|---|---|---|
| `glassCard()` | `.glassCard(cornerRadius: CGFloat = 30, isStatic: Bool = false)` | Liquid Glass surface with a gradient hairline border (`ExpenseEntryCard`, `TrendBlockCard`, `SpendingCard`, ratio card). `isStatic: true` cross-fades the glass to a solid look-alike for views that rotate (Liquid Glass doesn't follow transforms); used for the edit-mode jiggle |
| `secondaryBlock()` | `.secondaryBlock(cornerRadius: CGFloat = 16)` | Solid dark gray / light gray surface for pills, fields, `AnalysisBlock`, transaction rows |
| `CapsuleButton` | `CapsuleButton(title: LocalizedStringKey, isEnabled:action:)` / `CapsuleButton(verbatim:…)` for data | Full-width bottom action (70pt `@ScaledMetric`, same as `SlideToConfirmButton`): solid white (dark) / black (light). Disabled: dimmed solid in dark mode, the disabled-slider glass look (no live glass) in light mode |
| `GlassCircleButton` | `GlassCircleButton(systemName:label:action:)` | 52pt single-layer interactive glass circle (dark tint 0.6), used via `TopBarButton` on horizontal bars only (a custom view in a `ToolbarItem` is never presented in a vertical bar, §8.4.3) |
| `SlideToConfirmButton` | `SlideToConfirmButton(title:isEnabled:isCompleted:onConfirm:)` | 70pt `@ScaledMetric` track with a draggable knob; glass when idle, solid when enabled/completed; checkmark + "ADDED" while `isCompleted`; `onConfirm` returns success; VoiceOver action gated on `isEnabled` |
| `AmountLabel` | `AmountLabel(amount: Decimal, currency: Currency?, size:weight:alignment:)` (amounts via `Decimal.amountText`; `—` for an unknown currency) | Amount + currency on one baseline; steps the font down 3pt (4 sizes), then wraps the currency to a second line. One `Text` keeps its identity (size picked from measured widths, `AnyLayout` for the wrap) so amount changes keep the numeric transition |
| `TransactionRow` | `TransactionRow(transaction:currency: Currency?)` | Date, time and amount of one transaction (no background; drawn by `SwipeToDeleteRow`) |
| `CurrencyPicker` | `CurrencyPicker(selection:size:)` or `CurrencyPicker(selection:) { label }` | The one currency menu (create form, Edit block, expense card) |
| `NoTransactionsLabel` | `NoTransactionsLabel()` | Empty state of the recent and full transaction lists |
| `EmptyStateLabel` | `EmptyStateLabel(subtitle:)` | "NO BLOCKS YET" full-screen state with a screen-specific hint (Blocks, Trends) |
| `SwipeToDeleteRow` | `SwipeToDeleteRow(onDelete: () -> Bool, content:)` + `.transition(.swipeDeleteRow)` | In-block red delete button revealed by a swipe; tap it, swipe again or long-swipe. The whole block turns red, then collapses. `onDelete` is called at once (the delete is saved even if the row scrolls away); only the removal animation is delayed (0.6s). Restores itself if `onDelete` returns `false`. Callers must not wrap `onDelete` in `withAnimation` |
| `scaledFont(size:weight:design:relativeTo:)` | `.scaledFont(size: 15, weight: .medium)` | The only way to set a font: the design size at the default setting, scaled with Dynamic Type like the closest text style. Containers with text use `minHeight`, one-line display text adds `minimumScaleFactor` |
| `onDayChange(perform:)` | `.onDayChange { today = .now }` | Midnight (`NSCalendarDayChanged`) and app-became-active refresh for "today" state (main title, block cards) |
| `dismissKeyboardOnSwipeDown(_:)` | `.dismissKeyboardOnSwipeDown($focus)` | Clears focus on a mostly vertical downward swipe |
| `onHorizontalSwipe(isEnabled:left:right:)` | `.onHorizontalSwipe(left:right:)` | Screen navigation by a clearly horizontal swipe (main card ↔ Blocks / Trends, swipe back) |
| `monoSheetBackground()` | `.monoSheetBackground()` | Small bottom sheets (month picker, new block): darker background in dark mode. Detents: Create block `[.height(scaled)]` only; month picker `[.height(scaled), .large]` (§8.4.4) |
| `readableColumn(maxWidth:)` | `.readableColumn(maxWidth: 600)` | Caps and centres content width **only in regular width**; no-op in compact. Widths: §8.4.4 |
| `paneSheet(isPresented:detents:content:)` | `.paneSheet(isPresented: $show, detents: [.height(h)]) { … }` | Sheet that stays **inside its pane** when `\.presentsInPane` is true (two-pane): a panel at the content's natural height (no `ViewThatFits`: it bounced with the keyboard), drag handle, modal dim. Otherwise the system `sheet` with `detents`. Presented views close via `@Environment(\.paneClose)` when set, else `dismiss`. `paneClose` is `PaneCloseAction?` (`Equatable` wrapper, `callAsFunction`): a bare closure in an `@Entry` would invalidate every reader on each update |
| `ScreenTitle` | `ScreenTitle("TRENDS")` | The tracked all-caps top-bar title (16 bold, tracking 2, header trait): BLOCKS (`BlocksView` principal), TRENDS (Trends pane principal, morphing title, vertical-bar principal) |
| `readsVerticalToolbar(_:)` | `.readsVerticalToolbar($isToolbarVertical)` | Writes whether bars are vertical (`toolbarVerticalEdge != nil`, iOS 27.1+; `false` before) |
| `ToolbarItemPlacement.pinnedTrailing` | `ToolbarItem(placement: .pinnedTrailing)` | Prominent trailing item (Done): `.topBarPinnedTrailing` on iOS 27+, `.topBarTrailing` before |
| `SanitizedTextField` | `SanitizedTextField(_ placeholder:text:)` | Text field for a view-model string cleaned in `didSet` (amount, exchange rate): edits a local copy so the cleaned value reaches the screen |

**Known exceptions to the three surface styles** (deliberate; revisit with F10 themes):
- `SpendingCard` delete badge: small solid circle (red in light mode, white in dark mode).
- Disabled `CapsuleButton` in light mode and the idle `SlideToConfirmButton` track use the glass look instead of a dimmed solid.
- `ExpenseEntryCard` amount uses a fixed `.font(.system(size:))` that steps down with the digit count, not `scaledFont`.

### 8.1 Visual language
- Monochrome. Accent = `.white` in dark mode and `.black` in light mode. Semantic colors only for meaning (green = less than yesterday, red = more, red = destructive).
- Backgrounds: `Color.monoBackground` (asset `MonoBackground`: light F1F1F1, dark black).
- Typography: system font. Uppercase tracked labels (`.tracking(2)`) for titles and section headers, and large semibold or bold numerals for amounts.
- Corner radii: cards 30, pills and fields 14–16, buttons 35 (capsule).
- Motion: springs (`response 0.4–0.6`, `damping 0.75–0.8`) for state changes.

### 8.2 Theming (in progress)
✅ Screen background is the `monoBackground` asset color; secondary blocks use `Color.secondaryBlockFill(for:)`.
Colors are currently repeated per view by branching on `@Environment(\.colorScheme)`. Replace this with a single `Theme` / color tokens (`Color.monoBackground`, `.monoCard`, `.monoAccent`, …) defined once (asset catalog colors with light and dark variants, or a `ShapeStyle` extension). This is also the foundation for F10 (multiple themes).

### 8.3 Accessibility (✅ labels, slide-to-add action, Move up/down, chart adjustable action with currency and scroll-to-day, Reduce Motion for jiggle and Trends, Dynamic Type via `scaledFont` (small sheet detents scale with `@ScaledMetric`; the widget uses `@ScaledMetric` labels capped at `.xxLarge`), 44 pt minimum tap targets (currency menus, links), accessibility identifiers for UI tests (`amountField`, `blockNameField`, `createBlockButton`, `trendsPaneHeader`), VoiceOver announcements for "ADDED" and "Deleted"; translations ✅)
- Every icon-only button has a label: toolbar items are `Button(title, systemImage:)` (title = VoiceOver label, also shown in vertical bars / overflow); delete badge has an `accessibilityLabel`.
- Amounts are read with their currency.
- ✅ Dynamic Type: `scaledFont` everywhere. Exception on purpose: the 88pt amount field (display-sized, shrinks with digit count and on short heights, §8.4.4). Top-bar buttons are system toolbar items (system Dynamic Type and Large Content Viewer).
- The "Today" title reads the full date; menus (currency, block) have labels and values; secondary text uses `.secondary` (not `.gray`) for contrast.
- Every gesture-only action has a button alternative (slide-to-add has an `accessibilityAction`; reorder needs `accessibilityAction`s or a Move button).
- Respect Reduce Motion for the jiggle, the Trends slide, the onboarding slide-ins and in-pane sheets / covers (fade only).
- In-pane sheets / covers are modal for VoiceOver.

### 8.4 iPhone Duo & adaptive layout ✅ (open-pose Duo check pending, T-120)

Mono resizes to any container: every iPhone in portrait (the app is portrait only, §2), the iPhone Duo outer display, and the inner display (held tall or wide, flat or partially folded; it resizes and rotates despite the portrait-only key). Rules:
- Lay out from **size classes** and the measured container, never from the screen. No `UIScreen`, `userInterfaceIdiom` or interface-orientation checks (none exist in `Mono/`; keep it that way).
- Prefer system containers (`NavigationStack`, `ArrangementView`, system bars) over hand-made geometry. Never animate offsets on fold or size changes.

#### 8.4.1 Layout modes

`LayoutMode` (`Services/LayoutMode.swift`, `nonisolated` enum, pure, no SwiftUI import): `resolve(isRegularWidth:isWiderThanTall:hasBlocks:)`. `MonoMainView` passes `horizontalSizeClass == .regular` and `isWiderThanTall` from its container (`onGeometryChange`).

| Mode | When | Main screen |
|---|---|---|
| `twoPane` | regular width **and** wider than tall (Duo inner display held wide); blocks or not | Blocks pane + Trends pane, **no expense entry** (§8.4.2) |
| `single` | otherwise (every iPhone, Duo outer display, Duo inner display held tall) ∧ blocks exist | Expense entry; Trends overlay + morphing top bar; Blocks push; horizontal swipes |
| `createOnly` | as `single`, no blocks | `CreateBlockForm` only |

`isWiderThanTall` is re-decided **only when the measured width changes** (stored `measuredWidth`): rotating or folding always changes the width, while the keyboard only takes height. Re-measuring on height made a tall screen "wider" when the keyboard opened, which flipped the layout and closed the keyboard.

#### 8.4.2 Two-pane main screen

- iOS 27.1+: `ArrangementView { blocksPane } secondary: { trendsPane }` + `.arrangementViewStyle(.split)`: two-pane only runs wide, so the panes sit side by side and the fold runs between them. Earlier: `HStack` (no foldable before 27.1; in practice unreachable, iPhones are portrait only). Never inside a `ScrollView` / `List`.
- The arrangement sets `\.presentsInPane = true`.
- **Blocks pane**: its own `NavigationStack` with `BlocksView` as root (principal `ScreenTitle("BLOCKS")`; no back button, no swipe-back) and a leading Settings gear (`gearshape`; hidden in edit mode, where Delete All takes the spot). Settings opens **in this pane**, over Blocks (`SettingsView(viewModel:onClose:)`); Trends stays visible.
- **Trends pane**: its own `NavigationStack` with `TrendsView(viewModel:)` (inline title mode) and a principal `ScreenTitle("TRENDS")` (identifier `trendsPaneHeader`): same bar height and scroll edge effect as the Blocks pane; no close / swipe-to-close; month button in `safeAreaInset(edge: .bottom)`.
- In-pane presentations: `CreateBlockView` (`paneSheet`), `EditBlockView` (pushed onto the Blocks pane's stack via `navigationDestination(isPresented:)`, its own Back button, system back hidden; its own stack only as a `fullScreenCover` in `single`; there is no `paneCover`), `MonthYearPickerSheet` (`paneSheet`) and Settings each open inside their own pane. Outside panes they are the system sheet / `fullScreenCover` as before.
- Entering two-pane (`onChange(of: isTwoPane, initial: true)`): clears focus, builds `trendsViewModel` (if missing or the overlay was open) and `blocksViewModel` (if missing), then `MonoMainViewModel.enterTwoPane()` clears `showTrends` and `showBlocks`. The view models are kept while the mode lasts.
- Leaving two-pane clears in-pane Settings (it would pop up again as a sheet) and lands on the entry with Trends closed.
- Widget tap (`openExpenseEntry`) in two-pane only closes Settings (no entry to focus).
- Mode switches cross-fade (`.smooth(duration: 0.3)` on `isTwoPane`). One `@FocusState` (`ExpenseEntryCard.Field?`), owned by `MonoMainView`.

#### 8.4.3 Bars and toolbar items

- Toolbar buttons go through `TopBarButton(title, systemImage:, placement:, usesSystemStyle:)`: `GlassCircleButton` on horizontal bars (every regular iPhone; push screens hide the system back and show a glass Back), `Button(title, systemImage:, action:)` when the bar is vertical (`readsVerticalToolbar`) or in a pane, since only icon + title items appear in vertical bars.
- `ExpenseEntryCard` goes compact only with `allowsCompact` (vertical bar = Duo outer display); elsewhere the keyboard never moves the currency pill.
- Every `ScrollView` hides its scroll indicators.
- `single` toolbar: principal TODAY / TRENDS morphing title (custom view, `titleShift` 120); leading Trends (`chart.line.uptrend.xyaxis`) / Settings (`gearshape`) while Trends shows; trailing Blocks (`rectangle.grid.1x2`) / Back (`chevron.right`) while Trends shows.
- **Vertical bar** (Duo outer display): `MonoMainView` reads it with `readsVerticalToolbar($isToolbarVertical)` (`toolbarVerticalEdge`, 27.1+). Then there is no TODAY / date title, the card starts higher (top padding 4 instead of 17), and while the Trends overlay is open the principal shows `ScreenTitle("TRENDS")`.
- Push screens (Blocks in `single`, Transaction history, Widget settings): **system back** (Liquid Glass chevron, first in a vertical bar, edge swipe-to-pop; the custom right swipe stays). Blocks hides it only in edit mode.
- Modal closes: `.cancellationAction` (Settings `xmark` "Close", Edit block `chevron.left` "Back").
- Blocks edit mode: Delete All (`trash`, destructive, `.topBarLeading`); Done (`checkmark`, `.pinnedTrailing` = `.topBarPinnedTrailing` on 27+).
- Sheets keep vertical bars on the outer display (default); `toolbarVerticalBehavior(.disabled)` only if a sheet breaks, with the reason in a `///` doc.
- Every toolbar title is a `LocalizedStringKey` in `Localizable.xcstrings` (all 7 translations).

#### 8.4.4 Sizing

| Content | `readableColumn` max width (regular width only) |
|---|---|
| `CreateBlockForm` (inline) | 480 (no-op today: `createOnly` is compact width only) |
| Onboarding | 560 |
| `BlocksView` cards | 600 (single column: the reorder math in §7.1 assumes one column) |
| `TrendBlockCard`s + month button | 640 |
| Settings, Widget settings | 560 |

- `ExpenseEntryCard` compacts when the height it is offered is below its full layout's natural height (a `@ScaledMetric` 320pt, so it follows Dynamic Type): the currency pill joins the BLOCK row, paddings tighten, and the amount font shrinks with the offered height (88pt at 320pt, min 32pt). Triggers: keyboard open on the short outer display, AX sizes. `AdaptiveLayoutUITests` checks the slider stays above the keyboard.
- `SlideToConfirmButton` / `CapsuleButton` height: 70pt `@ScaledMetric`.
- Small sheets: `CreateBlockView` `[.height(scaled)]` only (with `.large` the sheet jumped to full height when the name field's keyboard opened); `MonthYearPickerSheet` `[.height(scaled), .large]`. In a pane both use the `paneSheet` panel at natural height.
- Settings and Widget settings scroll views hide indicators.

#### 8.4.5 Fold and reserved regions

- The fold (division) and camera handling in two-pane are left to `ArrangementView` and the system containers; no `reservedRegions` code, no per-view fold code (pane-level occlusion padding, T-113, was dropped).
- The inner display is two-pane when held wide and `single` when held tall, assuming it reports regular width in every wide pose, flat or folded (to confirm, T-120). Held tall, `single` spans the fold.

#### 8.4.6 Test matrix

Outer display (vertical bar, keyboard open) · inner held tall (`single`) · inner held wide (panes side by side) · partially folded, tall + wide · a non-Duo iPhone (portrait only, `single`) · AX5 Dynamic Type · Reduce Motion · keyboard open in each. Check every screen, sheet and cover, in and out of panes; the root `privacyCover()` still hides both panes.

Done: the accessibility and guidelines audits (2026-10-19, T-117 / T-118). Open: the open-pose (partially folded) Duo check needs Device Hub (T-120).

Open questions:
- Does the inner display stay regular width in every wide partially folded pose? If not, it falls back to `single` across the fold (T-120).

---

## 9. Persistence & data safety
- Store: pinned to `Application Support/default.store` (SwiftData's default path, so existing installs keep their data). Never move it without migrating the file.
- ✅ Before the store is opened with a schema version it wasn't opened with yet (`storeSchemaVersion` in `UserDefaults`), `StoreBackup` (file paths via `path(percentEncoded: false)`: `Application Support` has a space) copies `default.store` + `-wal` / `-shm` to `Application Support/Backups/before-<version>/`. An existing backup is never overwritten, so a retry after a failed migration keeps the good copy. each `Backups/before-<version>/` copy is `.complete`-protected and `Backups/` is excluded from device backups; it is deleted after `StoreBackup.keptForOpens` (3) successful opens on the new version, so old financial data doesn't stay on the device.
- ✅ Security (reviewed Oct 2026): the store, its `-wal` / `-shm` and `Application Support` are `FileProtectionType.completeUnlessOpen` (can't be opened while locked; the app's open connection keeps working after a lock); `MonoApp` waits for `isProtectedDataAvailable` before opening it and stays on the launch screen if that wait is cancelled, so a prewarmed launch can't fail. The widget snapshot is `.completeFileProtectionUntilFirstUserAuthentication` (read at midnight) and holds only month totals and block names. Widget amounts, names and charts are `privacySensitive` (redacted on a locked device / StandBy); `privacyCover()` hides the root, Edit block and Settings in the app switcher. No network code, no third-party code, ATS default; `mono://add-expense` stays unregistered (only the widget can open it, and it only focuses the entry). Logs interpolate only errors (private). `-uiTesting` is `#if DEBUG`. Names go through `UserText` (control / bidi / zero-width characters dropped, length and scalar caps); a currency conversion above `ExchangeRate.maxConvertedAmount` is refused.
- ✅ iCloud Backup (F12, `BackupArchive`, `DataBackup`, `CloudKitBackupStore`, `CloudBackup`): the private CloudKit database is readable only by the user's Apple Account (not by the developer); the record is not end-to-end encrypted unless the user has Advanced Data Protection. The temporary upload file is `.completeFileProtection` and deleted right after the save. A restore validates the whole archive before touching the store and replaces data in one save, so a bad backup changes nothing; errors are logged without contents. Erase All Data leaves the iCloud backup. **Every `ModelConfiguration` sets `cloudKitDatabase: .none`**: with the CloudKit entitlement, SwiftData would otherwise turn on its own sync, which this schema doesn't support, and fail to open the store.
- ✅ Settings → Erase All Data (`DataEraser`): deletes every block and expense (the widget snapshot is rewritten empty by the save) and `Backups/`; settings stay. Deleted rows may stay in SQLite free pages until reused (not reachable without file-system access).
- Day and month totals bucket each expense by the wall-clock day in the time zone it was entered in (`SpendingEntry.localDay`), so travelling doesn't move expenses between days.
- ✅ If the `ModelContainer` can't be created, `MonoApp` logs a fault and shows `DatabaseErrorView` (no `fatalError`, no fallback to a fresh store, so existing data is untouched).
- Every repository write saves immediately (`saveOrRollback`, §6); nothing relies on autosave.
- Destructive operations (delete block, delete all, currency conversion of history) **always** require confirmation UI.
- Currency change rewrites historical amounts in place. This is lossy by design, and the UI warns about it.
- 🔲 iCloud sync (CloudKit) is optional and comes later. If adopted, model constraints apply: every property optional or defaulted, no `@Attribute(.unique)`, and every relationship optional. Keep this in mind when evolving the schema.

---

## 10. Testing strategy

| Layer | Framework | Approach |
|---|---|---|
| Services (pure) | Swift Testing | Value inputs, no SwiftData. Table-driven (`@Test(arguments:)`) where cases share a shape (conversion, input sanitising); `TrendAnalysis` / aggregation use worked scenarios |
| Repositories | Swift Testing | Real SwiftData with `ModelConfiguration(isStoredInMemoryOnly: true)` |
| ViewModels | Swift Testing | Inject repositories through `init`: in-memory SwiftData ones for the happy path, failing fakes for error paths (`SaveFailureTests`), `FixedRateConverter`. Assert state transitions and intents (`canSave`, selection sync, reorder indices, delete flows) |
| UI | XCTest (`MonoUITests`) | Launch with `-uiTesting -hasSeenOnboarding YES` (in-memory store, see `LaunchArguments`). `MonoUITests`: an empty store shows the create-block form. `ExpenseEntryUITests`: the pill menus close the keyboard; a tap in edit mode doesn't open the editor. `AdaptiveLayoutUITests`: landscape shows Blocks + Trends panes and no entry, Settings opens in the leading pane with Trends still visible, portrait returns to the entry; Add block opens in the Blocks pane and keeps the keyboard (both skipped unless the window turns wide, so they skip on iPhones, portrait only, and run where the window rotates, e.g. the Duo inner display); the keyboard leaves the slider visible |
| Adaptive layout | Swift Testing + manual matrix | `LayoutModeTests`: all 8 combinations (`@Test(arguments:)`): regular ∧ wide × blocks or not → `twoPane` (2); the other 3 size combos with blocks → `single` (3), without → `createOnly` (3). `MonoMainViewModelTests`: `enterTwoPane()` closes Trends, closes Blocks, and changes nothing when nothing is open. Pose matrix §8.4.6 by hand (T-120) |

Conventions:
- Test module: `@testable import Mono`. One suite per file in `MonoTests/`; shared helpers (`calendar`, `date`, `makeContainer`, `FixedRateConverter`) live in `TestSupport.swift`.
- One test `struct` per unit (`TrendAnalysisTests`, `MonoMainViewModelTests`, …). Mark it `@MainActor` when it touches main-actor types.
- Inject the date and calendar into anything that depends on "today", so tests are deterministic (`SpendingAggregator`, `TrendsViewModel(now:calendar:)`, `SpendingBlock.total(onDayOf:calendar:)`).

Current coverage: `TrendAnalysisTests`, `SpendingAggregatorTests`, `StaticRatesConverterTests`, `AmountInputTests`, `TransactionSortingTests` (pure services, fixed UTC calendar); `BlockRepositoryTests`, `ExpenseRepositoryTests` (in-memory SwiftData, no manual saves: order compaction, tie-breaker, reorder, cascade, deleteAll, name trimming/empty, currency rounding/limits, unknown currency, entry time zone); `MonoMainViewModelTests` (sanitising, `canSave`, selection, add, Trends/Blocks exclusivity, `enterTwoPane`, widget entry request taken once); `LayoutModeTests`; `BlocksViewModelTests` (drag shift, reorder, sync in edit mode, delete, delete all, intents); `CreateBlockViewModelTests`; `DayComparisonTests`; `PersistenceTests` (on-disk reopen, V1 → V2 and V2 → V3 migrations); `SaveFailureTests` (failing fake repositories: reorder restore, create keeps form, add error, currency-before-rename); `DecimalTests`; `EditBlockViewModelTests` (`hasChanges`, `isValid`, `parsedRate`, one-separator rate input, `saveChanges`); `TransactionHistoryViewModelTests` (`recent`, sort, delete + failed delete); `StoreBackupTests` (pre-migration backup); `TrendsViewModelTests`, `TrendsViewModelExpansionTests`; `ExpenseNameTests`, `UserTextTests`, `SettingsTests`, `ExchangeRatesTests`, `WidgetSnapshotTests`, `WidgetSyncTests`. `BlocksViewModelTests` also covers `move(_:by:)` and `isAlive` after delete. Missing: a full UI smoke flow (add expense → see it on Blocks).

---

## 11. Project structure & conventions

```
Mono/
├── App/            MonoApp.swift (composition root), AppDependencies, AppLinks, AppStorageKeys, LaunchArguments,
│                   PrivacyInfo.xcprivacy, Launch Screen.storyboard
├── Models/         @Model classes, SchemaV1 / SchemaV2 / SchemaV3 + MonoMigrationPlan ✅, Currency, ExchangeRates, AppLanguage,
│                   WidgetSettings, value types (SpendingEntry, DayPoint)
├── Services/       BlockRepository + SwiftDataBlockRepository, ExpenseRepository + SwiftDataExpenseRepository,
│                   CurrencyConverter + StaticRatesConverter + UserRatesConverter, RateInput, TransactionSorting, TrendAnalysis, SpendingAggregator, AmountInput,
│                   BlockName, ExpenseName, DayComparison, PersistenceError (+ ExchangeRate, Error.userMessage), StoreBackup,
│                   SettingsStore (+ MainCurrencies, UserDefaultsSettingsStore), UserText, DataEraser,
│                   WidgetSnapshotBuilder, WidgetSync, LayoutMode
├── ViewModels/     One @Observable per screen/feature
├── Views/
│   ├── LaunchView.swift         (shown while the store opens)
│   ├── DatabaseErrorView.swift  (store can't be opened)
│   ├── Components/     Shared design system (GlassCardModifier, SecondaryBlockModifier, SheetBackgroundModifier,
│   │                   CapsuleButton, SlideToConfirmButton, GlassCircleButton (used by TopBarButton), ScreenTitle, AmountLabel, TransactionRow, SwipeToDeleteRow,
│   │                   CurrencyPicker, NoTransactionsLabel, EmptyStateLabel, SanitizedTextField, SettingsSectionHeader)
│   ├── OnboardingView/
│   ├── MonoMainView/   Main + Blocks screens, Components/ (incl. SpendingCardContent, RecentTransactionsList)
│   ├── SettingsView/   SettingsView, CurrenciesSettingsView, WidgetSettingsView, SettingsComponents (SettingsCard,
│   │                   SettingsValueRow, SettingsMenuPicker, settlesMenus), SettingsSubpage
│   └── TrendsView/     Trends screen, Components/ (TrendBlockCard, SpendingLineChart, AnalysisBlock, MonthYearPickerSheet)
├── Extensions/     Date.monthYearString, Logger.persistence, Color+Mono tokens,
│                   AnyTransition.swipeDeleteRow, dismissKeyboardOnSwipeDown, HorizontalSwipe (onHorizontalSwipe),
│                   ScaledFont, DayChange (onDayChange), ErrorAlert, ReadableColumn (readableColumn(maxWidth:)),
│                   PanePresentation (presentsInPane, paneClose, paneSheet),
│                   ToolbarVertical (readsVerticalToolbar), ToolbarItemPlacement+Pinned (pinnedTrailing)
├── Resources/      Assets.xcassets (AppIcon, MonoBackground, LaunchLogo)
└── Localizable.xcstrings (String Catalog, English source + 7 translations; Xcode fills it on build)
Shared/             Compiled into both the app and the widget: WidgetSnapshot, WidgetSnapshotStore, MonotonePath
                    (chart spline), Decimal (roundedToCents, amountText). Mark types `nonisolated`.
MonoWidget/         Widget extension (MonoWidgetExtension target, own Info.plist, PrivacyInfo.xcprivacy + Localizable.xcstrings).
                    Version and build number are set once at the project level.
Mono.entitlements, MonoWidgetExtension.entitlements   App Group group.mikhailromaniuk.Mono
MonoTests/          One Swift Testing suite per file + TestSupport.swift
MonoUITests/        XCTest UI tests
```

Conventions:
- One primary type per file. The file name matches the type.
- Naming: `XxxView` (screen or component), `XxxViewModel`, `XxxRepository` (protocol) / `SwiftDataXxxRepository` (impl).
- `final class` for ViewModels and models. Value types everywhere else.
- `private` by default, and `private(set)` for ViewModel state that views only read.
- Split view bodies into `private var section: some View` properties inside an `extension` (existing style).
- No force unwraps.
- No narrating comments. Only `// TODO:` items, notes needed for future development, and short `///` docs that describe a feature or a non-obvious constraint.
- No third-party packages.

---

## 12. Migration roadmap (current → target MVVM)

Run these phases in order. Each one leaves the app shippable. Phases 1–6 and 8 are done ✅; 7, 9 and 10 are partly done (10: only T-120 open).

1. ✅ **Cleanup.** Delete the legacy files (§7.3). Unify the deployment target. Unify block sort order. Rename the mismatched files.
2. ✅ **Concurrency.** Replace every `DispatchQueue.main.asyncAfter` with `Task { try? await Task.sleep(for:) }` (stored and cancellable). Switch to **Swift 6** language mode and fix the diagnostics.
3. ✅ **Presentation out of ViewModels.** Remove `SwiftUI`/UIKit from ViewModels: animations, `DragGesture.Value`, haptics → `.sensoryFeedback`.
4. ✅ **Services layer.** Introduce `CurrencyConverter`, `BlockRepository` and `ExpenseRepository`, plus `AppDependencies` injected through the environment. ViewModels take dependencies in `init`. Views stop writing to `ModelContext`.
5. ✅ **Pure logic extraction.** Move chart aggregation into `SpendingAggregator`, and move the `TrendBlockCard` math out of the view. Inject `now` and `calendar`. Use stable ids for chart data.
6. ✅ **Schema V1 → V2.** `VersionedSchema` baseline + `MonoMigrationPlan`; `amount` → `Decimal`, `createdAt`, `timeZoneID`. V3 adds the optional expense `name` (F9).
7. 🟡 **Theme tokens and accessibility.** Accessibility ✅; central color tokens still in progress (§8.2).
8. ✅ **Tests.** ViewModel and repository test suites (§10).
9. 🟡 **New features.** F11 localization ✅, F9 partly (no transaction edit yet), F10 themes 🔲.
10. 🟡 **iPhone Duo & adaptive layout** (§8.4). Checklist below; open: T-120 (open-pose Duo check, needs Device Hub) and T-122 (needs approval).

### 12.1 Phase 10 checklist

- [x] ~~**T-101** Add landscape orientations to the app target~~ — reverted by the user (2026-10-19): portrait only on iPhone (`UIInterfaceOrientationPortrait`); the dead `_iPad` key stays (not required to remove)
  - Owner: `swift-reviewer` (modify)
  - Files: `Mono.xcodeproj/project.pbxproj` (app target build settings only, Debug + Release)
  - Done when (original, reverted): `INFOPLIST_KEY_UISupportedInterfaceOrientations = "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight"` in both configs; widget and test targets untouched; app rotates on the iPhone Air simulator; launch screen OK in landscape; build green
- [x] **T-102** `LayoutMode` resolver
  - Owner: `swift-reviewer` (modify)
  - Files: `Mono/Services/LayoutMode.swift`
  - Done when: `nonisolated enum LayoutMode { createOnly, single, twoPane }` with `resolve(isRegularWidth:isWiderThanTall:hasBlocks:)` per §8.4.1 (two-pane = regular width ∧ wide); no SwiftUI import
- [x] **T-103** `LayoutModeTests`
  - Owner: `xctest-engineer` (modify) · Depends on: T-102
  - Files: `MonoTests/LayoutModeTests.swift`
  - Done when: all 8 combinations (2 `twoPane`, 3 `single`, 3 `createOnly`) match §8.4.1; passes
- [x] **T-104** `MonoMainViewModel.enterTwoPane()` + widget entry in two-pane
  - Owner: `swiftui-state-inspector` (modify) · Review: `xctest-engineer` · Depends on: T-102
  - Files: `Mono/ViewModels/MonoMainViewModel.swift`, `MonoTests/MonoMainViewModelTests.swift`
  - Done when: `enterTwoPane()` clears `showTrends` and `showBlocks` (3 tests); `takeEntryRequest` still fires once; in two-pane the widget path only closes Settings (§8.4.2)
- [x] **T-105** `readableColumn(maxWidth:)` modifier
  - Owner: `ui-ux-hig-designer` (modify)
  - Files: `Mono/Extensions/ReadableColumn.swift`
  - Done when: caps + centres width only when `horizontalSizeClass == .regular`; pixel-identical in compact; previews in compact and regular
- [x] **T-106** Apply readable widths
  - Owner: `ui-ux-hig-designer` (modify) · Depends on: T-105
  - Files: `MonoMainView.swift`, `OnboardingView.swift`, `BlocksView.swift`, `TrendsView.swift`, `SettingsView.swift`, `WidgetSettingsView.swift`
  - Done when: widths match §8.4.4; Blocks stays one column and drag-to-reorder still works in regular width; no change in compact
- [x] **T-107** Main toolbar → system `Label` buttons
  - Owner: `swiftui-state-inspector` (modify) · Review: `ui-ux-hig-designer` (read-only)
  - Files: `Mono/Views/MonoMainView/MonoMainView.swift`, `Localizable.xcstrings`
  - Done when: Trends / Settings / Blocks / Back are `Button(title, systemImage:)` directly in `ToolbarItem`, no `.sharedBackgroundVisibility(.hidden)`; with a vertical bar (`readsVerticalToolbar`) there is no TODAY / date title, the card's top padding is 4 and the open Trends overlay shows a principal `ScreenTitle("TRENDS")`; overflow shows icon + title; titles translated
- [x] **T-108** System back on push screens
  - Owner: `swiftui-state-inspector` (modify)
  - Files: `BlocksView.swift`, `Components/TransactionHistoryView.swift`, `SettingsView/WidgetSettingsView.swift`
  - Done when: custom `GlassCircleButton` backs removed; `navigationBarBackButtonHidden` only in Blocks edit mode; edge swipe-to-pop and the custom right swipe both work; back is first in a vertical bar
- [x] **T-109** Blocks edit-mode toolbar
  - Owner: `swiftui-state-inspector` (modify) · Depends on: T-108
  - Files: `Mono/Views/MonoMainView/BlocksView.swift`
  - Done when: Delete All = `Button("Delete All", systemImage: "trash", role: .destructive)`, `.topBarLeading`; Done = `checkmark`, `.pinnedTrailing` (`Extensions/ToolbarItemPlacement+Pinned`); both visible vertically on the outer display
- [x] **T-110** Modal close buttons → `.cancellationAction`
  - Owner: `swiftui-state-inspector` (modify)
  - Files: `SettingsView/SettingsView.swift`, `Components/EditBlockView.swift`, `Components/GlassCircleButton.swift` (doc comment)
  - Done when: Settings `xmark` and Edit block `chevron.left` are `Button(title, systemImage:)` at `.cancellationAction`; `GlassCircleButton` doc says non-toolbar only; it has no callers left, so removal is proposed as T-122
- [x] **T-111** Embedded `TrendsView`
  - Owner: `swiftui-state-inspector` (modify)
  - Files: `Mono/Views/TrendsView/TrendsView.swift`
  - Done when: `TrendsView(viewModel:onClose:)` (the pane title lives in the Trends pane's own bar, §8.4.2); `onClose == nil` drops swipe-to-close; month `CapsuleButton` in `.safeAreaInset(edge: .bottom)`; picker via `paneSheet`
- [x] **T-112** Two-pane `MonoMainView`
  - Owner: `swiftui-state-inspector` (modify) · Review: `memory-concurrency-detective` (read-only) · Depends on: T-102, T-104, T-107, T-111
  - Files: `Mono/Views/MonoMainView/MonoMainView.swift` (split out a `MonoTwoPaneView` if `body` grows past ~80 lines)
  - Done when: §8.4.2 holds: Blocks pane (own `NavigationStack`, leading Settings gear, Settings in the pane) + Trends pane (own `NavigationStack`, principal `ScreenTitle("TRENDS")`); `ArrangementView` `.split` under `#available(iOS 27.1, *)`, `HStack` fallback; `presentsInPane` set; no expense entry; pane view models built on entry and kept; in-pane Settings cleared on leaving; mode switches cross-fade
- [x] ~~**T-113** Pane-level occlusion padding~~ — dropped (2026-10-19), superseded: the panes rely on `ArrangementView` and system containers for the fold and camera (§8.4.5); no `reservedRegions` code
- [x] **T-114** Short-height expense entry
  - Owner: `ui-ux-hig-designer` (modify)
  - Files: `Components/ExpenseEntryCard.swift`, `MonoMainView.swift`
  - Done when: the card compacts when the offered height is below its measured natural height (currency pill joins the BLOCK row, amount font shrinks, min 32pt); with the keyboard open on the outer display the amount, pickers and slider stay reachable; focus never jumps between fields
- [x] **T-115** Scaled bottom-button height
  - Owner: `ui-ux-hig-designer` (modify)
  - Files: `Components/SlideToConfirmButton.swift`, `Components/CapsuleButton.swift`
  - Done when: 70pt via one shared `@ScaledMetric`; identical at default size; knob drag threshold (85%) still works at AX5
- [x] **T-116** Sheet detents
  - Owner: `swiftui-state-inspector` (modify)
  - Files: `TrendsView.swift`, `BlocksView.swift`
  - Done when: `MonthYearPickerSheet` uses `[.height(scaled), .large]`, `CreateBlockView` `[.height(scaled)]` only (keyboard jump); nothing clipped on the outer display at AX5
- [x] **T-117** Accessibility pass for adaptive layout (audit done 2026-10-19)
  - Owner: `ui-ux-hig-designer` (read-only) · Depends on: T-112–T-116
  - Done when: report covers VoiceOver order across panes (Blocks before Trends), modal in-pane sheets, AX5 in both panes, Reduce Motion on mode switch, toolbar labels in vertical bars and overflow
- [x] **T-118** `privacyCover` and guidelines check (audit done 2026-10-19)
  - Owner: `apple-guidelines-auditor` (read-only) · Depends on: T-101, T-112
  - Done when: app-switcher snapshot hides both panes; orientation keys and launch screen valid; no new permissions or privacy-manifest changes needed
- [x] **T-119** `AdaptiveLayoutUITests`
  - Owner: `xctest-engineer` (modify) · Depends on: T-112
  - Files: `MonoUITests/AdaptiveLayoutUITests.swift`
  - Done when: with `-uiTesting -hasSeenOnboarding YES` and one block (landscape tests skip unless the window turns wide, i.e. on iPhones): landscape shows Blocks + Trends and no entry; Settings opens in the leading pane next to Trends and closes back to Blocks; portrait returns to the entry; the keyboard leaves the slider visible
- [ ] **T-120** Device / pose matrix run
  - Owner: `ui-ux-hig-designer` (read-only) · Depends on: T-101–T-116
  - Done when: every cell of §8.4.6 checked, including the open (partially folded) poses, which need Device Hub; issues filed as new tasks; the §8.4.6 open question answered
  - Status: open (2026-10-19); waiting for Device Hub
- [x] **T-121** Sync CLAUDE.md with §8.4
  - Owner: `swift-reviewer` (modify) · Depends on: T-107–T-112
  - Files: `CLAUDE.md`
  - Done when: main screen, adaptive layout, Blocks, Settings and design-system lines match the code (re-synced 2026-10-19)
- [x] ~~**T-122** Remove `GlassCircleButton`~~ — dropped: it is back on horizontal bars via `TopBarButton` (2026-10-19)
  - Owner: `swift-reviewer` (modify)
  - Files: `Mono/Views/Components/GlassCircleButton.swift`, spec §8 / §11, CLAUDE.md
  - Done when: approved; file deleted (no callers since T-108 / T-110); build green

---

## 13. Changelog

- **2026-11-04** — Settings redesign: glass `SettingsCard`s of gray `SettingsValueRow`s; Currencies page (`CurrenciesSettingsView`: 3–5 main currencies reordered by a long-press drag of the row — top = default, VoiceOver Move up / down —, user exchange rates as drafts saved with SAVE RATES; `ExchangeRates` in `Models/`, `UserRatesConverter`, `RateInput`); `SettingsMenuPicker` system menus (language, widget sources, currency, theme) applying the choice after the menu closes; Lighter Glass (`\.usesLighterGlass`); widget theme (`WidgetSettings.Theme` → `WidgetSnapshot.appearance`); About above Data. `AmountLabel` keeps one `Text` (numeric transitions for big amounts) and no longer overflows cards; `SlideToConfirmButton` uses `@GestureState`. Tests: `ExchangeRatesTests`, settings drafts / reorder.

- **2026-10-28** — Voice entry (F15) removed from the app before release and moved to planned (spec kept; code in `git stash` "voice-entry"). Added iCloud Backup (F12): Back Up Now, Back Up Daily, Restore from iCloud over the private CloudKit database (`BackupArchive`, `DataBackup`, `CloudKitBackupStore`, `CloudBackup`; `BackupTests`); CloudKit entitlement; `cloudKitDatabase: .none` on every store. Trends month button, month picker, tapped-day title and the Today VoiceOver label now follow the app language (`\.locale`). §1.1, §1.2, §9 updated.
- **2026-10-19** — iPhone landscape turned off by the user (portrait only; T-101 reverted; the `_iPad` key is dead with `TARGETED_DEVICE_FAMILY = 1`). Two-pane = regular width ∧ wider than tall (`resolve(isRegularWidth:isWiderThanTall:hasBlocks:)`, Duo inner held wide; held tall = `single`), re-decided only on width change so the keyboard can't flip it; `LayoutModeTests` 8 combinations. Trends pane has its own `NavigationStack` + principal `ScreenTitle("TRENDS")` (`showsHeader` removed); new `ScreenTitle` for BLOCKS / TRENDS; vertical bar shows `ScreenTitle("TRENDS")` while Trends is open. Edit block pushed in the Blocks pane (no `paneCover`); `paneSheet` panel at natural height; Create block detent `[.height]` only; `paneClose` is `PaneCloseAction?`. Landscape UI tests skip on iPhones. §2, §7, §8, §8.4, §10, §11, §12 updated.
- **2026-10-19** — Synced docs with the shipped adaptive layout: two-pane is now Blocks pane + Trends pane with no expense entry, decided by size classes only (`resolve(isRegularWidth:isCompactHeight:hasBlocks:)`; regular width or compact height) so the keyboard can't flip the layout; `ArrangementView` `.split`; Settings / Edit block / Create block / month picker open inside their pane (`presentsInPane`, `paneSheet`; the editor is pushed in the pane); vertical bar handling on the Duo outer display; `ExpenseEntryCard` compacts below a scaled 320pt offered height; BLOCKS title uses the TRENDS style; §7 nav map, §8 components, §8.4, §10, §11, §12 updated. T-113 dropped, T-117 / T-118 done, T-120 open (Device Hub), T-122 proposed (needs approval).
- **2026-10-19** — Added §8.4 iPhone Duo & adaptive layout (layout modes, two-pane `ArrangementView`, system toolbar `Label` buttons, readable widths, fold / occlusion, test matrix), §2 platform + orientations, §12 phase 10 checklist (T-101–T-121). Marked `GlassCircleButton` as non-toolbar in the target design; push screens move to the system back button.
- **2026-10-19** — Regular iPhones get the 52pt glass buttons back (`TopBarButton`; system buttons only in Duo vertical bars / panes), darker glass in dark mode; compact `ExpenseEntryCard` limited to the Duo outer display; scroll indicators hidden everywhere; app target inherits the 26.6 deployment target.
