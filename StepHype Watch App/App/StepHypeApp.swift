//
//  StepHypeApp.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import SwiftUI
import UserNotifications

@main
struct StepHype_Watch_AppApp: App {
    @State private var healthKitManager = HealthKitManager()
    @State private var milestoneManager = MilestoneManager()

    var body: some Scene {
        WindowGroup {
            ContentView(healthKitManager: healthKitManager)
                .task {
                    await initializeHealthKit()
                }
                .timer {
                    // Check for nudge every hour
                    checkForEveningNudge()
                }
        }
    }

    private func initializeHealthKit() async {
        // Connect HealthKit updates to milestone evaluation
        healthKitManager.onStepsUpdated = {
            await self.evaluateMilestones()
        }

        do {
            try await healthKitManager.requestAuthorization()
            try await milestoneManager.requestNotificationAuthorization()
            await healthKitManager.enableBackgroundDelivery()
            await healthKitManager.refreshData()

            // Evaluate initial milestones
            await evaluateMilestones()
        } catch {
            print("[StepHypeApp] Initialization failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Milestone Evaluation

    private func evaluateMilestones() async {
        guard let goal = healthKitManager.dailyGoal else { return }

        let newMilestones = milestoneManager.evaluateProgress(
            steps: healthKitManager.currentSteps,
            goal: goal
        )

        // Schedule notifications for newly crossed milestones
        for milestone in newMilestones {
            let targets = milestoneManager.calculateMilestones(goal: goal)
            let target = targets[milestone]!
            let remaining = max(0, target - healthKitManager.currentSteps)

            await milestoneManager.scheduleNotification(
                for: milestone,
                remainingSteps: remaining == 0 ? nil : remaining
            )
        }
    }

    private func checkForEveningNudge() {
        Task {
            guard let goal = healthKitManager.dailyGoal else { return }
            let hour = Calendar.current.component(.hour, from: Date())

            if milestoneManager.shouldTriggerNudge(
                steps: healthKitManager.currentSteps,
                goal: goal,
                currentHour: hour
            ) {
                let remaining = max(0, goal - healthKitManager.currentSteps)
                await milestoneManager.sendNudgeNotification(remainingSteps: remaining)
            }
        }
    }
}
