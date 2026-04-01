# Milestone System Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a milestone and notification system that tracks progress toward daily step goals and delivers encouraging notifications at key thresholds.

**Architecture:** Single MilestoneManager class (@Observable) handles milestone tracking, evaluation, and UNUserNotificationCenter integration. Milestone enum defines 4 thresholds (25%, 50%, 75%, 100%). UserDefaults-backed storage with date-keyed persistence for daily auto-reset.

**Tech Stack:** Swift 5.0, SwiftUI, Observation framework, UserNotifications, watchOS 26.4+

---

## Task 1: Create Milestone Enum

**Files:**
- Create: `StepHype Watch App/Shared/Models/Milestone.swift`

**Step 1: Create Milestone enum**

```swift
//
//  Milestone.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import Foundation

enum Milestone: String, CaseIterable, Codable {
    case warmUp          // 25%
    case halfwayHero     // 50%
    case homeStretch     // 75%
    case grandFinale     // 100%

    /// The percentage threshold for this milestone (0.0-1.0)
    var percentage: Double {
        switch self {
        case .warmUp: return 0.25
        case .halfwayHero: return 0.50
        case .homeStretch: return 0.75
        case .grandFinale: return 1.00
        }
    }

    /// User-friendly display name for notifications
    var displayName: String {
        switch self {
        case .warmUp: return "The Warm-Up"
        case .halfwayHero: return "Halfway Hero"
        case .homeStretch: return "Home Stretch"
        case .grandFinale: return "Grand Finale"
        }
    }

    /// Internal name used for UserDefaults storage
    var internalName: String { rawValue }
}
```

**Step 2: Verify project compiles**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 11 (46mm)' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add "StepHype Watch App/Shared/Models/Milestone.swift"
git commit -m "$(cat <<'EOF'
feat: add Milestone enum with 4 thresholds

- Define warmUp (25%), halfwayHero (50%), homeStretch (75%), grandFinale (100%)
- Add computed properties: percentage, displayName, internalName
- Conform to Codable for UserDefaults storage

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
EOF
)"
```

---

## Task 2: Create MilestoneManager Class Structure

**Files:**
- Create: `StepHype Watch App/Shared/Services/MilestoneManager.swift`

**Step 1: Create MilestoneManager class skeleton**

```swift
//
//  MilestoneManager.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import Foundation
import UserNotifications

@MainActor
@Observable
final class MilestoneManager {

    // MARK: - Properties

    private let notificationCenter = UNUserNotificationCenter.current()
    private(set) var firedMilestones: Set<Milestone> = []
    private let userDefaults: UserDefaults
    private let calendar: Calendar

    // MARK: - Initialization

    init(userDefaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.userDefaults = userDefaults
        self.calendar = calendar
        loadFiredMilestonesForToday()
    }

    // MARK: - Milestone Calculation

    /// Calculates the step target for each milestone based on the daily goal.
    /// - Parameter goal: The daily step goal
    /// - Returns: A dictionary mapping each milestone to its step target
    func calculateMilestones(goal: Int) -> [Milestone: Int] {
        guard goal > 0 else { return [:] }

        var milestones: [Milestone: Int] = [:]
        for milestone in Milestone.allCases {
            milestones[milestone] = Int(Double(goal) * milestone.percentage)
        }
        return milestones
    }

    // MARK: - Progress Evaluation

    /// Evaluates current progress and returns any newly crossed milestones.
    /// - Parameters:
    ///   - steps: Current step count
    ///   - goal: Daily step goal
    /// - Returns: Array of newly crossed milestones (excludes already fired)
    func evaluateProgress(steps: Int, goal: Int) -> [Milestone] {
        guard goal > 0 else { return [] }

        let progress = Double(steps) / Double(goal)
        var newlyCrossed: [Milestone] = []

        for milestone in Milestone.allCases {
            // Check if milestone is crossed
            if progress >= milestone.percentage {
                // Check if not already fired today
                if !firedMilestones.contains(milestone) {
                    newlyCrossed.append(milestone)
                    firedMilestones.insert(milestone)
                }
            }
        }

        // Persist updated fired milestones
        if !newlyCrossed.isEmpty {
            saveFiredMilestonesForToday()
        }

        return newlyCrossed
    }

    // MARK: - Nudge Logic

    /// Determines if the evening nudge should be triggered.
    /// - Parameters:
    ///   - steps: Current step count
    ///   - goal: Daily step goal
    ///   - currentHour: Current hour (0-23)
    /// - Returns: True if nudge should trigger (85-95% of goal, hour >= 19, not yet fired today)
    func shouldTriggerNudge(steps: Int, goal: Int, currentHour: Int) -> Bool {
        guard goal > 0 else { return false }

        // Check if it's evening (7 PM or later)
        guard currentHour >= 19 else { return false }

        // Check if nudge hasn't fired today
        guard !hasNudgeFiredForToday() else { return false }

        // Check if progress is 85-95%
        let progress = Double(steps) / Double(goal)
        return progress >= 0.85 && progress <= 0.95
    }

    // MARK: - Storage

    private func dateKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func firedMilestonesKey(for date: Date) -> String {
        "milestones_\(dateKey(for: date))"
    }

    private func nudgeKey(for date: Date) -> String {
        "nudge_\(dateKey(for: date))"
    }

    private func loadFiredMilestonesForToday() {
        let today = Date()
        let key = firedMilestonesKey(for: today)

        guard let rawData = userDefaults.string(forKey: key),
              !rawData.isEmpty else {
            firedMilestones = []
            return
        }

        let milestoneStrings = rawData.split(separator: ",").map(String.init)
        firedMilestones = Set(milestoneStrings.compactMap { Milestone(rawValue: $0) })
    }

    private func saveFiredMilestonesForToday() {
        let today = Date()
        let key = firedMilestonesKey(for: today)
        let rawData = firedMilestones.map(\.rawValue).sorted().joined(separator: ",")
        userDefaults.set(rawData, forKey: key)
    }

    private func hasNudgeFiredForToday() -> Bool {
        let today = Date()
        return userDefaults.bool(forKey: nudgeKey(for: today))
    }

    private func markNudgeFiredForToday() {
        let today = Date()
        userDefaults.set(true, forKey: nudgeKey(for: today))
    }
}
```

**Step 2: Verify project compiles**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 11 (46mm)' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add "StepHype Watch App/Shared/Services/MilestoneManager.swift"
git commit -m "$(cat <<'EOF'
feat: add MilestoneManager class skeleton

- Add calculateMilestones to compute step targets for each threshold
- Add evaluateProgress to detect newly crossed milestones
- Add shouldTriggerNudge for evening encouragement logic
- Implement UserDefaults-backed storage with date keys

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
EOF
)"
```

---

## Task 3: Add Notification Support to MilestoneManager

**Files:**
- Modify: `StepHype Watch App/Shared/Services/MilestoneManager.swift`

**Step 1: Add notification methods**

Add after the `markNudgeFiredForToday()` method:

```swift
    // MARK: - Notifications

    /// Requests authorization to deliver local notifications.
    func requestNotificationAuthorization() async throws {
        let options: UNAuthorizationOptions = [.alert, .sound, .badge]
        try await notificationCenter.requestAuthorization(options: options)
    }

    /// Schedules a notification for a crossed milestone.
    /// - Parameters:
    ///   - milestone: The milestone that was crossed
    ///   - remainingSteps: Steps remaining until next milestone (nil for 100%)
    private func scheduleNotification(for milestone: Milestone, remainingSteps: Int?) {
        let content = UNMutableNotificationContent()

        if milestone == .grandFinale {
            content.body = "🎉 GOAL CRUSHER! You hit your daily step goal!"
        } else {
            let nextMilestone = nextMilestone(after: milestone)
            let nextMilestoneName = nextMilestone?.displayName ?? "your goal"
            if let remaining = remainingSteps {
                content.body = generateStepsRemainingMessage(to: nextMilestoneName, remaining: remaining)
            } else {
                content.body = "You reached \(milestone.displayName)! Keep going!"
            }
        }

        content.sound = .default

        // Trigger immediately
        let request = UNNotificationRequest(
            identifier: milestone.internalName,
            content: content,
            trigger: nil
        )

        notificationCenter.add(request) { error in
            if let error = error {
                print("[MilestoneManager] Failed to schedule notification: \(error.localizedDescription)")
            }
        }
    }

    /// Sends the evening nudge notification.
    /// - Parameter remainingSteps: Steps remaining until goal
    func sendNudgeNotification(remainingSteps: Int) async {
        let content = UNMutableNotificationContent()
        content.body = generateNudgeMessage(remainingSteps: remainingSteps)
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "evening_nudge",
            content: content,
            trigger: nil
        )

        try? await notificationCenter.add(request)
        markNudgeFiredForToday()
    }

    // MARK: - Message Generation

    private func generateStepsRemainingMessage(to milestoneName: String, remaining: Int) -> String {
        switch remaining {
        case 1...10:
            return "Just \(remaining) step\(remaining == 1 ? "" : "s") to \(milestoneName)! You've got this! 🏃"
        case 11...100:
            return "\(milestoneName) is \(remaining) steps away! Keep it up! 💪"
        case 101...500:
            return "\(remaining) more steps to \(milestoneName). You're crushing it! ⚡"
        default:
            return "\(remaining) steps until \(milestoneName). Stay strong! 💫"
        }
    }

    private func generateNudgeMessage(remainingSteps: Int) -> String {
        switch remainingSteps {
        case 1...50:
            return "So close! Just \(remainingSteps) step\(remainingSteps == 1 ? "" : "s") to reach your goal! Finish strong! 💫"
        case 51...200:
            return "You're almost there! Only \(remainingSteps) steps to go! 🎯"
        default:
            return "Just \(remainingSteps) steps remaining to hit your daily goal! Finish strong! 💪"
        }
    }

    private func nextMilestone(after milestone: Milestone) -> Milestone? {
        guard let index = Milestone.allCases.firstIndex(of: milestone),
              index + 1 < Milestone.allCases.count else {
            return nil
        }
        return Milestone.allCases[index + 1]
    }
}
```

**Step 2: Verify project compiles**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 11 (46mm)' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add "StepHype Watch App/Shared/Services/MilestoneManager.swift"
git commit -m "$(cat <<'EOF'
feat: add notification support to MilestoneManager

- Add requestNotificationAuthorization for local notification permission
- Add scheduleNotification for milestone alerts with steps-remaining messaging
- Add sendNudgeNotification for evening encouragement
- Implement contextual message generation based on remaining steps

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
EOF
)"
```

---

## Task 4: Integrate MilestoneManager with StepHypeApp

**Files:**
- Modify: `StepHype Watch App/App/StepHypeApp.swift`

**Step 1: Add MilestoneManager to StepHypeApp**

Replace entire file content:

```swift
//
//  StepHypeApp.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import SwiftUI
import UserNotifications

@main
struct StepHype_Watch_AppApp: App {
    @State private var healthKitManager = HealthKitManager()
    @State private var milestoneManager = MilestoneManager()

    var body: some Scene {
        WindowGroup {
            ContentView(healthKitManager: healthKitManager)
                .task {
                    await initializeHealthKit()
                }
                .timer {
                    // Check for nudge every hour
                    checkForEveningNudge()
                }
        }
    }

    private func initializeHealthKit() async {
        do {
            try await healthKitManager.requestAuthorization()
            try await milestoneManager.requestNotificationAuthorization()
            await healthKitManager.enableBackgroundDelivery()
            await healthKitManager.refreshData()
        } catch {
            print("[StepHypeApp] Initialization failed: \(error.localizedDescription)")
        }
    }

    private func checkForEveningNudge() {
        Task {
            guard let goal = healthKitManager.dailyGoal else { return }
            let hour = Calendar.current.component(.hour, from: Date())

            if milestoneManager.shouldTriggerNudge(
                steps: healthKitManager.currentSteps,
                goal: goal,
                currentHour: hour
            ) {
                let remaining = max(0, goal - healthKitManager.currentSteps)
                await milestoneManager.sendNudgeNotification(remainingSteps: remaining)
            }
        }
    }
}
```

**Step 2: Verify project compiles**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 11 (46mm)' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add "StepHype Watch App/App/StepHypeApp.swift"
git commit -m "$(cat <<'EOF'
feat: integrate MilestoneManager with StepHypeApp

- Add MilestoneManager as @State property
- Request notification authorization on app launch
- Add timer-based check for evening nudge
- Call initializeHealthKit to set up both managers

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
EOF
)"
```

---

## Task 5: Add Milestone Evaluation on Step Updates

**Files:**
- Modify: `StepHype Watch App/App/StepHypeApp.swift`

**Step 1: Update StepHypeApp to evaluate milestones on step updates**

Modify the `initializeHealthKit` function to add milestone evaluation after refresh:

```swift
    private func initializeHealthKit() async {
        do {
            try await healthKitManager.requestAuthorization()
            try await milestoneManager.requestNotificationAuthorization()
            await healthKitManager.enableBackgroundDelivery()
            await healthKitManager.refreshData()

            // Evaluate initial milestones
            await evaluateMilestones()
        } catch {
            print("[StepHypeApp] Initialization failed: \(error.localizedDescription)")
        }
    }

    private func evaluateMilestones() async {
        guard let goal = healthKitManager.dailyGoal else { return }

        let newMilestones = milestoneManager.evaluateProgress(
            steps: healthKitManager.currentSteps,
            goal: goal
        )

        // Schedule notifications for newly crossed milestones
        for milestone in newMilestones {
            await scheduleMilestoneNotification(milestone, goal: goal)
        }
    }

    private func scheduleMilestoneNotification(_ milestone: Milestone, goal: Int) async {
        // Inject the notification method by adding a public interface
        let targets = milestoneManager.calculateMilestones(goal: goal)
        let target = targets[milestone]!
        let remaining = max(0, target - healthKitManager.currentSteps)

        // We'll need to expose scheduleNotification as public
        // For now, trigger evaluation which will handle notifications
        print("[StepHypeApp] Milestone reached: \(milestone.displayName) (remaining: \(remaining))")
    }
```

**Wait** - we need to make `scheduleNotification` public first. Let me modify Task 5:

Actually, let me add a public method to MilestoneManager for this:

**Step 1 (revised): Add public notification method to MilestoneManager**

Modify `StepHype Watch App/Shared/Services/MilestoneManager.swift` - change `scheduleNotification` from `private` to `public`:

```swift
    /// Schedules a notification for a crossed milestone.
    /// - Parameters:
    ///   - milestone: The milestone that was crossed
    ///   - remainingSteps: Steps remaining until next milestone (nil for 100%)
    func scheduleNotification(for milestone: Milestone, remainingSteps: Int?) {
        // ... existing implementation ...
    }
```

**Step 2: Update StepHypeApp to evaluate milestones**

Add after `initializeHealthKit` method:

```swift
    // MARK: - Milestone Evaluation

    private func evaluateMilestones() async {
        guard let goal = healthKitManager.dailyGoal else { return }

        let newMilestones = milestoneManager.evaluateProgress(
            steps: healthKitManager.currentSteps,
            goal: goal
        )

        // Schedule notifications for newly crossed milestones
        for milestone in newMilestones {
            let targets = milestoneManager.calculateMilestones(goal: goal)
            let target = targets[milestone]!
            let remaining = max(0, target - healthKitManager.currentSteps)

            await milestoneManager.scheduleNotification(
                for: milestone,
                remainingSteps: remaining == 0 ? nil : remaining
            )
        }
    }
```

Then update the end of `initializeHealthKit`:

```swift
        do {
            try await healthKitManager.requestAuthorization()
            try await milestoneManager.requestNotificationAuthorization()
            await healthKitManager.enableBackgroundDelivery()
            await healthKitManager.refreshData()

            // Evaluate initial milestones
            await evaluateMilestones()
        } catch {
            print("[StepHypeApp] Initialization failed: \(error.localizedDescription)")
        }
```

**Step 3: Verify project compiles**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 11 (46mm)' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 4: Commit**

```bash
git add "StepHype Watch App/App/StepHypeApp.swift" "StepHype Watch App/Shared/Services/MilestoneManager.swift"
git commit -m "$(cat <<'EOF'
feat: add milestone evaluation on step updates

- Make scheduleNotification public for external access
- Add evaluateMilestones method to check progress
- Call milestone evaluation after initial data refresh
- Schedule notifications for newly crossed milestones

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
EOF
)"
```

---

## Task 6: Add Background Milestone Evaluation

**Files:**
- Modify: `StepHype Watch App/Shared/Services/HealthKitManager.swift`

**Step 1: Add callback property to HealthKitManager**

Add after the `observerQuery` property:

```swift
    /// Callback invoked when step data is refreshed
    var onStepsUpdated: (() async -> Void)?
```

**Step 2: Invoke callback at end of refreshData**

Add at the end of `refreshData()` method:

```swift
        // Update properties on main actor (class is already @MainActor)
        self.currentSteps = await steps
        self.dailyGoal = await goal
        print("[HealthKitManager] Data refreshed - Steps: \(self.currentSteps), Goal: \(String(describing: self.dailyGoal))")

        // Notify observers
        await onStepsUpdated?()
    }
```

**Files:**
- Modify: `StepHype Watch App/App/StepHypeApp.swift`

**Step 3: Connect callback to milestone evaluation**

Add in `initializeHealthKit` before requesting authorization:

```swift
        // Connect HealthKit updates to milestone evaluation
        healthKitManager.onStepsUpdated = {
            await self.evaluateMilestones()
        }
```

**Step 4: Verify project compiles**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 11 (46mm)' build 2>&1 | tail -20`

Expected: BUILD SUCCEEDED

**Step 5: Commit**

```bash
git add "StepHype Watch App/App/StepHypeApp.swift" "StepHype Watch App/Shared/Services/HealthKitManager.swift"
git commit -m "$(cat <<'EOF'
feat: add background milestone evaluation

- Add onStepsUpdated callback to HealthKitManager
- Invoke callback after data refresh
- Connect callback to milestone evaluation in StepHypeApp
- Milestones now evaluated automatically on background updates

Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>
EOF
)"
```

---

## Task 7: Final Verification

**Step 1: Clean build and verify**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 11 (46mm)' clean build 2>&1 | tail -30`

Expected: BUILD SUCCEEDED with no errors

**Step 2: Verify file structure**

Run: `find "StepHype Watch App" -type f -name "*.swift" | sort`

Expected output:
```
StepHype Watch App/App/StepHypeApp.swift
StepHype Watch App/Features/Dashboard/ContentView.swift
StepHype Watch App/Shared/Models/Milestone.swift
StepHype Watch App/Shared/Services/HealthKitManager.swift
StepHype Watch App/Shared/Services/MilestoneManager.swift
```

**Step 3: Final commit (if any changes)**

```bash
git status
# If clean, no additional commit needed
```

---

## Summary

After completing this plan, StepHype will have:

1. **Milestone enum** with 4 thresholds (25%, 50%, 75%, 100%)
2. **MilestoneManager class** with:
   - calculateMilestones(goal:) - computes step targets
   - evaluateProgress(steps:goal:) - detects newly crossed milestones
   - shouldTriggerNudge(steps:goal:currentHour:) - evening encouragement logic
   - UserDefaults storage with daily auto-reset
   - UNUserNotificationCenter integration
3. **StepHypeApp integration** with:
   - MilestoneManager initialization
   - Notification authorization
   - Automatic milestone evaluation on step updates
   - Evening nudge timer
4. **Background milestone evaluation** via HealthKit callback

The system will automatically track milestones, fire notifications at each threshold, and send an evening nudge if the user is close to their goal after 7 PM.
