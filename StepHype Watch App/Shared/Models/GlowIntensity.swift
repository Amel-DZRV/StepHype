//
//  GlowIntensity.swift
//  StepHype Watch App
//
//  Created by Claude on 16.04.26.
//

import SwiftUI

enum GlowIntensity {
    case none      // 0-24% (no milestone)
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
