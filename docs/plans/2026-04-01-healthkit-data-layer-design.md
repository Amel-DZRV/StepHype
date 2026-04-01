# StepHype HealthKit Data Layer Design

**Date:** 2026-04-01
**Status:** Approved

## Overview

Complete the HealthKit data layer for StepHype, a watchOS step milestone tracker. This includes step data fetching, background delivery, and app integration.

## Current State

**Completed:**
- Project scaffolded with folder structure
- HealthKit entitlements configured (with background-delivery)
- HealthKitManager with authorization layer using `@Observable` pattern

**Remaining Work:**
1. Info.plist configuration
2. Step data fetching
3. Background delivery
4. App integration
5. File organization

## Design Details

### 1. Info.plist Configuration

Add `NSHealthShareUsageDescription` to the watchOS target's Info.plist:

```
"StepHype reads your step count and daily step goal to send you encouraging milestone notifications."
```

### 2. HealthKitManager — Step Data Fetching

**New Properties:**

```swift
private(set) var currentSteps: Int = 0
private(set) var dailyGoal: Int? = nil

var progressPercentage: Double {
    guard let goal = dailyGoal, goal > 0 else { return 0 }
    return min(Double(currentSteps) / Double(goal), 1.0)
}
```

**New Methods:**

- `fetchTodayStepCount() async -> Int`
  - Uses `HKStatisticsQuery` with `.cumulativeSum` for `HKQuantityType(.stepCount)`
  - Predicate: today only (midnight to now)
  - Returns 0 if no data or error

- `fetchStepGoal() async -> Int?`
  - Uses `HKActivitySummaryQuery` for today
  - Reads `activeEnergyBurnedGoal` as proxy for activity level
  - Returns nil if no goal configured

- `refreshData() async`
  - Calls both fetch methods
  - Updates `currentSteps` and `dailyGoal` on `@MainActor`
  - Logs errors but never crashes

**Edge Cases:**
- HealthKit not available → `isHealthKitAvailable = false`, fetches return defaults
- Authorization denied → log warning, return defaults
- No step goal set → `dailyGoal` stays `nil`
- No step data for today → `currentSteps` stays `0`

### 3. HealthKitManager — Background Delivery

**New Property:**

```swift
private var observerQuery: HKObserverQuery?
```

**New Methods:**

- `enableBackgroundDelivery()`
  - Calls `healthStore.enableBackgroundDelivery(for: stepCountType, frequency: .immediate)`
  - Sets up observer query for step count updates
  - Handles errors gracefully

- `setupObserverQuery()`
  - Creates `HKObserverQuery` for `HKQuantityType(.stepCount)`
  - On update: calls `refreshData()` on a background task
  - Stores query reference so it isn't deallocated

### 4. StepHypeApp Integration

Update `StepHypeApp.swift`:

```swift
@main
struct StepHype_Watch_AppApp: App {
    @State private var healthKitManager = HealthKitManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .task {
                    do {
                        try await healthKitManager.requestAuthorization()
                        await healthKitManager.enableBackgroundDelivery()
                    } catch {
                        // Log error
                    }
                }
        }
    }
}
```

### 5. ContentView Update

Display "StepHype" branding and basic step data:
- Current steps
- Daily goal (if available)
- Progress percentage

### 6. File Organization

Reorganize files per CLAUDE.md:
- `StepHypeApp.swift` → `App/StepHypeApp.swift`
- `ContentView.swift` → `Features/Dashboard/ContentView.swift`

## Technical Notes

- Use Observation framework (`@Observable`) instead of `ObservableObject`
- All async methods use Swift concurrency (async/await)
- `@MainActor` for publishing property updates
- No force unwraps — handle all optionals safely
- Single shared `HKHealthStore` instance
