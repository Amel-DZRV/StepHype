# HealthKit Data Layer Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Complete the HealthKit data layer for StepHype with step fetching, background delivery, and app integration.

**Architecture:** Extend the existing `HealthKitManager` with data fetching and background delivery capabilities. Use the Observation framework (`@Observable`) for state management. Integrate with `StepHypeApp` for lifecycle management.

**Tech Stack:** Swift 5.0, SwiftUI, HealthKit, watchOS 10+, Observation framework

---

## Task 1: Add Info.plist with HealthKit Usage Description

**Files:**
- Create: `StepHype Watch App/Info.plist`

**Step 1: Create Info.plist with HealthKit usage description**

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>NSHealthShareUsageDescription</key>
	<string>StepHype reads your step count and daily step goal to send you encouraging milestone notifications.</string>
	<key>UIBackgroundModes</key>
	<array>
		<string>health-kit</string>
	</array>
</dict>
</plist>
```

**Step 2: Verify project compiles**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add "StepHype Watch App/Info.plist"
git commit -m "$(cat <<'EOF'
feat: add Info.plist with HealthKit usage description

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
EOF
)"
```

---

## Task 2: Add Step Data Fetching to HealthKitManager

**Files:**
- Modify: `StepHype Watch App/Shared/Services/HealthKitManager.swift`

**Step 1: Add new properties for step data**

Add after the `authorizationStatus` property:

```swift
    // MARK: - Step Data

    private(set) var currentSteps: Int = 0
    private(set) var dailyGoal: Int? = nil

    var progressPercentage: Double {
        guard let goal = dailyGoal, goal > 0 else { return 0 }
        return min(Double(currentSteps) / Double(goal), 1.0)
    }
```

**Step 2: Add fetchTodayStepCount method**

Add after `updateAuthorizationStatus()` method:

```swift
    // MARK: - Data Fetching

    /// Fetches today's step count from HealthKit.
    /// Uses HKStatisticsQuery with cumulativeSum for the step count type.
    /// Returns 0 if no data is available or an error occurs.
    func fetchTodayStepCount() async -> Int {
        guard isHealthKitAvailable() else {
            print("[HealthKitManager] HealthKit not available")
            return 0
        }

        let stepCountType = HKQuantityType(.stepCount)

        // Create predicate for today (midnight to now)
        let calendar = Calendar.current
        let now = Date()
        let startOfDay = calendar.startOfDay(for: now)
        let predicate = HKQuery.predicateForSamples(withStart: startOfDay, end: now, options: .strictStartDate)

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: stepCountType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, error in
                if let error = error {
                    print("[HealthKitManager] Error fetching step count: \(error.localizedDescription)")
                    continuation.resume(returning: 0)
                    return
                }

                guard let result = result,
                      let sum = result.sumQuantity() else {
                    print("[HealthKitManager] No step data available for today")
                    continuation.resume(returning: 0)
                    return
                }

                let stepCount = Int(sum.doubleValue(for: HKUnit.count()))
                print("[HealthKitManager] Fetched step count: \(stepCount)")
                continuation.resume(returning: stepCount)
            }

            healthStore.execute(query)
        }
    }
```

**Step 3: Add fetchStepGoal method**

Add after `fetchTodayStepCount()` method:

```swift
    /// Fetches the daily step goal from HealthKit activity summary.
    /// Note: Apple Health doesn't have a direct "step goal" - we use the active energy goal
    /// as a proxy to determine if the user has configured activity goals.
    /// Returns nil if no goal is configured.
    func fetchStepGoal() async -> Int? {
        guard isHealthKitAvailable() else {
            print("[HealthKitManager] HealthKit not available")
            return nil
        }

        return await withCheckedContinuation { continuation in
            let calendar = Calendar.current
            let now = Date()
            let startOfDay = calendar.startOfDay(for: now)
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? now
            let predicate = HKQuery.predicateForSamples(withStart: startOfDay, end: endOfDay, options: .strictStartDate)

            let query = HKActivitySummaryQuery(quantityType: nil, predicate: predicate) { _, summaries, error in
                if let error = error {
                    print("[HealthKitManager] Error fetching activity summary: \(error.localizedDescription)")
                    continuation.resume(returning: nil)
                    return
                }

                guard let summaries = summaries, !summaries.isEmpty else {
                    print("[HealthKitManager] No activity summary available")
                    continuation.resume(returning: nil)
                    return
                }

                // Use the first summary for today
                let summary = summaries[0]
                // Apple Watch uses activeEnergyBurnedGoal as the primary "move" goal
                // We'll use this as a proxy - typically 1 point ≈ 1 calorie burned
                // A common step goal is 10,000 steps which roughly correlates to active energy
                let energyGoal = summary.activeEnergyBurnedGoal.doubleValue(for: .kilocalorie())

                // If there's an energy goal set, estimate a step goal
                // Typical ratio: ~0.04-0.05 kcal per step, so we estimate:
                // For a 400 kcal goal, that's roughly 8,000-10,000 steps
                if energyGoal > 0 {
                    let estimatedStepGoal = Int(energyGoal * 25) // Rough estimate
                    print("[HealthKitManager] Estimated step goal from energy goal: \(estimatedStepGoal)")
                    continuation.resume(returning: estimatedStepGoal)
                } else {
                    continuation.resume(returning: nil)
                }
            }

            healthStore.execute(query)
        }
    }
```

**Step 4: Add refreshData method**

Add after `fetchStepGoal()` method:

```swift
    /// Refreshes all step data from HealthKit.
    /// Updates currentSteps and dailyGoal on the main actor.
    /// Logs errors but never crashes.
    func refreshData() async {
        guard isHealthKitAvailable() else {
            print("[HealthKitManager] HealthKit not available, skipping refresh")
            return
        }

        do {
            // Check authorization status
            let stepCountType = HKQuantityType(.stepCount)
            let status = healthStore.authorizationStatus(for: stepCountType)

            guard status == .sharingAuthorized else {
                print("[HealthKitManager] Not authorized to read step data")
                return
            }

            // Fetch data concurrently
            async let steps = fetchTodayStepCount()
            async let goal = fetchStepGoal()

            // Update properties on main actor
            await MainActor.run {
                self.currentSteps = await steps
                self.dailyGoal = await goal
                print("[HealthKitManager] Data refreshed - Steps: \(self.currentSteps), Goal: \(String(describing: self.dailyGoal))")
            }
        }
    }
```

**Step 5: Verify project compiles**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 6: Commit**

```bash
git add "StepHype Watch App/Shared/Services/HealthKitManager.swift"
git commit -m "$(cat <<'EOF'
feat: add step data fetching to HealthKitManager

- Add currentSteps, dailyGoal, and progressPercentage properties
- Add fetchTodayStepCount using HKStatisticsQuery
- Add fetchStepGoal using HKActivitySummaryQuery
- Add refreshData for concurrent data updates

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
EOF
)"
```

---

## Task 3: Add Background Delivery to HealthKitManager

**Files:**
- Modify: `StepHype Watch App/Shared/Services/HealthKitManager.swift`

**Step 1: Add observer query property**

Add after the `healthStore` property:

```swift
    /// Stored observer query to prevent deallocation
    private var observerQuery: HKObserverQuery?
```

**Step 2: Add enableBackgroundDelivery method**

Add after `refreshData()` method:

```swift
    // MARK: - Background Delivery

    /// Enables background delivery for step count updates.
    /// Sets up an observer query that triggers refreshData when steps change.
    func enableBackgroundDelivery() async {
        guard isHealthKitAvailable() else {
            print("[HealthKitManager] HealthKit not available, skipping background delivery")
            return
        }

        let stepCountType = HKQuantityType(.stepCount)

        do {
            // Enable background delivery with immediate frequency
            try await healthStore.enableBackgroundDelivery(for: stepCountType, frequency: .immediate)
            print("[HealthKitManager] Background delivery enabled for step count")

            // Set up observer query
            setupObserverQuery(for: stepCountType)
        } catch {
            print("[HealthKitManager] Failed to enable background delivery: \(error.localizedDescription)")
        }
    }
```

**Step 3: Add setupObserverQuery method**

Add after `enableBackgroundDelivery()` method:

```swift
    /// Sets up an HKObserverQuery for the given quantity type.
    /// The query triggers refreshData when data changes.
    /// - Parameter quantityType: The HKQuantityType to observe
    private func setupObserverQuery(for quantityType: HKQuantityType) {
        // Create observer query
        let query = HKObserverQuery(quantityType: quantityType, predicate: nil) { [weak self] _, completionHandler, error in
            if let error = error {
                print("[HealthKitManager] Observer query error: \(error.localizedDescription)")
                completionHandler()
                return
            }

            print("[HealthKitManager] Step count changed, refreshing data")

            // Refresh data on a background task
            Task { [weak self] in
                await self?.refreshData()
                completionHandler()
            }
        }

        // Store query reference to prevent deallocation
        self.observerQuery = query

        // Execute the query
        healthStore.execute(query)
        print("[HealthKitManager] Observer query set up for \(quantityType.identifier)")
    }
```

**Step 4: Verify project compiles**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 5: Commit**

```bash
git add "StepHype Watch App/Shared/Services/HealthKitManager.swift"
git commit -m "$(cat <<'EOF'
feat: add background delivery support to HealthKitManager

- Add enableBackgroundDelivery for step count updates
- Add setupObserverQuery with proper lifecycle management
- Store query reference to prevent deallocation

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
EOF
)"
```

---

## Task 4: Update StepHypeApp with HealthKitManager Integration

**Files:**
- Modify: `StepHype Watch App/StepHypeApp.swift`

**Step 1: Update StepHypeApp with HealthKitManager integration**

Replace entire file content:

```swift
//
//  StepHypeApp.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import SwiftUI

@main
struct StepHype_Watch_AppApp: App {
    @State private var healthKitManager = HealthKitManager()

    var body: some Scene {
        WindowGroup {
            ContentView(healthKitManager: healthKitManager)
                .task {
                    await initializeHealthKit()
                }
        }
    }

    private func initializeHealthKit() async {
        do {
            try await healthKitManager.requestAuthorization()
            await healthKitManager.enableBackgroundDelivery()
            await healthKitManager.refreshData()
        } catch {
            print("[StepHypeApp] HealthKit initialization failed: \(error.localizedDescription)")
        }
    }
}
```

**Step 2: Verify project compiles**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED (may have warning about ContentView parameter)

**Step 3: Commit**

```bash
git add "StepHype Watch App/StepHypeApp.swift"
git commit -m "$(cat <<'EOF'
feat: integrate HealthKitManager with StepHypeApp

- Create shared HealthKitManager instance
- Initialize HealthKit on app launch
- Enable background delivery after authorization
- Pass manager to ContentView

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
EOF
)"
```

---

## Task 5: Update ContentView to Display Step Data

**Files:**
- Modify: `StepHype Watch App/ContentView.swift`

**Step 1: Update ContentView with step data display**

Replace entire file content:

```swift
//
//  ContentView.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import SwiftUI

struct ContentView: View {
    @Bindable var healthKitManager: HealthKitManager

    var body: some View {
        VStack(spacing: 8) {
            headerView
            stepCountView
            if let goal = healthKitManager.dailyGoal {
                goalView(goal: goal)
            }
            progressView
        }
        .padding()
    }
}

// MARK: - Sub-views

private extension ContentView {
    var headerView: some View {
        Text("StepHype")
            .font(.title2)
            .fontWeight(.bold)
    }

    var stepCountView: some View {
        VStack(spacing: 2) {
            Text("\(healthKitManager.currentSteps)")
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
            Text("steps today")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    func goalView(goal: Int) -> some View {
        Text("Goal: \(goal.formatted())")
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    var progressView: some View {
        ProgressView(value: healthKitManager.progressPercentage)
            .progressViewStyle(.linear)
            .padding(.top, 4)
    }
}

#Preview {
    ContentView(healthKitManager: HealthKitManager())
}
```

**Step 2: Verify project compiles**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add "StepHype Watch App/ContentView.swift"
git commit -m "$(cat <<'EOF'
feat: update ContentView to display step data

- Display StepHype branding
- Show current step count with animated transitions
- Display daily goal when available
- Show progress bar for goal completion

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
EOF
)"
```

---

## Task 6: Reorganize Files Per CLAUDE.md Structure

**Files:**
- Move: `StepHype Watch App/StepHypeApp.swift` → `StepHype Watch App/App/StepHypeApp.swift`
- Move: `StepHype Watch App/ContentView.swift` → `StepHype Watch App/Features/Dashboard/ContentView.swift`

**Step 1: Move StepHypeApp.swift to App folder**

```bash
mv "StepHype Watch App/StepHypeApp.swift" "StepHype Watch App/App/StepHypeApp.swift"
```

**Step 2: Create Dashboard feature folder and move ContentView**

```bash
mkdir -p "StepHype Watch App/Features/Dashboard"
mv "StepHype Watch App/ContentView.swift" "StepHype Watch App/Features/Dashboard/ContentView.swift"
```

**Step 3: Verify project compiles**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 4: Commit**

```bash
git add "StepHype Watch App/App/StepHypeApp.swift" "StepHype Watch App/Features/Dashboard/ContentView.swift"
git add -u
git commit -m "$(cat <<'EOF'
refactor: reorganize files per CLAUDE.md structure

- Move StepHypeApp.swift to App/ folder
- Move ContentView.swift to Features/Dashboard/ folder

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
EOF
)"
```

---

## Task 7: Final Verification

**Step 1: Clean build and verify**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' clean build 2>&1 | tail -30`

Expected: BUILD SUCCEEDED with no errors

**Step 2: Verify file structure**

Run: `find "StepHype Watch App" -type f -name "*.swift" | sort`

Expected output:
```
StepHype Watch App/App/StepHypeApp.swift
StepHype Watch App/Features/Dashboard/ContentView.swift
StepHype Watch App/Shared/Services/HealthKitManager.swift
```

**Step 3: Final commit (if any changes)**

```bash
git status
# If clean, no additional commit needed
```

---

## Summary

After completing this plan, StepHype will have:

1. Info.plist with HealthKit usage description
2. HealthKitManager with:
   - Step data fetching (currentSteps, dailyGoal, progressPercentage)
   - Background delivery support
   - Observer query for real-time updates
3. StepHypeApp with HealthKit initialization
4. ContentView displaying step data
5. Proper file organization per CLAUDE.md
