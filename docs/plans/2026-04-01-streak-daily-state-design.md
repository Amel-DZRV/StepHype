# Streak Tracking & Daily State Coordinator Design

**Date:** 2026-04-01
**Status:** Approved

## Overview

Implement a streak tracking system and daily state coordinator to:
- Track consecutive days meeting step goals
- Detect streak breaks for humorous messaging
- Provide a single source of truth for UI state

## Architecture

```
┌─────────────────────────────────────────────────┐
│              DailyStateManager                   │
│  (Single source of truth for UI)                │
│                                                  │
│  ┌──────────────┐ ┌──────────────┐ ┌──────────┐│
│  │HealthKit     │ │Milestone     │ │Streak    ││
│  │Manager       │ │Manager       │ │Manager   ││
│  └──────────────┘ └──────────────┘ └──────────┘│
└─────────────────────────────────────────────────┘
         │
         ▼
    StepHypeApp (owns DailyStateManager)
         │
         ▼
    ContentView (reads from DailyStateManager)
```

## Components

### 1. StreakManager

**Location:** `Shared/Services/StreakManager.swift`

**UserDefaults Keys:**
- `streak_current` (Int) - Current consecutive days
- `streak_personal_best` (Int) - All-time highest streak
- `streak_last_goal_met` (Date?) - Last date goal was met
- `streak_last_evaluation` (Date?) - Last date evaluation ran

**Published Properties:**
- `currentStreak: Int`
- `personalBestStreak: Int`
- `isStreakBroken: Bool` - Reset after display
- `showMorningMessage: Bool` - Reset after display

**Methods:**
- `recordGoalMet()` - Sets `lastGoalMetDate` to today
- `evaluateDayEnd()` - Evaluates streak at day boundary
- `didMissYesterday() -> Bool` - For morning-after messages

**Streak Logic:**
1. If `lastGoalMetDate` == yesterday → increment streak, update personal best if exceeded
2. If `lastGoalMetDate` < yesterday → streak broken, reset to 0, set `isStreakBroken = true`
3. If `lastGoalMetDate` == today → no change (already recorded)

### 2. DailyStateManager

**Location:** `Shared/Services/DailyStateManager.swift`

**Responsibilities:**
- Own HealthKitManager, MilestoneManager, and StreakManager
- Detect day changes on app foreground/launch
- Expose unified state for UI consumption
- Coordinate midnight background evaluation

**Published Properties for UI:**
- `currentSteps: Int`
- `dailyGoal: Int?`
- `progressPercentage: Double`
- `nextMilestone: (name: String, stepsRemaining: Int)?`
- `currentStreak: Int`
- `personalBestStreak: Int`
- `showMorningMessage: Bool`
- `showStreakBrokenMessage: Bool`

**Methods:**
- `refresh()` - Pull fresh HealthKit data, re-evaluate everything
- `dismissMorningMessage()` - Reset morning message flag
- `dismissStreakBrokenMessage()` - Reset streak broken flag
- `evaluateDayEnd()` - Called by background task or day change detection

**Day Change Detection:**
- Store `lastActiveDate` in UserDefaults
- On `refresh()`, compare current date to `lastActiveDate`
- If different:
  1. Call `streakManager.evaluateDayEnd()`
  2. Reset `milestoneManager.firedMilestones` for new day
  3. Update `lastActiveDate`

### 3. Background Task (Midnight Evaluation)

**Task Identifier:** `com.fervordigital.StepHype.streak-evaluation`

**Implementation:**
1. Register `BGAppRefreshTask` in Info.plist
2. Schedule task to run around midnight
3. Task handler calls `DailyStateManager.evaluateDayEnd()`
4. Schedule notification if streak breaks
5. Reschedule next midnight task

**Required Setup:**
- Add `BGTaskSchedulerPermittedIdentifiers` to Info.plist
- Add `background-processing` capability
- Register task handler in app delegate methods

**Fallback:** Day-change detection on app launch if background task doesn't run.

## Messaging

### Streak Break Messages (Playful Sarcasm)
- "RIP streak of {n} days. We'll miss you. 💔"
- "Your {n}-day streak has left the chat. 👋"
- "Plot twist: streak of {n} days ended. But plot twist part 2: you can start a new one today! 🎬"
- "Streak of {n} days? Never heard of her. 💅"

### Morning Continuation Messages
- "Day {n}! Your streak lives on! 🔥"
- "{n} days strong! Let's keep it going! 💪"
- "Streak status: {n} days and counting! ⚡"

## Integration Changes

### StepHypeApp.swift
- Replace individual managers with single `DailyStateManager`
- Add background task registration
- Add task scheduler for midnight evaluation

### ContentView.swift
- Accept `DailyStateManager` instead of `HealthKitManager`
- Bind to unified properties
- Display streak info and messages

## File Structure

```
Shared/Services/
├── HealthKitManager.swift (existing)
├── MilestoneManager.swift (existing)
├── StreakManager.swift (new)
└── DailyStateManager.swift (new)
```

## Implementation Order

1. Create `StreakManager` with UserDefaults persistence
2. Create `DailyStateManager` coordinating all managers
3. Add background task support for midnight evaluation
4. Integrate into `StepHypeApp` and `ContentView`
5. Add streak display and messaging to UI
