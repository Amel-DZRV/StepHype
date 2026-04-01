//
//  MilestoneManager.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import Foundation
import UserNotifications

@MainActor
@Observable
final class MilestoneManager {

    // MARK: - Properties

    private let notificationCenter = UNUserNotificationCenter.current()
    private(set) var firedMilestones: Set<Milestone> = []
    private let userDefaults: UserDefaults
    private let calendar: Calendar

    // MARK: - Initialization

    init(userDefaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.userDefaults = userDefaults
        self.calendar = calendar
        loadFiredMilestonesForToday()
    }

    // MARK: - Milestone Calculation

    /// Calculates the step target for each milestone based on the daily goal.
    /// - Parameter goal: The daily step goal
    /// - Returns: A dictionary mapping each milestone to its step target
    func calculateMilestones(goal: Int) -> [Milestone: Int] {
        guard goal > 0 else { return [:] }

        var milestones: [Milestone: Int] = [:]
        for milestone in Milestone.allCases {
            milestones[milestone] = Int(Double(goal) * milestone.percentage)
        }
        return milestones
    }

    // MARK: - Progress Evaluation

    /// Evaluates current progress and returns any newly crossed milestones.
    /// - Parameters:
    ///   - steps: Current step count
    ///   - goal: Daily step goal
    /// - Returns: Array of newly crossed milestones (excludes already fired)
    func evaluateProgress(steps: Int, goal: Int) -> [Milestone] {
        guard goal > 0 else { return [] }

        let progress = Double(steps) / Double(goal)
        var newlyCrossed: [Milestone] = []

        for milestone in Milestone.allCases {
            // Check if milestone is crossed
            if progress >= milestone.percentage {
                // Check if not already fired today
                if !firedMilestones.contains(milestone) {
                    newlyCrossed.append(milestone)
                    firedMilestones.insert(milestone)
                }
            }
        }

        // Persist updated fired milestones
        if !newlyCrossed.isEmpty {
            saveFiredMilestonesForToday()
        }

        return newlyCrossed
    }

    // MARK: - Nudge Logic

    /// Determines if the evening nudge should be triggered.
    /// - Parameters:
    ///   - steps: Current step count
    ///   - goal: Daily step goal
    ///   - currentHour: Current hour (0-23)
    /// - Returns: True if nudge should trigger (85-95% of goal, hour >= 19, not yet fired today)
    func shouldTriggerNudge(steps: Int, goal: Int, currentHour: Int) -> Bool {
        guard goal > 0 else { return false }

        // Check if it's evening (7 PM or later)
        guard currentHour >= 19 else { return false }

        // Check if nudge hasn't fired today
        guard !hasNudgeFiredForToday() else { return false }

        // Check if progress is 85-95%
        let progress = Double(steps) / Double(goal)
        return progress >= 0.85 && progress <= 0.95
    }

    // MARK: - Storage

    private func dateKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func firedMilestonesKey(for date: Date) -> String {
        "milestones_\(dateKey(for: date))"
    }

    private func nudgeKey(for date: Date) -> String {
        "nudge_\(dateKey(for: date))"
    }

    private func loadFiredMilestonesForToday() {
        let today = Date()
        let key = firedMilestonesKey(for: today)

        guard let rawData = userDefaults.string(forKey: key),
              !rawData.isEmpty else {
            firedMilestones = []
            return
        }

        let milestoneStrings = rawData.split(separator: ",").map(String.init)
        firedMilestones = Set(milestoneStrings.compactMap { Milestone(rawValue: $0) })
    }

    private func saveFiredMilestonesForToday() {
        let today = Date()
        let key = firedMilestonesKey(for: today)
        let rawData = firedMilestones.map(\.rawValue).sorted().joined(separator: ",")
        userDefaults.set(rawData, forKey: key)
    }

    private func hasNudgeFiredForToday() -> Bool {
        let today = Date()
        return userDefaults.bool(forKey: nudgeKey(for: today))
    }

    func markNudgeFiredForToday() {
        let today = Date()
        userDefaults.set(true, forKey: nudgeKey(for: today))
    }

    // MARK: - Notifications

    /// Requests authorization to deliver local notifications.
    func requestNotificationAuthorization() async throws {
        let options: UNAuthorizationOptions = [.alert, .sound, .badge]
        try await notificationCenter.requestAuthorization(options: options)
    }

    /// Schedules a notification for a crossed milestone.
    /// - Parameters:
    ///   - milestone: The milestone that was crossed
    ///   - remainingSteps: Steps remaining until next milestone (nil for 100%)
    func scheduleNotification(for milestone: Milestone, remainingSteps: Int?) {
        let content = UNMutableNotificationContent()

        if milestone == .grandFinale {
            content.body = "🎉 GOAL CRUSHER! You hit your daily step goal!"
        } else {
            let nextMilestone = nextMilestone(after: milestone)
            let nextMilestoneName = nextMilestone?.displayName ?? "your goal"
            if let remaining = remainingSteps {
                content.body = generateStepsRemainingMessage(to: nextMilestoneName, remaining: remaining)
            } else {
                content.body = "You reached \(milestone.displayName)! Keep going!"
            }
        }

        content.sound = .default

        // Trigger immediately
        let request = UNNotificationRequest(
            identifier: milestone.internalName,
            content: content,
            trigger: nil
        )

        notificationCenter.add(request) { error in
            if let error = error {
                print("[MilestoneManager] Failed to schedule notification: \(error.localizedDescription)")
            }
        }
    }

    /// Sends the evening nudge notification.
    /// - Parameter remainingSteps: Steps remaining until goal
    func sendNudgeNotification(remainingSteps: Int) async {
        let content = UNMutableNotificationContent()
        content.body = generateNudgeMessage(remainingSteps: remainingSteps)
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "evening_nudge",
            content: content,
            trigger: nil
        )

        try? await notificationCenter.add(request)
        markNudgeFiredForToday()
    }

    // MARK: - Message Generation

    private func generateStepsRemainingMessage(to milestoneName: String, remaining: Int) -> String {
        switch remaining {
        case 1...10:
            return "Just \(remaining) step\(remaining == 1 ? "" : "s") to \(milestoneName)! You've got this! 🏃"
        case 11...100:
            return "\(milestoneName) is \(remaining) steps away! Keep it up! 💪"
        case 101...500:
            return "\(remaining) more steps to \(milestoneName). You're crushing it! ⚡"
        default:
            return "\(remaining) steps until \(milestoneName). Stay strong! 💫"
        }
    }

    private func generateNudgeMessage(remainingSteps: Int) -> String {
        switch remainingSteps {
        case 1...50:
            return "So close! Just \(remainingSteps) step\(remainingSteps == 1 ? "" : "s") to reach your goal! Finish strong! 💫"
        case 51...200:
            return "You're almost there! Only \(remainingSteps) steps to go! 🎯"
        default:
            return "Just \(remainingSteps) steps remaining to hit your daily goal! Finish strong! 💪"
        }
    }

    private func nextMilestone(after milestone: Milestone) -> Milestone? {
        guard let index = Milestone.allCases.firstIndex(of: milestone),
              index + 1 < Milestone.allCases.count else {
            return nil
        }
        return Milestone.allCases[index + 1]
    }
}
