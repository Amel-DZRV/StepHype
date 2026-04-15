//
//  StepDataProvider.swift
//  StepHype Watch App
//

import Foundation

@MainActor
protocol StepDataProvider: AnyObject {
    var currentSteps: Int { get }
    var dailyGoal: Int? { get }
    var progressPercentage: Double { get }
    var onStepsUpdated: (() async -> Void)? { get set }
}
