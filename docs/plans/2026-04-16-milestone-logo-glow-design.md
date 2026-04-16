# Milestone-Based Logo Glow Design

## Overview
Add a dynamic glow effect to the StepHype logo that intensifies exponentially as the user reaches each daily milestone. The glow provides visual feedback for progress and achievement.

## Requirements
- Logo starts with no glow (0-24% progress)
- Glow intensifies at each milestone: 25%, 50%, 75%, 100%
- Combined glow effect: radial gradient background + blurred shadow
- Exponential intensity progression
- Resets daily at midnight

## Visual Effect

### Glow Style: Combined Approach
1. **Background radial gradient** - Circular glow behind the logo
2. **Blurred shadow** - Shadow with blur applied to the logo itself

### Color Scheme
Uses app's primary purple/pink: `Color(red: 0.6, green: 0.3, blue: 0.8)`

### Intensity Levels (Exponential)

| Milestone | Progress | Intensity | Opacity | Radius | BG Size |
|-----------|----------|-----------|---------|--------|---------|
| Start | 0-24% | 0% | 0.0 | 0pt | - |
| Warm-Up | 25% | 20% | 0.2 | 10pt | 100pt |
| Halfway Hero | 50% | 45% | 0.45 | 20pt | 120pt |
| Home Stretch | 75% | 75% | 0.75 | 35pt | 150pt |
| Grand Finale | 100% | 100% | 1.0 | 50pt | 180pt |

## Architecture

### New Component: `GlowingLogoView`

**Location:** `StepHype Watch App/Shared/Components/GlowingLogoView.swift`

**Responsibilities:**
- Accept `currentMilestone: Milestone?` parameter
- Calculate appropriate glow intensity based on milestone
- Render logo with combined glow effect

**Public Interface:**
```swift
struct GlowingLogoView: View {
    let currentMilestone: Milestone?
    var body: some View
}
```

### Data Flow

```
HealthKit → StepDataProvider → ContentView → GlowingLogoView
                      ↓
               MilestoneManager (tracks current milestone)
```

### Integration Points

1. **MilestoneManager** - Already tracks `currentMilestone` state
2. **ContentView** - Pass milestone to `GlowingLogoView`
3. **Daily Reset** - Handled by existing midnight logic

## Implementation Notes

- Follow project's Observation framework pattern (`@Observable`)
- Use private extensions for sub-views within `GlowingLogoView`
- Maintain YAGNI principle - only implement what's needed
- Logo size remains 88x88pt as currently implemented

## Success Criteria

- Logo displays with no glow at app start (0% progress)
- Each milestone triggers visibly stronger glow
- Glow resets when new day starts
- No performance impact on app launch or updates
