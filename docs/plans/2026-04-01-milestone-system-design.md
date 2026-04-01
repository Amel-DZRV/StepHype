# Milestone System Design

**Date:** 2026-04-01
**Status:** Approved

## Overview

A milestone and notification system for StepHype that tracks user progress toward their daily step goal and delivers encouraging notifications at key thresholds (25%, 50%, 75%, 100%) and a late-evening nudge if they're close to their goal.

## Requirements

- Track 4 milestone thresholds: 25%, 50%, 75%, 100%
- Calculate step targets from daily goal
- Track which milestones have fired today (auto-reset at midnight)
- Deliver local notifications with steps-remaining messaging
- Evening nudge at 7 PM if user is at 85-95% of goal
- Use Observation framework (`@Observable`) for state management
- Integrate with existing HealthKitManager

## Architecture: Single MilestoneManager (Approach 1)

A single `MilestoneManager` class that handles milestone tracking, evaluation, and notification scheduling.

### Benefits

- Simpler, fewer files to manage
- Easier to test as a single unit
- Milestone logic co-located with notification logic
- Quick iteration on messaging and timing

### Trade-offs

- Larger class (could grow over time)
- Harder to reuse milestone logic without notifications

## Components

### Milestone Enum

Location: `StepHype Watch App/Shared/Models/Milestone.swift`

```swift
enum Milestone: String, CaseIterable, Codable {
    case warmUp          // 25%
    case halfwayHero     // 50%
    case homeStretch     // 75%
    case grandFinale     // 100%

    var percentage: Double {
        switch self {
        case .warmUp: return 0.25
        case .halfwayHero: return 0.50
        case .homeStretch: return 0.75
        case .grandFinale: return 1.00
        }
    }

    var displayName: String {
        switch self {
        case .warmUp: return "The Warm-Up"
        case .halfwayHero: return "Halfway Hero"
        case .homeStretch: return "Home Stretch"
        case .grandFinale: return "Grand Finale"
        }
    }

    var internalName: String { rawValue }
}
```

### MilestoneManager Class

Location: `StepHype Watch App/Shared/Services/MilestoneManager.swift`

```swift
@MainActor
@Observable
final class MilestoneManager {

    // MARK: - Properties

    private let notificationCenter = UNUserNotificationCenter.current()
    private(set) var firedMilestones: Set<Milestone> = []
    private let userDefaults: UserDefaults
    private let calendar: Calendar

    // MARK: - Initialization

    init(userDefaults: UserDefaults = .standard, calendar: Calendar = .current)

    // MARK: - Milestone Calculation

    func calculateMilestones(goal: Int) -> [Milestone: Int]
    // Returns step target for each milestone based on daily goal

    // MARK: - Progress Evaluation

    func evaluateProgress(steps: Int, goal: Int) -> [Milestone]
    // Returns NEWLY crossed milestones (excludes already fired)
    // Updates firedMilestones set and persists to UserDefaults

    // MARK: - Nudge Logic

    func shouldTriggerNudge(steps: Int, goal: Int, currentHour: Int) -> Bool
    // Returns true if: 85-95% of goal AND hour >= 19 AND nudge hasn't fired today

    // MARK: - Storage

    private func loadFiredMilestones(for date: Date) -> Set<Milestone>
    private func saveFiredMilestones(_ milestones: Set<Milestone>, for date: Date)
    private func hasNudgeFired(for date: Date) -> Bool
    private func markNudgeFired(for date: Date)
    private func dateKey(for date: Date) -> String // "YYYY-MM-DD" format

    // MARK: - Notifications

    func requestNotificationAuthorization() async throws
    private func scheduleNotification(for milestone: Milestone, remainingSteps: Int?)
    func sendNudgeNotification(remainingSteps: Int) async
}
```

### Key Design Decisions

- **`@MainActor`** - Ensures all operations happen on main thread (consistent with HealthKitManager)
- **`@Observable`** - Allows SwiftUI views to react to milestone changes
- **Dependency injection** - UserDefaults and Calendar injected for testing
- **Date-keyed storage** - Each day gets its own key ("2026-04-01"), so milestones reset automatically

## Data Flow & Integration

### HealthKitManager Integration

When `HealthKitManager.refreshData()` completes, trigger milestone evaluation:

```swift
// In StepHypeApp.swift:
@State private var milestoneManager = MilestoneManager()

func onStepDataUpdated() {
    Task {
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
            await milestoneManager.scheduleNotification(for: milestone, remainingSteps: remaining)
        }
    }
}
```

### Nudge Scheduling

Use a `Timer` to check hourly if nudge should trigger:

```swift
// In StepHypeApp.swift:
.timer {
    let hour = Calendar.current.component(.hour, from: Date())
    if milestoneManager.shouldTriggerNudge(
        steps: healthKitManager.currentSteps,
        goal: healthKitManager.dailyGoal ?? 0,
        currentHour: hour
    ) {
        let remaining = (healthKitManager.dailyGoal ?? 0) - healthKitManager.currentSteps
        await milestoneManager.sendNudgeNotification(remainingSteps: remaining)
    }
}
```

## UserDefaults Storage Schema

```
Keys:
- "milestones_2026-04-01" = "warmUp,halfwayHero"     // Fired milestones for date
- "nudge_2026-04-01" = true                        // Whether evening nudge fired

Format: Comma-separated milestone raw values (uses Milestone.rawValue)
Auto-reset: New date = new key = fresh start
```

## Notification Content

### Milestone Notifications (Steps-Remaining Format)

```swift
// At 25% (warmUp reached, heading toward 50%)
"Nice start! Just {X} steps to Halfway Hero! 🏃"

// At 50% (halfwayHero reached, heading toward 75%)
"You're crushing it! {X} more steps to the Home Stretch! 💪"

// At 75% (homeStretch reached, heading toward 100%)
"So close! Only {X} steps until Grand Finale! 🎯"

// At 100% (grandFinale reached)
"🎉 GOAL CRUSHER! You hit your daily step goal!"
```

### Evening Nudge Notification

```swift
// At 7 PM, if 85-95% of goal
"You're almost there! Just {X} steps to reach your goal! Finish strong! 💫"
```

## Error Handling & Edge Cases

| Edge Case | Handling |
|-----------|----------|
| No daily goal set | Return empty results from calculate/evaluate methods |
| Steps exceed goal (>100%) | Grand Finale fires at 100%, no additional milestones |
| App opens multiple times per day | Fired milestones persist, only NEW milestones returned |
| App crosses midnight | New date key = fresh firedMilestones set |
| Notification permissions denied | Graceful degradation: track milestones, no notifications |
| Background app refresh | Milestone evaluation triggered by HealthKit background delivery |

## File Organization

```
StepHype Watch App/
├── Shared/
│   ├── Models/
│   │   └── Milestone.swift           # Milestone enum
│   └── Services/
│       └── MilestoneManager.swift    # MilestoneManager class
└── Features/
    └── Dashboard/
        └── ContentView.swift         # (existing, will integrate MilestoneManager)
```

## Implementation Checklist

1. Create Milestone.swift - Define enum with 4 cases and computed properties
2. Create MilestoneManager.swift - Implement tracking, evaluation, and notification logic
3. Update StepHypeApp.swift - Add @State milestoneManager, request notification auth, integrate with HealthKitManager
4. Update ContentView.swift - Display fired milestones (optional visual feedback)
5. Test scenarios:
   - Milestone firing at each threshold
   - Duplicate prevention (re-crossing same milestone)
   - Nudge timing (7 PM + 85-95% progress)
   - Midnight reset (fresh milestones next day)

## Tech Stack

- Swift 5.0
- SwiftUI
- Observation framework (`@Observable`)
- HealthKit (integration)
- UserNotifications (local notifications)
- watchOS 26.4+
