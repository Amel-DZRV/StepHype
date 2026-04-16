//
//  ContentView.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import SwiftUI

// MARK: - Color Theme

extension Color {
    static let lavender = Color(red: 0.78, green: 0.72, blue: 0.92) // #C7B8EB
    static let mutedGray = Color(red: 0.55, green: 0.55, blue: 0.57) // #8C8C91
}

struct ContentView<T: StepDataProvider & Observable>: View {
    @Bindable var stepData: T
    @Bindable var messageManager: MessageManager
    var mainColor = Color(red: 0.6, green: 0.3, blue: 0.8)

    var body: some View {
        VStack(spacing: 0) {
            logoView
            messageView
                .padding(.bottom, 8)
            stepCountView
            progressView
            Spacer()
        }
        .padding()
        .background(
            RadialGradient(
                colors: [
                    Color(red: 1.0, green: 0.95, blue: 1.0),
                    Color(red: 0.75, green: 0.65, blue: 0.9),
                    Color(red: 0.75, green: 0.65, blue: 0.9)
                ],
                center: .center,
                startRadius: 80,
                endRadius: 300
            )
        )
    }
}

// MARK: - Sub-views

private extension ContentView {

    var logoView: some View {
        GlowingLogoView(progress: stepData.progressPercentage)
    }

    var messageView: some View {
        Text(messageManager.currentMessage)
            .font(.body)
            .fontWeight(.bold)
            .foregroundStyle(mainColor)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.5)
            .lineLimit(3)
            .fixedSize(horizontal: false, vertical: true)
    }

    var stepCountView: some View {
        HStack {
            Text("Steps: \(stepData.currentSteps)/\(stepData.dailyGoal ?? 0)")
                .font(.body)
                .fontWeight(.medium)
                .foregroundStyle(mainColor)
            Spacer()
        }
    }

    var progressView: some View {
        ProgressView(value: stepData.progressPercentage)
            .progressViewStyle(.linear)
            .tint(mainColor)
    }
}

#Preview {
    ContentView(
        stepData: MockStepDataProvider.halfwayToGoal,
        messageManager: MessageManager()
    )
}
