# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.
Use short answers, without excess code - only crucial information
Before refactoring and working with code, always read file

## Project

Mono is a minimalist, local-first iOS personal finance tracker (SwiftUI + SwiftData, no backend, no third-party dependencies). Users create "spending blocks" (a named category with a currency), log expenses against them, and view trends.

`spec.md` is the source of truth for the technical spec, the target MVVM architecture, the Swift stack rules and the migration roadmap. Read it before making architectural changes, and keep it updated.

## Build / test

The Xcode project is `Mono.xcodeproj`. Targets: `Mono`, `MonoTests`, `MonoUITests`. Scheme: `Mono`. Deployment target is iOS 26.6, set once at the project level (Liquid Glass `.glassEffect(...)` needs 26+). Swift language mode is 6.0 with default `MainActor` isolation; pure services/value types are marked `nonisolated`.

```bash
# Build
xcodebuild -project Mono.xcodeproj -scheme Mono -destination 'platform=iOS Simulator,name=iPhone Air,OS=27.0' build

# All unit tests
xcodebuild -project Mono.xcodeproj -scheme Mono -destination 'platform=iOS Simulator,name=iPhone Air,OS=27.0' test -only-testing:MonoTests

# Single suite (Swift Testing; use Suite/function names)
xcodebuild ... test -only-testing:MonoTests/TrendAnalysisTests
```

Use an installed **iOS 26.6+** simulator (`xcrun simctl list devices`). No linter is configured. Unit tests use Swift Testing (`import Testing`, `@Test`), one suite per file with shared helpers in `MonoTests/TestSupport.swift`, and the module is imported as `@testable import Mono`. Tests cover the pure services (fixed UTC calendar), the repositories (in-memory SwiftData), the view models and the V1 → V2 → V3 migrations. UI tests (`MonoUITests/ExpenseEntryUITests`) launch with `-uiTesting -hasSeenOnboarding YES` for an in-memory store; run them with `-only-testing:MonoUITests/ExpenseEntryUITests`.

The source folder `Mono/` is a file-system-synchronized group, so new `.swift` files placed on disk are picked up automatically; no `project.pbxproj` edits are needed.

## Architecture

MVVM over SwiftData, organized as `App/`, `Models/`, `ViewModels/`, `Views/`, `Services/`, `Extensions/`.

- **Entry point** (`App/MonoApp.swift`): `MonoApp` shows `LaunchView`, then (in `.task`, after the first frame, on the main actor) builds the `ModelContainer` and `AppDependencies` (block/expense repositories + `CurrencyConverter`) and injects both (`.modelContainer`, `.environment`). It gates on `@AppStorage("hasSeenOnboarding")`, showing `OnboardingView` first and then `MonoMainView`. The container comes from `ModelContainer.mono()`: models are `SchemaV3` (typealiased via `CurrentSchema` in `SchemaV3.swift`; `SchemaV1`/`SchemaV2` are frozen copies) with `MonoMigrationPlan`; any model change needs a new schema version + migration stage. If the store can't open, `DatabaseErrorView` is shown.
- **Data model**: `SpendingBlock` 1—* `ExpenseTransaction` (cascade delete, inverse `block`). `SpendingBlock.order` holds the user-defined sort order. Money is `Decimal` (`ExpenseTransaction.amount` over stored `value`; round with `Decimal.roundedToCents()`). Each expense stores its entry `timeZoneID`, and day totals use it. Blocks sort by `SpendingBlock.displayOrder` (`order`, then `createdAt`). `currency` is stored as a `String` raw value of `Currency` (12-currency library; the user's 3–5 main currencies from Settings feed `CurrencyPicker`) and read via `currencyCode: Currency?` (nil if unknown; never guess). Hard-coded rates live in `StaticRatesConverter`. `ExpenseTransaction.entry` gives a `SpendingEntry` value snapshot for the pure services.
- **Views read data with `@Query`** and never write to `ModelContext`. **ViewModels are `@Observable` classes** (no SwiftUI import, no `withAnimation`/haptics) that receive repository protocols in `init`; screens take `init(viewModel:)` and parents build them from `@Environment(AppDependencies.self)`. Views own animation (`withAnimation { viewModel.intent() }`) and haptics (`.sensoryFeedback`). Timed state uses stored, cancellable `Task`s with `Task.sleep`.
- **Main screen** (`Views/MonoMainView/`): `MonoMainView` is the quick expense-entry screen. `ExpenseEntryCard` holds the amount, currency and block pickers, and the only way to commit is dragging the knob of `SlideToConfirmButton` to the right end (checkmark + "ADDED" while `showAdded` is true). `MonoMainViewModel.addExpense` calls `ExpenseRepository.add`, which converts to the block's currency and rounds to cents. With no blocks, it shows `CreateBlockForm` (one name + currency row above the button) instead, and animates to the expense card when the first block appears. A top toolbar (or swiping the card right / left) opens Trends (`TrendsView` content slides in from the left inside the main `NavigationStack` while the top bar stays: the trailing Blocks button morphs into a `chevron.right` back button and TODAY becomes TRENDS; closes via `closeTrends`, back button or swipe left) and Blocks (navigation push, back = leading `chevron.left` `GlassCircleButton` + `dismiss()`, swipe right); see `Extensions/HorizontalSwipe`.
- **Blocks screen** (`BlocksView` + `BlocksViewModel`): lists `SpendingCard`s and owns block management: edit mode (long-press jiggle, delete badges), drag-to-reorder (the view measures each card's height; a private `DraggableRow` owns the drag offset so a drag frame only re-renders that row; other cards shift by the dragged card's height + spacing; the ViewModel exposes `beginDrag`/`updateDrag(toIndex:)`/`endDrag`/`shift(at:)`; `SpendingCard` takes `isEditMode` + `onEnterEditMode`, views call intents like `enterEditMode`/`edit(_:)`/`startCreatingBlock`), delete-all, and the create sheet (`CreateBlockViewModel`, the only block-creation path, also used by the inline form). Tapping a card calls `edit(_:)`, which builds the `EditBlockViewModel` once and opens `EditBlockView` (rename, currency + ratio, latest transactions with swipe-to-delete) which pushes `TransactionHistoryView`; both lists share `EditBlockViewModel.history` (`TransactionHistoryViewModel`: `recent`, sorted `transactions`, `delete`). Both use a `ScrollView` + `VStack` of `SwipeToDeleteRow`s (with `.transition(.swipeDeleteRow)`); deletes go through `ExpenseRepository.delete`. Every repository write saves immediately via `ModelContext.saveOrRollback()`; ViewModels expose failures as `errorMessage`, shown with `.errorAlert(_:)`.
  - **Local copy for reordering**: the view model keeps `localBlocks` as a mirror of the `@Query` result. `syncBlocks` only updates it when not dragging and not in edit mode. Reorder writes `order` back to the models on drag end.
- **Trends** (`Views/TrendsView/`): `TrendsViewModel` holds the selected month (clamped picker range, shown on the bottom button and edited in `MonthYearPickerSheet`) and which `TrendBlockCard`s are expanded; `TrendsViewModel.summary(for:)`/`days(for:)` call `Services/SpendingAggregator` (pure, `now`/`calendar` injected) for the month summary and per-day `DayPoint`s for `SpendingLineChart` (Canvas monotone spline, no Charts framework); `TrendBlockCard` owns the tapped-day state; `Services/TrendAnalysis` is a pure median-threshold heuristic splitting each expense into needs/wants/extra, with `Floors` converted to the block's currency (spec §6.1). The month picker runs from 2 years back to December 2100. `Extensions/Date.swift` provides `monthYearString()`.
- **Settings** (`Views/SettingsView/`, `SettingsViewModel` over `SettingsStore`): sheet opened by the leading gear button in Trends; main currencies (3–5), app language (`AppLanguage`, applied via `.environment(\.locale)` in `MonoApp`), Privacy Policy + Support links.
- **Theming**: the screen background is `Color.monoBackground` (asset `MonoBackground`, auto-generated symbol: light F1F1F1, dark black). Other colors still branch on `@Environment(\.colorScheme)` per view (spec §8.2).

## Design system

Only three surface styles are allowed:
1. **Bottom buttons**: solid white (dark) / black (light) — `CapsuleButton` (dimmed solid when disabled), `SlideToConfirmButton`.
2. **Glass blocks**: `.glassCard()` for primary cards (`isStatic: true` cross-fades the glass to a solid look-alike while a card rotates — Liquid Glass doesn't follow transforms, so never scale/rotate a card while its glass is live; `SpendingCard` starts the jiggle only after the fade) (`ExpenseEntryCard`, `TrendBlockCard`, `SpendingCard`, ratio card). `GlassCircleButton` (every top-bar button; system back buttons are hidden) is a single-layer interactive `.glassEffect` circle — lighter tint in dark mode.
3. **Secondary blocks**: `.secondaryBlock()` / `Color.secondaryBlockFill(for:)` — solid dark gray / light gray for pills, fields, `AnalysisBlock`, transaction rows.

Small bottom sheets (`MonthYearPickerSheet`, `CreateBlockView`) use a `.height` detent + `.monoSheetBackground()` (darker in dark mode). `Color.mutedText(for:)` is the dark-mode-lighter secondary label colour used on Trends. Amount input goes through `Services/AmountInput.sanitized` (no leading zeros, max 2 decimals) in `MonoMainViewModel.amountString`'s `didSet`; amounts are shown with `Decimal.amountText` / `centsText`. Block names go through `BlockName.normalized`. UI strings are `LocalizedStringKey`s collected in `Localizable.xcstrings` (translated into pl, de, hi, es, ru, uk, zh-Hans — add translations for every new string); use `Text(verbatim:)` / `CapsuleButton(verbatim:)` for data.

Shared UI lives in `Views/Components/` (incl. `AmountLabel` — amount + currency that steps the font down 3pt and finally wraps the currency to a second line; used by `SpendingCard` and `TrendBlockCard`; `CurrencyPicker` — the only currency menu; `NoTransactionsLabel`; `EmptyStateLabel` ("NO BLOCKS YET" on Blocks and Trends); `TransactionRow` and `SwipeToDeleteRow`: in-block red delete button revealed by a swipe; tap it, swipe again or long-swipe to delete — used instead of `.swipeActions`; it commits `onDelete` immediately and only delays the removal animation, so don't wrap `onDelete` in `withAnimation`). Set fonts only with `.scaledFont(size:weight:)` (Dynamic Type); refresh "today" state with `.onDayChange`. Prefer these over new ad-hoc card/button styles.
