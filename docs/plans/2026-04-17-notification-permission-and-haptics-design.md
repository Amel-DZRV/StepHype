# Notification Permission UI & Milestone Haptic Feedback

**Date:** 2026-04-17
**Status:** Approved

## Overview

Add user-facing UI for granting notification permissions and milestone-specific haptic feedback patterns to the StepHype watchOS app.

## Design Decisions

- **Approach:** Minimal — inline banner on Dashboard, haptic patterns on Milestone enum
- **No new screens** — fits naturally on the small watch display

## 1. Notification Permission Banner

A dismissible inline banner at the top of `ContentView`, above the logo.

### Behavior

- **Hidden by default** — only shows when `UNAuthorizationStatus` is `.notDetermined` or `.denied`
- **When `.notDetermined`:** Shows "Enable notifications to celebrate milestones" with an "Enable" button. Tapping triggers `MilestoneManager.requestNotificationAuthorization()`, then re-checks status.
- **When `.denied`:** Shows "Notifications disabled" with an "Open Settings" button that deep-links to Watch settings via `UIApplication.openSettingsURLString`.
- **Once `.authorized`:** Banner disappears permanently.

### New File

- `Shared/Components/NotificationPermissionBanner.swift`
  - Takes `onRequestPermission: () async -> Void` closure
  - Takes `notificationStatus: UNAuthorizationStatus` binding
  - Manages display logic based on authorization status

## 2. Haptic Feedback Patterns

Add a `hapticType` computed property to the `Milestone` enum:

| Milestone | Haptic Type | Rationale |
|---|---|---|
| warmUp (25%) | `.notification` | Gentle tap — first milestone |
| halfwayHero (50%) | `.directionUp` | Ascending feel — progress building |
| homeStretch (75%) | `.success` | Stronger confirmation |
| grandFinale (100%) | `.celebration` | Full celebration — goal reached |

### Delivery

- **In-app:** In `StepHypeApp.evaluateMilestones()`, play `WKInterfaceDevice.current().play(milestone.hapticType)` after scheduling the notification
- **Notification:** WatchOS handles notification haptics automatically

## 3. File Changes

### Modified Files

1. **`Milestone.swift`** — Add `hapticType: WKHapticType` computed property
2. **`ContentView.swift`** — Add `@State` for notification status, display `NotificationPermissionBanner` as first child in VStack, add `.task` to check settings on appear
3. **`StepHypeApp.swift`** — Add haptic playback in `evaluateMilestones()`, remove silent `requestNotificationAuthorization()` from `initializeHealthKit()`

### New Files

1. **`NotificationPermissionBanner.swift`** — Banner component in `Shared/Components/`

### Unchanged Files

- `MilestoneManager.swift`, `MessageManager.swift`, `GlowingLogoView.swift`, `GlowIntensity.swift`
