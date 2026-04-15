//
//  ContentView.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import SwiftUI

struct ContentView<T: StepDataProvider & Observable>: View {
    @Bindable var stepData: T

    var body: some View {
        VStack(spacing: 8) {
            headerView
            stepCountView
            if let goal = stepData.dailyGoal {
                goalView(goal: goal)
            }
            progressView
        }
        .padding()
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
            Text("\(stepData.currentSteps)")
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
        ProgressView(value: stepData.progressPercentage)
            .progressViewStyle(.linear)
            .padding(.top, 4)
    }
}

#Preview {
    ContentView(stepData: MockStepDataProvider.halfwayToGoal)
}
