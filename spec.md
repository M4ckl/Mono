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
| F9 | View, edit and delete individual transactions | 🔲 |
| F10 | Themes ("6 themes, one style" per README) | 🔲 |
| F11 | Localization (String Catalog) | 🔲 |
| F12 | Data export / backup | 🔲 (nice-to-have) |

### 1.2 Non-goals
- No server sync, analytics SDKs or remote config. iCloud sync would be optional and comes later (see §9).
- No live exchange-rate feeds for now. Rates are static and the user can override them.

---

## 2. Platform & toolchain

| Item | Value |
|---|---|
| Platform | iOS (iPhone; portrait). The app target has `TARGETED_DEVICE_FAMILY = 1` |
| Deployment target | **iOS 27.0**, set once at the project level ✅ (Liquid Glass `.glassEffect` needs iOS 26 or later) |
| Xcode project | `Mono.xcodeproj` |
| Targets | `Mono` (app), `MonoTests` (unit), `MonoUITests` (UI) |
| Schemes | `Mono`, `Mono Beta` (leftover, builds the same app) |
| Bundle IDs | App: Debug `mikhailromaniuk.Mono`, Release `mikhailromaniuk.MonoBeta` (**must be unified before release**, see the audit); `mikhailromaniuk.MonoTests`, `mikhailromaniuk.MonoUITests` |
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

Use any installed **iOS 27** simulator (`xcrun simctl list devices`); 26.x simulators can't run the app.

---

## 3. Technology stack

"Modern Swift stack" in this project means the following. Use the right-hand column; don't introduce the left.

| Concern | Use | Don't use |
|---|---|---|
| UI | **SwiftUI** | UIKit views / storyboards (except the launch storyboard) |
| Observation | **Observation** (`@Observable`, `@Bindable`, `@State` ownership) | `ObservableObject`, `@Published`, `@StateObject`, `@ObservedObject`, Combine |
| Persistence | **SwiftData** (`@Model`, `@Query`, `ModelContext`, `VersionedSchema`) | Core Data, `UserDefaults` for domain data, files |
| Concurrency | **Swift Concurrency** (`async/await`, `Task`, `Task.sleep(for:)`, `.task {}` modifier), Swift 6 strict checking | `DispatchQueue.main.asyncAfter`, GCD, completion handlers |
| Navigation | `NavigationStack` + `navigationDestination`, `sheet`, `fullScreenCover` | `NavigationView` |
| Charts | **Swift Charts** for standard charts. Exception by decision: the Trends day chart is a custom `Canvas` monotone spline with edge overrun (`SpendingLineChart`), a look Swift Charts can't reproduce | custom drawing for standard charts |
| Haptics | **`.sensoryFeedback(_:trigger:)`** in views | `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator` |
| Formatting | **`FormatStyle`** (`.formatted(...)`, `Decimal.FormatStyle.Currency`, `Date.FormatStyle`) | creating `DateFormatter` / `NumberFormatter` on the fly |
| Money | **`Decimal`** | `Double` for stored amounts |
| Visual style | **Liquid Glass** (`.glassEffect`) via the shared `glassCard()` / `CapsuleButton` | ad-hoc card/button styles |
| Small settings | `@AppStorage` | — |
| Localization | **String Catalog** (`Localizable.xcstrings`) | hard-coded user-facing strings (target) |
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
- Domain value types (`Currency`, `Money`, `DayPoint`) are `struct`/`enum`, `Sendable`, `Hashable`.

### 4.3 Dependency injection ✅

`MonoApp` builds one `ModelContainer` and one `AppDependencies` container and injects both:

```swift
@main
struct MonoApp: App {
    let container: ModelContainer
    let dependencies: AppDependencies

    init() {
        container = try ModelContainer(for: SpendingBlock.self)   // + VersionedSchema in phase 6
        dependencies = AppDependencies(context: container.mainContext)
    }

    var body: some Scene {
        WindowGroup { RootView() }
            .modelContainer(container)
            .environment(dependencies)
    }
}

@Observable final class AppDependencies {
    let blocks: any BlockRepository
    let expenses: any ExpenseRepository
    let converter: any CurrencyConverter
    // init(context:) builds the SwiftData-backed implementations
}
```

Screens create their ViewModel from the environment once, in `init`. `State(initialValue:)` is evaluated only on first creation:

```swift
struct BlocksScreen: View {               // thin wrapper: reads env
    @Environment(AppDependencies.self) private var deps
    var body: some View { BlocksView(viewModel: BlocksViewModel(repository: deps.blocks)) }
}

struct BlocksView: View {
    @State private var viewModel: BlocksViewModel
    init(viewModel: BlocksViewModel) { _viewModel = State(initialValue: viewModel) }
}
```

Previews and tests inject in-memory or fake implementations the same way.

> **Current state ✅:** `App/AppDependencies.swift` holds the SwiftData repositories and the converter. Parent views read it from the environment and build child ViewModels (`MonoApp` → `MonoMainView`, `MonoMainView` → `BlocksView`, `BlocksView` → `EditBlockView`). No view touches `ModelContext`.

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
| `name` | `String` | `String` | Non-empty after trimming whitespace |
| `currency` | `String` (raw `Currency`) + typed `currencyCode` accessor ✅ | same | See §5.3 |
| `order` | `Int` | `Int` | User sort order. 0-based, contiguous |
| `createdAt` | — | 🔲 `Date` | Needed for stable tie-breaking and future features |
| `transactions` | `[ExpenseTransaction]` | same | `@Relationship(deleteRule: .cascade, inverse: \ExpenseTransaction.block)` |

Computed: `todayAmount`, `yesterdayAmount`, both built on `total(onDayOf:calendar:)`.

**`ExpenseTransaction`** (`Models/ExpenseTransaction.swift`)

| Property | Type (current) | Type (target) | Notes |
|---|---|---|---|
| `id` | `UUID` | `UUID` | |
| `amount` | `Double` | 🔲 `Decimal` | Always in the **block's** currency, > 0, rounded to 2 decimal places |
| `date` | `Date` | `Date` | Time of entry |
| `note` | — | 🔲 `String?` | Optional, for F9 |
| `block` | `SpendingBlock?` | same | Inverse of `transactions` |

Container registration: `.modelContainer(for: SpendingBlock.self)` registers `ExpenseTransaction` through the relationship.

### 5.2 Schema versioning (target 🔲, required before any model change)

- Wrap the current models in `enum SchemaV1: VersionedSchema`.
- Every later change (e.g. `Double` → `Decimal`, new fields) adds a `SchemaV2` and a `MigrationStage` in `MonoMigrationPlan: SchemaMigrationPlan`.
- **Never ship a model change without a migration stage.** Users' local data is the only copy.

### 5.3 Currency

`Models/Currency.swift`: `enum Currency: String, CaseIterable` with `usd`, `eur`, `pln`.

- Store it as a `String` raw value in SwiftData, but **expose it typed** through `SpendingBlock.currencyCode` ✅. Lists use `Currency.allCases`; there are no string-typed currency lists ✅.
- Default currency for new blocks: `PLN`.
- Exchange rates are hard-coded in `StaticRatesConverter` (`Services/CurrencyConverter.swift`) ✅:

| From → To | Rate |
|---|---|
| USD → EUR | 0.92 |
| EUR → USD | 1.08 |
| USD → PLN | 4.00 |
| PLN → USD | 0.25 |
| EUR → PLN | 4.30 |
| PLN → EUR | 0.23 |
| same → same | 1.0 |

✅ They sit behind `protocol CurrencyConverter { func rate(from: Currency, to: Currency) -> Decimal }`, so a live or user-defined rate source can replace them without touching ViewModels.

### 5.4 Transient value types
- `DayPoint { day, amount, isFuture }` holds one day of the Trends line chart.
- `TrendAnalysis { needs, wants, extra }` is the output of the analysis service.
- `SpendingEntry { amount, date }` is a `Sendable` snapshot of a transaction (`ExpenseTransaction.entry`) used as input to the pure services.

✅ Ids are stable (`weekNumber`, `date`), not `UUID()` on every build.

### 5.5 Money rules
- 🔲 Store amounts as `Decimal`. Convert user input with `Decimal(string:locale:)` and accept both `,` and `.` as the decimal separator.
- Round to **2 fractional digits** (banker's rounding is not required; use `.plain`) **at write time**, after currency conversion.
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
    // `amount` is `Double` until the phase 6 Decimal migration
    func add(amount: Double, in currency: Currency, to block: SpendingBlock, at date: Date) throws
    func delete(_ transaction: ExpenseTransaction) throws
}

protocol CurrencyConverter {
    func rate(from: Currency, to: Currency) -> Decimal
}
```

- SwiftData implementations wrap `ModelContext`. They rely on autosave, and call `try context.save()` explicitly only after multi-object operations (reorder, delete all, currency change) so that the changes persist atomically.
- `ExpenseRepository.add` performs conversion with the converter and rounds to 2 decimal places.

### 6.1 TrendAnalysis (`Services/TrendAnalysis.swift`) ✅

A pure median-based heuristic. Input: a block's transactions for one period, and the number of days in that period (only guarded `> 0`).

1. If there are no transactions or `daysInPeriod ≤ 0`, return `(0, 0, 0)`.
2. `median` of all amounts. `needsLimit = max(median × 1.2, 30)`, `wantsLimit = max(median × 3, 100)`.
3. Per transaction:

| Amount | needs | wants | extra |
|---|---|---|---|
| `≤ needsLimit` (usual) | amount | — | — |
| `≤ wantsLimit` (above usual) | needsLimit | amount − needsLimit | — |
| `> wantsLimit` (anomaly) | needsLimit | wantsLimit − needsLimit | amount − wantsLimit |

4. needs + wants + extra always equals the period total. The 30 / 100 floors are not currency-scaled yet (audit finding).

✅ The input is `[SpendingEntry]`, and the service is `nonisolated`, so tests don't need SwiftData (`TrendAnalysisTests` covers two worked scenarios).

### 6.2 Chart aggregation (`Services/SpendingAggregator.swift`) ✅
- **Days of month:** `daysOfMonth` returns one `DayPoint` per calendar day of the month (28–31), summing that day's entries. A day is `isFuture` if it starts after today.
- **Month summary:** `monthSummary` returns the month's entries (`[start, nextMonthStart)`), the total and `TrendAnalysis`. `TrendBlockCard` uses it.
- `now` and `calendar` are parameters. The selected chart day is view state (`TrendBlockCard`).

---

## 7. Screens & ViewModels

Navigation map:

```
MonoApp
 ├─ OnboardingView                (until hasSeenOnboarding == true)
 └─ MonoMainView  [NavigationStack]
     ├─ CreateBlockForm           (inline, when no blocks exist)
     ├─ ExpenseEntryCard + SlideToConfirmButton
     ├─ toolbar ◀ TrendsView      (content slides in from the left inside the main stack; the bar stays and morphs)
     └─ toolbar ▶ BlocksView      (navigationDestination push)
          ├─ CreateBlockView      (sheet, .height(200) detent, darker in dark mode)
          └─ EditBlockView        (fullScreenCover(item:))
```

| Screen | View files | ViewModel | Responsibilities |
|---|---|---|---|
| Onboarding | `Views/OnboardingView/OnboardingView.swift` | — (stateless) | Animated intro and "Get Started" → sets `hasSeenOnboarding` |
| Main (expense entry) | `Views/MonoMainView/MonoMainView.swift`, `Components/ExpenseEntryCard.swift`, `Components/CreateBlockForm.swift` | `MonoMainViewModel` | Amount input (digits, `.` and `,` only), entry currency, selected block (kept valid as blocks change, defaults to the first; selecting a block resets the currency to the block's). Commit only via `SlideToConfirmButton`: drag the knob ≥85% of the track; the knob stays at the end with a checkmark and "ADDED" for 1.5 s, then springs back. With no blocks, `CreateBlockForm` (single name + currency row above the create button) is shown; creating the first block transitions to the expense card with a spring (form slides down, card scales in) |
| Blocks | `Views/MonoMainView/BlocksView.swift`, `Components/SpendingCard.swift` | `BlocksViewModel` | List of blocks with today vs. yesterday. Custom glass back button (system back hidden). Edit mode (long-press 0.5 s → jiggle, delete badges, Delete All / Done replace the back button, scroll disabled), delete one (alert + 2 s "Deleted" toast), delete all (alert), drag to reorder |
| Create block | `Components/CreateBlockView.swift` → `CreateBlockForm` | `CreateBlockViewModel` | Name (required, trimmed) and currency (default PLN). The form reports `(name, currency)` and the owning ViewModel creates the block through `BlockRepository` |
| Edit block | `Components/EditBlockView.swift` (`ScrollView` + `SwipeToDeleteRow`) | `EditBlockViewModel` | Rename. Currency menu; the ratio card is always shown and its rate field unlocks once a different currency is picked (pre-filled with the default rate). Save multiplies **every past transaction** by the rate. Latest 5 transactions (`TransactionRow` in `SwipeToDeleteRow`) and "more" → History. "SAVE CHANGES" only appears once the name or currency changed |
| Transaction history | `Components/TransactionHistoryView.swift` | `TransactionHistoryViewModel` | All transactions of the block; segmented sort (date: newest first, amount: largest first, ties newest first); swipe to delete |
| Trends | `Views/TrendsView/TrendsView.swift`, `Components/TrendBlockCard.swift`, `Components/SpendingLineChart.swift`, `Components/AnalysisBlock.swift`, `Components/MonthYearPickerSheet.swift` | `TrendsViewModel` | Opened by the top-left button or a right swipe on the expense card; only the content slides in from the left while the main top bar stays: TODAY slides out right as TRENDS arrives from the left, and the trailing Blocks button becomes a `chevron.right` back button (closes; so does a left swipe while no chart is expanded). Bottom `CapsuleButton` shows the month/year and opens a wheel picker sheet (selection clamped to −24 months … December 2100). One collapsible glass card per block (expanded set lives in `TrendsViewModel`): collapsed shows name + month total; expanded moves the total to the leading edge and adds bordered needs/extra/wants pills and a scrollable per-day spline chart centred on today |

### 7.1 Reordering contract (Blocks)
- `BlocksViewModel.localBlocks` mirrors the `@Query` result. `syncBlocks` updates it **only when not dragging and not in edit mode**, so live store updates can't fight the gesture. `endEditMode(with:)` re-syncs when edit mode ends.
- Cards keep a constant height (block name is one line) so the fixed stride stays accurate. Scroll stays disabled in edit mode so the drag gesture owns the touch.
- The drag offset is mapped to an index using a fixed **`cardStride = 160pt`**. While dragging, other cards shift by ±stride. On drag end, the array is reordered and `order` is rewritten as `0…n-1`.
- ✅ Gesture math (`DragGesture`, `cardStride`, `dragOffset`) and haptics (`.sensoryFeedback`) live in the view. The ViewModel exposes `beginDrag(_:)`, `updateDrag(toIndex:)`, `endDrag()` (calls `BlockRepository.reorder`) and `shift(for:)` (−1/0/+1).

### 7.2 Logic moved out of views ✅
- `TrendBlockCard` uses `SpendingAggregator.monthSummary`.
- `MonoMainView` creates blocks through `MonoMainViewModel.createBlock` → `BlockRepository`.
- Every screen sorts blocks by `order`.

### 7.3 Legacy ✅
`AddExpenseView`, `AddExpenseViewModel` and `BlockSelectionChip` have been deleted.

---

## 8. Design system

Shared UI lives in `Views/Components/`. **Always prefer these over new ad-hoc styles.**

| Component | API | Use |
|---|---|---|
| `glassCard()` | `.glassCard(cornerRadius: CGFloat = 30, isStatic: Bool = false)` | Liquid Glass surface with a gradient hairline border (`ExpenseEntryCard`, `TrendBlockCard`, `SpendingCard`, ratio card). `isStatic: true` cross-fades the glass to a solid look-alike for views that rotate (Liquid Glass doesn't follow transforms); used for the edit-mode jiggle |
| `secondaryBlock()` | `.secondaryBlock(cornerRadius: CGFloat = 16)` | Solid dark gray / light gray surface for pills, fields, `AnalysisBlock`, transaction rows |
| `CapsuleButton` | `CapsuleButton(title:isEnabled:action:)` | Full-width 70pt bottom action: solid white (dark) / black (light). Disabled: dimmed solid in dark mode, the disabled-slider glass look (no live glass) in light mode |
| `GlassCircleButton` | `GlassCircleButton(systemName:label:action:)` | 52pt single-layer interactive glass circle for every top-bar button (use with `.sharedBackgroundVisibility(.hidden)`) |
| `SlideToConfirmButton` | `SlideToConfirmButton(title:isEnabled:isCompleted:onConfirm:)` | 70pt track with a draggable knob; glass when idle, solid when enabled/completed; checkmark + "ADDED" while `isCompleted`; `onConfirm` returns success; VoiceOver action gated on `isEnabled` |
| `AmountLabel` | `AmountLabel(amount:currency:size:weight:alignment:currencyColor:)` | Amount + currency on one baseline; steps the font down 3pt (4 sizes), then wraps the currency to a second line |
| `TransactionRow` | `TransactionRow(transaction:currency:)` | Date, time and amount of one transaction (no background; drawn by `SwipeToDeleteRow`) |
| `SwipeToDeleteRow` | `SwipeToDeleteRow(onDelete: () -> Bool, content:)` + `.transition(.swipeDeleteRow)` | In-block red delete button revealed by a swipe; tap it, swipe again or long-swipe. The whole block turns red, then collapses. Restores itself if `onDelete` returns `false`; the delay runs in a cancellable `.task(id:)` |
| `dismissKeyboardOnSwipeDown(_:)` | `.dismissKeyboardOnSwipeDown($focus)` | Clears focus on a mostly vertical downward swipe |
| `onHorizontalSwipe(isEnabled:left:right:)` | `.onHorizontalSwipe(left:right:)` | Screen navigation by a clearly horizontal swipe (main card ↔ Blocks / Trends, swipe back) |
| `monoSheetBackground()` | `.monoSheetBackground()` | Small bottom sheets (month picker, new block): darker background in dark mode |

### 8.1 Visual language
- Monochrome. Accent = `.white` in dark mode and `.black` in light mode. Semantic colors only for meaning (green = less than yesterday, red = more, red = destructive).
- Backgrounds: `Color.monoBackground` (asset `MonoBackground`: light F1F1F1, dark black).
- Typography: system font. Uppercase tracked labels (`.tracking(2)`) for titles and section headers, and large semibold or bold numerals for amounts.
- Corner radii: cards 30, pills and fields 14–16, buttons 35 (capsule).
- Motion: springs (`response 0.4–0.6`, `damping 0.75–0.8`) for state changes, and `easeIn 0.25` for the card fly-out.

### 8.2 Theming (in progress)
✅ Screen background is the `monoBackground` asset color; secondary blocks use `Color.secondaryBlockFill(for:)`.
Colors are currently repeated per view by branching on `@Environment(\.colorScheme)`. Replace this with a single `Theme` / color tokens (`Color.monoBackground`, `.monoCard`, `.monoAccent`, …) defined once (asset catalog colors with light and dark variants, or a `ShapeStyle` extension). This is also the foundation for F10 (multiple themes).

### 8.3 Accessibility (🟡 partially in place: labels, slide-to-add action, Move up/down, chart adjustable action, Reduce Motion for jiggle and Trends; Dynamic Type still 🔲)
- Every icon-only button has an `accessibilityLabel` (toolbar Trends/Blocks, close, delete badge).
- Amounts are read with their currency.
- Use Dynamic Type–friendly fonts (`.largeTitle` etc. or `relativeTo:`) where layout allows.
- Every gesture-only action has a button alternative (slide-to-add has an `accessibilityAction`; reorder needs `accessibilityAction`s or a Move button).
- Respect Reduce Motion for the jiggle and fly-out animations.

---

## 9. Persistence & data safety
- Store: the default SwiftData on-disk store in the app sandbox.
- Autosave is on by default. Explicit `save()` after bulk operations (§6).
- Destructive operations (delete block, delete all, currency conversion of history) **always** require confirmation UI.
- Currency change rewrites historical amounts in place. This is lossy by design, and the UI warns about it.
- 🔲 iCloud sync (CloudKit) is optional and comes later. If adopted, model constraints apply: every property optional or defaulted, no `@Attribute(.unique)`, and every relationship optional. Keep this in mind when evolving the schema.

---

## 10. Testing strategy

| Layer | Framework | Approach |
|---|---|---|
| Services (pure) | Swift Testing | Table-driven tests (`@Test(arguments:)`) for `TrendAnalysis`, aggregation and conversion. No SwiftData needed once inputs are value types |
| Repositories | Swift Testing | Real SwiftData with `ModelConfiguration(isStoredInMemoryOnly: true)` |
| ViewModels | Swift Testing | Inject fake repositories and converter. Assert state transitions and intents (`canSave`, selection sync, reorder indices, delete flows) |
| UI | XCTest (`MonoUITests`) | Smoke flows: onboarding → create block → add expense → see it on Blocks |

Conventions:
- Test module: `@testable import Mono`. One suite per file in `MonoTests/`; shared helpers (`calendar`, `date`, `makeContainer`, `FixedRateConverter`) live in `TestSupport.swift`.
- One test `struct` per unit (`TrendAnalysisTests`, `MonoMainViewModelTests`, …). Mark it `@MainActor` when it touches main-actor types.
- Inject the date and calendar into anything that depends on "today", so tests are deterministic (`SpendingAggregator`, `TrendsViewModel(now:calendar:)`, `SpendingBlock.total(onDayOf:calendar:)`).

Current coverage: `TrendAnalysisTests`, `SpendingAggregatorTests`, `StaticRatesConverterTests`, `AmountInputTests`, `TransactionSortingTests` (pure services, fixed UTC calendar); `BlockRepositoryTests`, `ExpenseRepositoryTests` (in-memory SwiftData: order after delete, reorder, cascade, currency rounding, conversion); `EditBlockViewModelTests` (`hasChanges`, `isValid`, `parsedRate`); `TrendsViewModelTests`, `TrendsViewModelExpansionTests`. Missing: `MonoMainViewModel`, `BlocksViewModel`, `TransactionHistoryViewModel`.

---

## 11. Project structure & conventions

```
Mono/
├── App/            MonoApp.swift (composition root), AppDependencies, Launch Screen
├── Models/         @Model classes, Schema versions 🔲, Currency, value types (SpendingEntry, DayPoint)
├── Services/       BlockRepository + SwiftDataBlockRepository, ExpenseRepository + SwiftDataExpenseRepository,
│                   CurrencyConverter + StaticRatesConverter, TransactionSorting, TrendAnalysis, SpendingAggregator, AmountInput
├── ViewModels/     One @Observable per screen/feature
├── Views/
│   ├── Components/     Shared design system (GlassCardModifier, SecondaryBlockModifier, SheetBackgroundModifier,
│   │                   CapsuleButton, SlideToConfirmButton, GlassCircleButton, AmountLabel, TransactionRow, SwipeToDeleteRow)
│   ├── OnboardingView/
│   ├── MonoMainView/   Main + Blocks screens, Components/ (incl. SpendingCardContent, RecentTransactionsList)
│   └── TrendsView/     Trends screen, Components/ (incl. TrendBlockCardContent)
├── Extensions/     Date.monthYearString, Double.roundedToCents, Logger.persistence, Color+Mono tokens,
│                   AnyTransition.swipeDeleteRow, dismissKeyboardOnSwipeDown, onHorizontalSwipe
└── Resources/      Assets.xcassets, Localizable.xcstrings 🔲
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
- Comments explain *why*, not *what*. Use `///` doc comments on shared components and public intents.
- No third-party packages.

---

## 12. Migration roadmap (current → target MVVM)

Run these phases in order. Each one leaves the app shippable. Phases 1–5 are done ✅.

1. ✅ **Cleanup.** Delete the legacy files (§7.3). Unify the deployment target. Unify block sort order. Rename the mismatched files.
2. ✅ **Concurrency.** Replace every `DispatchQueue.main.asyncAfter` with `Task { try? await Task.sleep(for:) }` (stored and cancellable). Switch to **Swift 6** language mode and fix the diagnostics.
3. ✅ **Presentation out of ViewModels.** Remove `SwiftUI`/UIKit from ViewModels: animations, `DragGesture.Value`, haptics → `.sensoryFeedback`.
4. ✅ **Services layer.** Introduce `CurrencyConverter`, `BlockRepository` and `ExpenseRepository`, plus `AppDependencies` injected through the environment. ViewModels take dependencies in `init`. Views stop writing to `ModelContext`.
5. ✅ **Pure logic extraction.** Move chart aggregation into `SpendingAggregator`, and move the `TrendBlockCard` math out of the view. Inject `now` and `calendar`. Use stable ids for chart data.
6. **Schema V1 → V2.** Add the `VersionedSchema` baseline, then migrate `amount: Double → Decimal` and add `createdAt` (and later `note`), with a migration stage.
7. **Theme tokens and accessibility.** Central colors, accessibility labels and actions, Reduce Motion.
8. **Tests.** ViewModel and repository test suites (§10).
9. **New features.** F9 transaction list and edit, F10 themes, F11 localization.
