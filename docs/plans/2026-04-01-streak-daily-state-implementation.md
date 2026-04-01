# Streak Tracking & Daily State Coordinator Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Implement streak tracking for consecutive goal days and a daily state coordinator as single source of truth for UI.

**Architecture:** StreakManager persists streak data to UserDefaults and evaluates day boundaries. DailyStateManager owns HealthKitManager, MilestoneManager, and StreakManager, exposing unified state for UI. Background task evaluates streaks at midnight with app-launch fallback.

**Tech Stack:** Swift 5.0, SwiftUI, Observation framework, UserDefaults, BackgroundTasks framework

---

## Task 1: Create StreakManager Model

**Files:**
- Create: `StepHype Watch App/Shared/Services/StreakManager.swift`

**Step 1: Create StreakManager with UserDefaults persistence**

```swift
//
//  StreakManager.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import Foundation

@MainActor
@Observable
final class StreakManager {

    // MARK: - UserDefaults Keys

    private enum UserDefaultsKey {
        static let currentStreak = "streak_current"
        static let personalBestStreak = "streak_personal_best"
        static let lastGoalMetDate = "streak_last_goal_met"
        static let lastEvaluationDate = "streak_last_evaluation"
    }

    // MARK: - Properties

    private let userDefaults: UserDefaults
    private let calendar: Calendar

    // MARK: - Published State

    private(set) var currentStreak: Int = 0
    private(set) var personalBestStreak: Int = 0
    private(set) var isStreakBroken: Bool = false
    private(set) var showMorningMessage: Bool = false

    private var lastGoalMetDate: Date?
    private var lastEvaluationDate: Date?

    // MARK: - Initialization

    init(userDefaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.userDefaults = userDefaults
        self.calendar = calendar
        loadPersistedState()
    }

    // MARK: - State Persistence

    private func loadPersistedState() {
        currentStreak = userDefaults.integer(forKey: UserDefaultsKey.currentStreak)
        personalBestStreak = userDefaults.integer(forKey: UserDefaultsKey.personalBestStreak)
        lastGoalMetDate = userDefaults.object(forKey: UserDefaultsKey.lastGoalMetDate) as? Date
        lastEvaluationDate = userDefaults.object(forKey: UserDefaultsKey.lastEvaluationDate) as? Date
    }

    private func persistState() {
        userDefaults.set(currentStreak, forKey: UserDefaultsKey.currentStreak)
        userDefaults.set(personalBestStreak, forKey: UserDefaultsKey.personalBestStreak)
        userDefaults.set(lastGoalMetDate, forKey: UserDefaultsKey.lastGoalMetDate)
        userDefaults.set(lastEvaluationDate, forKey: UserDefaultsKey.lastEvaluationDate)
    }

    // MARK: - Goal Recording

    /// Records that the daily goal was met today.
    func recordGoalMet() {
        lastGoalMetDate = Date()
        persistState()
        print("[StreakManager] Goal met recorded for today")
    }

    // MARK: - Day End Evaluation

    /// Evaluates streak at day boundary. Should be called at midnight or on new day detection.
    func evaluateDayEnd() {
        let today = calendar.startOfDay(for: Date())

        // Skip if already evaluated today
        if let lastEval = lastEvaluationDate,
           calendar.isDate(lastEval, inSameDayAs: today) {
            print("[StreakManager] Already evaluated today, skipping")
            return
        }

        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!

        // Check if goal was met yesterday
        if let lastMet = lastGoalMetDate {
            let lastMetDay = calendar.startOfDay(for: lastMet)

            if calendar.isDate(lastMetDay, inSameDayAs: yesterday) {
                // Goal met yesterday - streak continues
                currentStreak += 1
                if currentStreak > personalBestStreak {
                    personalBestStreak = currentStreak
                }
                showMorningMessage = true
                print("[StreakManager] Streak continued! Now at \(currentStreak) days")
            } else if !calendar.isDate(lastMetDay, inSameDayAs: today) {
                // Goal not met yesterday and not today - streak broken
                if currentStreak > 0 {
                    isStreakBroken = true
                    print("[StreakManager] Streak broken at \(currentStreak) days")
                }
                currentStreak = 0
            }
            // If goal was met today, no change needed
        } else {
            // No previous goal met record
            currentStreak = 0
        }

        lastEvaluationDate = today
        persistState()
    }

    // MARK: - Message Dismissal

    func dismissMorningMessage() {
        showMorningMessage = false
    }

    func dismissStreakBrokenMessage() {
        isStreakBroken = false
    }

    // MARK: - Query Helpers

    /// Returns true if the user missed meeting their goal yesterday.
    func didMissYesterday() -> Bool {
        guard let lastMet = lastGoalMetDate else { return false }

        let today = calendar.startOfDay(for: Date())
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let lastMetDay = calendar.startOfDay(for: lastMet)

        // Missed yesterday if last met was before yesterday
        return !calendar.isDate(lastMetDay, inSameDayAs: yesterday) &&
               !calendar.isDate(lastMetDay, inSameDayAs: today)
    }
}
```

**Step 2: Build to verify no compilation errors**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build 2>&1 | tail -20`
Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add "StepHype Watch App/Shared/Services/StreakManager.swift"
git commit -m "feat: add StreakManager for tracking consecutive goal days

- Persist current streak and personal best to UserDefaults
- Evaluate streak at day boundaries
- Track last goal met date for streak calculation
- Support morning continuation and streak broken messages"
```

---

## Task 2: Create DailyStateManager

**Files:**
- Create: `StepHype Watch App/Shared/Services/DailyStateManager.swift`

**Step 1: Create DailyStateManager coordinating all managers**

```swift
//
//  DailyStateManager.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import Foundation

@MainActor
@Observable
final class DailyStateManager {

    // MARK: - UserDefaults Keys

    private enum UserDefaultsKey {
        static let lastActiveDate = "daily_state_last_active_date"
    }

    // MARK: - Managed Services

    private(set) var healthKitManager: HealthKitManager
    private(set) var milestoneManager: MilestoneManager
    private(set) var streakManager: StreakManager

    private let userDefaults: UserDefaults
    private let calendar: Calendar
    private var lastActiveDate: Date?

    // MARK: - UI State

    var currentSteps: Int { healthKitManager.currentSteps }
    var dailyGoal: Int? { healthKitManager.dailyGoal }
    var progressPercentage: Double { healthKitManager.progressPercentage }

    var currentStreak: Int { streakManager.currentStreak }
    var personalBestStreak: Int { streakManager.personalBestStreak }

    var showMorningMessage: Bool { streakManager.showMorningMessage }
    var showStreakBrokenMessage: Bool { streakManager.isStreakBroken }

    var nextMilestone: (name: String, stepsRemaining: Int)? {
        guard let goal = dailyGoal, goal > 0 else { return nil }

        let milestones = milestoneManager.calculateMilestones(goal: goal)
        let progress = progressPercentage

        for milestone in Milestone.allCases {
            if let target = milestones[milestone], progress < milestone.percentage {
                let remaining = max(0, target - currentSteps)
                return (milestone.displayName, remaining)
            }
        }

        return nil
    }

    // MARK: - Initialization

    init(
        userDefaults: UserDefaults = .standard,
        calendar: Calendar = .current
    ) {
        self.userDefaults = userDefaults
        self.calendar = calendar
        self.lastActiveDate = userDefaults.object(forKey: UserDefaultsKey.lastActiveDate) as? Date

        // Initialize managers
        self.healthKitManager = HealthKitManager()
        self.milestoneManager = MilestoneManager(userDefaults: userDefaults, calendar: calendar)
        self.streakManager = StreakManager(userDefaults: userDefaults, calendar: calendar)

        // Connect HealthKit updates to our refresh flow
        healthKitManager.onStepsUpdated = { [weak self] in
            await self?.handleStepsUpdated()
        }
    }

    // MARK: - Public API

    /// Requests all necessary authorizations.
    func requestAuthorization() async throws {
        try await healthKitManager.requestAuthorization()
        try await milestoneManager.requestNotificationAuthorization()
    }

    /// Enables background delivery for step updates.
    func enableBackgroundDelivery() async {
        await healthKitManager.enableBackgroundDelivery()
    }

    /// Refreshes all data and evaluates state.
    func refresh() async {
        // Check for day change before refreshing
        checkForDayChange()

        // Refresh HealthKit data
        await healthKitManager.refreshData()

        // Update last active date
        lastActiveDate = Date()
        userDefaults.set(lastActiveDate, forKey: UserDefaultsKey.lastActiveDate)
    }

    /// Dismisses the morning continuation message.
    func dismissMorningMessage() {
        streakManager.dismissMorningMessage()
    }

    /// Dismisses the streak broken message.
    func dismissStreakBrokenMessage() {
        streakManager.dismissStreakBrokenMessage()
    }

    /// Called by background task at midnight to evaluate streak.
    func evaluateDayEnd() {
        streakManager.evaluateDayEnd()
    }

    // MARK: - Private Helpers

    private func checkForDayChange() {
        guard let lastActive = lastActiveDate else { return }

        let today = calendar.startOfDay(for: Date())
        let lastActiveDay = calendar.startOfDay(for: lastActive)

        if !calendar.isDate(lastActiveDay, inSameDayAs: today) {
            print("[DailyStateManager] Day change detected, evaluating streak")
            streakManager.evaluateDayEnd()
        }
    }

    private func handleStepsUpdated() async {
        // Evaluate milestones
        guard let goal = dailyGoal else { return }

        let newMilestones = milestoneManager.evaluateProgress(
            steps: currentSteps,
            goal: goal
        )

        // Schedule notifications for newly crossed milestones
        for milestone in newMilestones {
            let targets = milestoneManager.calculateMilestones(goal: goal)
            let target = targets[milestone]!
            let remaining = max(0, target - currentSteps)

            await milestoneManager.scheduleNotification(
                for: milestone,
                remainingSteps: remaining == 0 ? nil : remaining
            )
        }

        // Check if goal was just met (100% milestone)
        if newMilestones.contains(.grandFinale) {
            streakManager.recordGoalMet()
        }
    }
}
```

**Step 2: Build to verify no compilation errors**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build 2>&1 | tail -20`
Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add "StepHype Watch App/Shared/Services/DailyStateManager.swift"
git commit -m "feat: add DailyStateManager as single source of truth

- Own HealthKitManager, MilestoneManager, StreakManager
- Detect day changes and trigger streak evaluation
- Expose unified state properties for UI
- Record goal met when grand finale milestone reached"
```

---

## Task 3: Integrate DailyStateManager into StepHypeApp

**Files:**
- Modify: `StepHype Watch App/App/StepHypeApp.swift`

**Step 1: Replace individual managers with DailyStateManager**

Replace the entire file with:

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
    @State private var dailyStateManager = DailyStateManager()

    var body: some Scene {
        WindowGroup {
            ContentView(dailyStateManager: dailyStateManager)
                .task {
                    await initializeApp()
                }
                .timer {
                    checkForEveningNudge()
                }
        }
    }

    private func initializeApp() async {
        do {
            try await dailyStateManager.requestAuthorization()
            await dailyStateManager.enableBackgroundDelivery()
            await dailyStateManager.refresh()
        } catch {
            print("[StepHypeApp] Initialization failed: \(error.localizedDescription)")
        }
    }

    private func checkForEveningNudge() {
        Task {
            guard let goal = dailyStateManager.dailyGoal else { return }
            let hour = Calendar.current.component(.hour, from: Date())

            if dailyStateManager.milestoneManager.shouldTriggerNudge(
                steps: dailyStateManager.currentSteps,
                goal: goal,
                currentHour: hour
            ) {
                let remaining = max(0, goal - dailyStateManager.currentSteps)
                await dailyStateManager.milestoneManager.sendNudgeNotification(remainingSteps: remaining)
            }
        }
    }
}
```

**Step 2: Build to verify no compilation errors**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build 2>&1 | tail -20`
Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add "StepHype Watch App/App/StepHypeApp.swift"
git commit -m "refactor: integrate DailyStateManager into StepHypeApp

- Replace individual managers with single DailyStateManager
- Simplify initialization flow
- Maintain evening nudge functionality"
```

---

## Task 4: Update ContentView to use DailyStateManager

**Files:**
- Modify: `StepHype Watch App/Features/Dashboard/ContentView.swift`

**Step 1: Update ContentView to accept DailyStateManager**

Replace the entire file with:

```swift
//
//  ContentView.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import SwiftUI

struct ContentView: View {
    @Bindable var dailyStateManager: DailyStateManager

    var body: some View {
        VStack(spacing: 8) {
            headerView
            stepCountView
            if let goal = dailyStateManager.dailyGoal {
                goalView(goal: goal)
            }
            progressView
            streakView
            if let next = dailyStateManager.nextMilestone {
                nextMilestoneView(name: next.name, remaining: next.stepsRemaining)
            }
        }
        .padding()
        .overlay {
            if dailyStateManager.showMorningMessage {
                morningMessageOverlay
            } else if dailyStateManager.showStreakBrokenMessage {
                streakBrokenOverlay
            }
        }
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
            Text("\(dailyStateManager.currentSteps)")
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
        ProgressView(value: dailyStateManager.progressPercentage)
            .progressViewStyle(.linear)
            .padding(.top, 4)
    }

    var streakView: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .foregroundStyle(.orange)
            Text("\(dailyStateManager.currentStreak) day streak")
                .font(.caption2)
            if dailyStateManager.personalBestStreak > dailyStateManager.currentStreak {
                Text("(Best: \(dailyStateManager.personalBestStreak))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 4)
    }

    func nextMilestoneView(name: String, remaining: Int) -> some View {
        Text("\(remaining.formatted()) steps to \(name)")
            .font(.caption2)
            .foregroundStyle(.secondary)
    }

    var morningMessageOverlay: some View {
        ZStack {
            Color.black.opacity(0.8)
                .ignoresSafeArea()
                .onTapGesture {
                    dailyStateManager.dismissMorningMessage()
                }

            VStack(spacing: 12) {
                Text("🔥")
                    .font(.system(size: 48))
                Text("Day \(dailyStateManager.currentStreak)!")
                    .font(.title2)
                    .fontWeight(.bold)
                Text("Your streak lives on!")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .transition(.opacity)
    }

    var streakBrokenOverlay: some View {
        ZStack {
            Color.black.opacity(0.8)
                .ignoresSafeArea()
                .onTapGesture {
                    dailyStateManager.dismissStreakBrokenMessage()
                }

            VStack(spacing: 12) {
                Text("💔")
                    .font(.system(size: 48))
                Text("Streak Ended")
                    .font(.title2)
                    .fontWeight(.bold)
                Text(generateStreakBreakMessage())
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .transition(.opacity)
    }

    func generateStreakBreakMessage() -> String {
        let previousStreak = max(1, dailyStateManager.currentStreak)
        let messages = [
            "RIP streak of \(previousStreak) days. We'll miss you. 💔",
            "Your \(previousStreak)-day streak has left the chat. 👋",
            "Plot twist: streak of \(previousStreak) days ended. But plot twist part 2: you can start a new one today! 🎬",
            "Streak of \(previousStreak) days? Never heard of her. 💅"
        ]
        return messages.randomElement() ?? messages[0]
    }
}

#Preview {
    ContentView(dailyStateManager: DailyStateManager())
}
```

**Step 2: Build to verify no compilation errors**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build 2>&1 | tail -20`
Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add "StepHype Watch App/Features/Dashboard/ContentView.swift"
git commit -m "feat: update ContentView to display streak info and messages

- Show current streak with flame icon
- Display next milestone progress
- Add morning continuation message overlay
- Add streak broken overlay with sarcastic messages"
```

---

## Task 5: Add Background Task Support for Midnight Evaluation

**Files:**
- Modify: `StepHype Watch App/App/StepHypeApp.swift`
- Modify: `StepHype Watch App/Info.plist` (via Xcode project settings)

**Step 1: Add BackgroundTasks framework and register task**

Replace `StepHypeApp.swift` with:

```swift
//
//  StepHypeApp.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import BackgroundTasks
import SwiftUI
import UserNotifications

@main
struct StepHype_Watch_AppApp: App {
    @State private var dailyStateManager = DailyStateManager()

    private let backgroundTaskIdentifier = "com.fervordigital.StepHype.streak-evaluation"

    var body: some Scene {
        WindowGroup {
            ContentView(dailyStateManager: dailyStateManager)
                .task {
                    await initializeApp()
                }
                .timer {
                    checkForEveningNudge()
                }
        }
    }

    private func initializeApp() async {
        // Register background task
        registerBackgroundTask()

        do {
            try await dailyStateManager.requestAuthorization()
            await dailyStateManager.enableBackgroundDelivery()
            await dailyStateManager.refresh()

            // Schedule next midnight evaluation
            scheduleMidnightEvaluation()
        } catch {
            print("[StepHypeApp] Initialization failed: \(error.localizedDescription)")
        }
    }

    private func checkForEveningNudge() {
        Task {
            guard let goal = dailyStateManager.dailyGoal else { return }
            let hour = Calendar.current.component(.hour, from: Date())

            if dailyStateManager.milestoneManager.shouldTriggerNudge(
                steps: dailyStateManager.currentSteps,
                goal: goal,
                currentHour: hour
            ) {
                let remaining = max(0, goal - dailyStateManager.currentSteps)
                await dailyStateManager.milestoneManager.sendNudgeNotification(remainingSteps: remaining)
            }
        }
    }

    // MARK: - Background Task

    private func registerBackgroundTask() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: backgroundTaskIdentifier,
            using: nil
        ) { task in
            self.handleBackgroundTask(task as! BGAppRefreshTask)
        }
    }

    private func handleBackgroundTask(_ task: BGAppRefreshTask) {
        // Schedule next evaluation before handling this one
        scheduleMidnightEvaluation()

        Task { @MainActor in
            // Evaluate streak for day end
            dailyStateManager.evaluateDayEnd()

            // If streak was broken, send notification
            if dailyStateManager.showStreakBrokenMessage {
                await sendStreakBrokenNotification()
            }

            task.setTaskCompleted(success: true)
        }
    }

    private func scheduleMidnightEvaluation() {
        let request = BGAppRefreshTaskRequest(identifier: backgroundTaskIdentifier)

        // Schedule for next midnight
        let calendar = Calendar.current
        let now = Date()
        var components = DateComponents()
        components.hour = 0
        components.minute = 5 // 5 minutes after midnight

        if let nextMidnight = calendar.nextDate(after: now, matching: components, matchingPolicy: .nextTime) {
            request.earliestBeginDate = nextMidnight
        }

        do {
            try BGTaskScheduler.shared.submit(request)
            print("[StepHypeApp] Scheduled midnight streak evaluation")
        } catch {
            print("[StepHypeApp] Failed to schedule background task: \(error.localizedDescription)")
        }
    }

    private func sendStreakBrokenNotification() async {
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.body = "Your streak ended yesterday. But today is a new chance! 💪"
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "streak_broken",
            content: content,
            trigger: nil
        )

        try? await center.add(request)
    }
}
```

**Step 2: Build to verify no compilation errors**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build 2>&1 | tail -20`
Expected: BUILD SUCCEEDED

**Step 3: Add Info.plist entries for background task**

Open Xcode and add to Info.plist:
- `BGTaskSchedulerPermittedIdentifiers`: `["com.fervordigital.StepHype.streak-evaluation"]`
- `UIBackgroundModes`: `["background-processing"]`

Or manually edit the plist:

```xml
<key>BGTaskSchedulerPermittedIdentifiers</key>
<array>
    <string>com.fervordigital.StepHype.streak-evaluation</string>
</array>
<key>UIBackgroundModes</key>
<array>
    <string>background-processing</string>
</array>
```

**Step 4: Build to verify no compilation errors**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build 2>&1 | tail -20`
Expected: BUILD SUCCEEDED

**Step 5: Commit**

```bash
git add "StepHype Watch App/App/StepHypeApp.swift"
git commit -m "feat: add background task for midnight streak evaluation

- Register BGAppRefreshTask for streak evaluation
- Schedule task to run shortly after midnight
- Send notification if streak was broken
- Fallback to app launch day-change detection"
```

---

## Task 6: Final Verification

**Step 1: Clean build**

Run: `xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' clean build 2>&1 | tail -30`
Expected: BUILD SUCCEEDED

**Step 2: Run in simulator and verify**

1. Open Xcode: `open StepHype.xcodeproj`
2. Select "Apple Watch Series 10 (46mm)" simulator
3. Run the app (Cmd+R)
4. Verify:
   - Step count displays
   - Streak shows "0 day streak" initially
   - Progress bar shows correctly

**Step 3: Final commit with all changes**

```bash
git add -A
git commit -m "feat: complete streak tracking and daily state system

- StreakManager tracks consecutive goal days
- DailyStateManager coordinates all managers as single source of truth
- ContentView displays streak and milestone progress
- Background task evaluates streaks at midnight
- Playful messaging for streak breaks and continuations"
```

---

## Summary

| Task | Description | Files |
|------|-------------|-------|
| 1 | Create StreakManager | `StreakManager.swift` (new) |
| 2 | Create DailyStateManager | `DailyStateManager.swift` (new) |
| 3 | Integrate into StepHypeApp | `StepHypeApp.swift` (modify) |
| 4 | Update ContentView | `ContentView.swift` (modify) |
| 5 | Add background task | `StepHypeApp.swift`, `Info.plist` |
| 6 | Final verification | Build and run |
