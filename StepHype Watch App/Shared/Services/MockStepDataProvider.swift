//
//  MockStepDataProvider.swift
//  StepHype Watch App
//

import Foundation

@MainActor
@Observable
final class MockStepDataProvider: StepDataProvider {

    var currentSteps: Int
    var dailyGoal: Int?
    var onStepsUpdated: (() async -> Void)?

    var progressPercentage: Double {
        guard let goal = dailyGoal, goal > 0 else { return 0 }
        return min(Double(currentSteps) / Double(goal), 1.0)
    }

    init(currentSteps: Int = 0, dailyGoal: Int? = nil) {
        self.currentSteps = currentSteps
        self.dailyGoal = dailyGoal
    }

    // MARK: - Presets

    static var noGoal: MockStepDataProvider {
        MockStepDataProvider(currentSteps: 3_421)
    }

    static var halfwayToGoal: MockStepDataProvider {
        MockStepDataProvider(currentSteps: 5_000, dailyGoal: 10_000)
    }

    static var goalReached: MockStepDataProvider {
        MockStepDataProvider(currentSteps: 10_000, dailyGoal: 10_000)
    }
}
