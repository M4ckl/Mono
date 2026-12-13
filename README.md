<p align="center">
  <img src="docs/icon.png" width="96" height="96" alt="Mono app icon">
</p>

<h1 align="center">Mono</h1>

<p align="center">
  <b>Track spending. Nothing more.</b><br>
  A minimalist, local-first expense tracker for iPhone, built with SwiftUI and SwiftData.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-26.3%2B-black" alt="iOS 26.3+">
  <img src="https://img.shields.io/badge/Swift-6-orange" alt="Swift 6">
  <img src="https://img.shields.io/badge/architecture-MVVM-blue" alt="MVVM">
  <img src="https://img.shields.io/badge/status-in%20App%20Store%20review-lightgrey" alt="Status">
</p>

<p align="center">
  <img src="docs/screenshots/01_entry.jpg" width="200" alt="Quick expense entry">
  <img src="docs/screenshots/02_blocks.jpg" width="200" alt="Spending blocks">
  <img src="docs/screenshots/03_trends.jpg" width="200" alt="Trends">
  <img src="docs/screenshots/07_widgets.jpg" width="200" alt="Widgets">
</p>

## About

Mono is a personal finance tracker for people who want to log spending in two seconds and see where the money
goes, without bank connections, budgets or charts they never read. Spending is organized into **blocks**
(for example "Food · PLN"), each with its own currency. Everything stays on the device; iCloud is used only
for an optional backup.

## Features

- **Quick add.** Type an amount, pick a block and slide to add. The entry currency is converted to the
  block's currency on save.
- **Spending blocks.** Today's total per block compared with yesterday; jiggle-mode editing, drag to
  reorder, rename, change currency with a custom rate, and a full history with swipe to delete.
- **Trends.** A collapsible card per block for any month: the total, a needs / extra / wants split and a
  per-day line chart (tap a day to see its total).
- **Home-screen widgets.** Small, medium and large widgets with the month's total, a chart and the
  needs / extra / wants split, in the user's chosen currency and language.
- **iCloud backup.** Manual or daily backups to the user's private CloudKit database, with a history of
  earlier backups, validation on restore and protection against an empty or much smaller backup
  replacing a good one.
- **Light and dark mode, 7 languages,** VoiceOver and Dynamic Type support.
- **Private.** No account, no analytics, no third-party dependencies.

## Tech stack

| Area | Used |
|---|---|
| UI | SwiftUI, custom gestures and transitions |
| Architecture | MVVM: views, view models, and services behind protocols (`BlockRepository`, `ExpenseRepository`) |
| Data | SwiftData with a versioned schema and migration plan (`SchemaV1` → `SchemaV3`) |
| Money | `Decimal` amounts, currency conversion with static or user-set rates |
| Backup | CloudKit private database (`CKAsset` archive, backup history) |
| Widgets | WidgetKit extension; data shared through an App Group snapshot |
| Tests | Swift Testing and XCTest UI tests, 33 test files covering view models, persistence, save failures and widget sync |
| Localization | String Catalogs (`.xcstrings`): English, Polish, German, Hindi, Spanish, Russian, Ukrainian |

## Project structure

```
Mono/
├── App/           App entry point, dependencies, launch arguments
├── Models/        SwiftData models, schema versions and migrations, currencies
├── Services/      Repositories, currency conversion, trends, backup, widget sync
├── ViewModels/    One view model per screen
├── Views/         Main screen, onboarding and shared components
└── Extensions/    Colors, dates, gestures, presentation helpers
MonoWidget/        WidgetKit extension
Shared/            Code shared by the app and the widget
MonoTests/         Unit tests
MonoUITests/       UI tests
```

`spec.md` is the full technical specification.

## Building

Requirements: Xcode 26 or later, iOS 26.3 or later.

1. Open `Mono.xcodeproj`.
2. Select your own development team under **Signing & Capabilities**, and change the bundle identifiers,
   the App Group and the iCloud container to your own.
3. Run the **Mono** scheme. Run the tests with **⌘U**. UI tests start the app with `-uiTesting`, which
   uses an in-memory store.

## License

Copyright © 2026 Mikhail Ramaniuk. All rights reserved. The code is public to read and review only.
See [LICENSE](LICENSE).

---

<p align="center">
  Designed and built by <a href="https://m4ckl.github.io/invercaro/">Invercaro</a>,
  an independent app studio by <a href="https://m4ckl.github.io/ramaniuk/">Mikhail Ramaniuk</a>.
</p>
