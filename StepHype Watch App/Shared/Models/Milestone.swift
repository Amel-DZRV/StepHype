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
