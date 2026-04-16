# Milestone Logo Glow Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add a dynamic glow effect to the StepHype logo that intensifies exponentially as the user reaches each daily milestone (25%, 50%, 75%, 100%).

**Architecture:** Create a new `GlowingLogoView` component that accepts the current milestone and renders the logo with a combined glow effect (radial gradient background + blurred shadow). Integrate with existing `ContentView` and `MilestoneManager`.

**Tech Stack:** SwiftUI, Observation framework, existing Milestone enum

---

### Task 1: Create GlowIntensity enum

**Files:**
- Create: `StepHype Watch App/Shared/Models/GlowIntensity.swift`

**Step 1: Create the GlowIntensity enum**

Create a new file with the enum that defines glow intensity levels for each milestone:

```swift
import SwiftUI

enum GlowIntensity {
    case none
    case subtle    // Warm-up (25%)
    case medium    // Halfway Hero (50%)
    case strong    // Home Stretch (75%)
    case maximum   // Grand Finale (100%)

    var opacity: Double {
        switch self {
        case .none: return 0.0
        case .subtle: return 0.2
        case .medium: return 0.45
        case .strong: return 0.75
        case .maximum: return 1.0
        }
    }

    var radius: CGFloat {
        switch self {
        case .none: return 0
        case .subtle: return 10
        case .medium: return 20
        case .strong: return 35
        case .maximum: return 50
        }
    }

    var startRadius: CGFloat {
        switch self {
        case .none: return 0
        case .subtle: return 20
        case .medium: return 30
        case .strong: return 40
        case .maximum: return 50
        }
    }

    var endRadius: CGFloat {
        switch self {
        case .none: return 0
        case .subtle: return 60
        case .medium: return 80
        case .strong: return 100
        case .maximum: return 120
        }
    }

    var backgroundSize: CGFloat {
        switch self {
        case .none: return 88
        case .subtle: return 100
        case .medium: return 120
        case .strong: return 150
        case .maximum: return 180
        }
    }
}
```

**Step 2: Commit**

```bash
git add "StepHype Watch App/Shared/Models/GlowIntensity.swift"
git commit -m "feat: add GlowIntensity enum for milestone-based glow effects"
```

---

### Task 2: Create GlowingLogoView component

**Files:**
- Create: `StepHype Watch App/Shared/Components/GlowingLogoView.swift`

**Step 1: Create the GlowingLogoView component**

Create a reusable view component that renders the logo with milestone-based glow:

```swift
import SwiftUI

struct GlowingLogoView: View {
    let currentMilestone: Milestone?

    private var glowIntensity: GlowIntensity {
        switch currentMilestone {
        case .warmUp: return .subtle
        case .halfwayHero: return .medium
        case .homeStretch: return .strong
        case .grandFinale: return .maximum
        case nil: return .none
        }
    }

    private var glowColor: Color {
        Color(red: 0.6, green: 0.3, blue: 0.8)
    }

    var body: some View {
        logo
            .background(glowBackground)
            .shadow(color: glowColor.opacity(glowIntensity.opacity), radius: glowIntensity.radius)
    }

    // MARK: - Sub-views

    private var logo: some View {
        Image("logo")
            .resizable()
            .frame(width: 88, height: 88)
            .scaledToFit()
            .foregroundStyle(.black)
    }

    private var glowBackground: some View {
        Group {
            if glowIntensity != .none {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                glowColor.opacity(glowIntensity.opacity),
                                glowColor.opacity(glowIntensity.opacity * 0.5),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: glowIntensity.startRadius,
                            endRadius: glowIntensity.endRadius
                        )
                    )
                    .frame(width: glowIntensity.backgroundSize, height: glowIntensity.backgroundSize)
            }
        }
    }
}
```

**Step 2: Commit**

```bash
git add "StepHype Watch App/Shared/Components/GlowingLogoView.swift"
git commit -m "feat: add GlowingLogoView with milestone-based glow effects"
```

---

### Task 3: Read ContentView to understand current logo usage

**Files:**
- Read: `StepHype Watch App/Features/Dashboard/ContentView.swift`

**Step 1: Read the file**

```bash
# Read to understand where and how the logo is currently displayed
```

---

### Task 4: Integrate GlowingLogoView into ContentView

**Files:**
- Modify: `StepHype Watch App/Features/Dashboard/ContentView.swift`

**Step 1: Replace static logo with GlowingLogoView**

Find the existing `Image("logo")` usage and replace it with `GlowingLogoView(currentMilestone:)`.

The logo should be passed the current milestone from the view's state or observed milestone manager.

**Step 2: Commit**

```bash
git add "StepHype Watch App/Features/Dashboard/ContentView.swift"
git commit -m "feat: integrate GlowingLogoView with milestone tracking"
```

---

### Task 5: Verify implementation

**Files:**
- None (verification only)

**Step 1: Build the project**

```bash
xcodebuild -project StepHype.xcodeproj -scheme "StepHype Watch App" -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' build
```

Expected: Build succeeds with no errors

**Step 2: Test in simulator**

Launch the app in the simulator and verify:
- Logo displays with no glow at 0% progress
- Mock different step counts to see glow at each milestone
- Each milestone shows progressively stronger glow
- Glow resets appropriately

---

## Testing Notes

Since this is a visual component:
- Use `MockStepDataProvider` to test different milestone scenarios
- Manually verify each glow level in the simulator
- Check that the glow doesn't interfere with other UI elements

## Related Files

- `StepHype Watch App/Shared/Models/Milestone.swift` - Milestone enum definition
- `StepHype Watch App/Shared/Services/MilestoneManager.swift` - Milestone tracking
- `StepHype Watch App/Shared/Services/MockStepDataProvider.swift` - For testing scenarios
