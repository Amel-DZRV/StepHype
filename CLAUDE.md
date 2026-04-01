# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

StepHype is a watchOS app built with SwiftUI. The project uses Xcode's modern file system synchronization (PBXFileSystemSynchronizedRootGroup) for source management - new Swift files added to the target directory are automatically included in the build without manual pbxproj editing.

## Build and Run

```bash
# Build the project (requires Xcode)
xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=<watch_model>' build

# Open in Xcode
open StepHype.xcodeproj
```

## Project Structure

Feature-based folder organization:

```
StepHype Watch App/
├── App/
│   └── StepHypeApp.swift           # App entry point (@main)
├── Features/
│   └── <FeatureName>/              # e.g., Onboarding, Dashboard, Settings
│       ├── <FeatureName>View.swift # Main feature view
│       └── <SubFeature>/           # Sub-feature folder if needed
│           └── <SubFeature>View.swift
├── Shared/
│   ├── Components/                 # Reusable UI components
│   ├── Extensions/                 # Swift extensions
│   └── Models/                     # Shared data models
└── Assets.xcassets/
```

When adding new features, create a new folder under `Features/`. If a feature has distinct sub-features, create sub-folders within.

## Development Configuration

- **Language**: Swift 5.0
- **UI Framework**: SwiftUI
- **Platform**: watchOS 26.4 (minimum deployment target)
- **Bundle ID**: com.fervordigital.StepHype.watchkitapp
- **Development Team**: YGJ87A89VB
- **Code Signing**: Automatic

## State Management

Use the **Observation framework** (`@Observable` macro) for state management instead of the legacy `ObservableObject` protocol.

```swift
// Preferred - Observation framework
@Observable
class DashboardViewModel {
    var stepCount: Int = 0
    var isLoaded: Bool = false
}

// Avoid - ObservableObject (legacy)
class DashboardViewModel: ObservableObject {
    @Published var stepCount: Int = 0
    @Published var isLoaded: Bool = false
}
```

Benefits of Observation framework:
- Fine-grained dependency tracking (only updates when accessed properties change)
- Cleaner syntax without `@Published` wrappers
- Better performance with SwiftUI views

## Adding New Files

Due to file system synchronization, new `.swift` files are automatically included in the build target.

## Architecture Principles

Follow SOLID, DRY, and YAGNI principles:

- **Single Responsibility**: Each type should have one reason to change
- **Open/Closed**: Open for extension, closed for modification
- **Liskov Substitution**: Subtypes must be substitutable for their base types
- **Interface Segregation**: Many specific interfaces over one general-purpose interface
- **Dependency Inversion**: Depend on abstractions, not concretions
- **DRY**: Don't repeat yourself - extract shared logic into reusable components
- **YAGNI**: Don't add functionality until it's actually needed

## View Composition

Each view should be decomposed into sub-views:

- **Private extensions**: For small, view-specific sub-views, use private `View` extensions within the same file
- **Separate files**: For reusable or complex sub-views, create dedicated view files in the appropriate feature folder

Example:

```swift
struct DashboardView: View {
    var body: some View {
        VStack {
            headerView
            metricsSection
            activityRing
        }
    }
}

// MARK: - Sub-views
private extension DashboardView {
    var headerView: some View { ... }
    var metricsSection: some View { ... }
    var activityRing: some View { ... }
}
```
