//
//  StreakManager.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import Foundation

@MainActor
@Observable
final class StreakManager {

    // MARK: - UserDefaults Keys

    private enum UserDefaultsKey {
        static let currentStreak = "streak_current"
        static let personalBestStreak = "streak_personal_best"
        static let lastGoalMetDate = "streak_last_goal_met"
        static let lastEvaluationDate = "streak_last_evaluation"
    }

    // MARK: - Properties

    private let userDefaults: UserDefaults
    private let calendar: Calendar

    // MARK: - Published State

    private(set) var currentStreak: Int = 0
    private(set) var personalBestStreak: Int = 0
    private(set) var isStreakBroken: Bool = false
    private(set) var showMorningMessage: Bool = false

    private var lastGoalMetDate: Date?
    private var lastEvaluationDate: Date?

    // MARK: - Initialization

    init(userDefaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.userDefaults = userDefaults
        self.calendar = calendar
        loadPersistedState()
    }

    // MARK: - State Persistence

    private func loadPersistedState() {
        currentStreak = userDefaults.integer(forKey: UserDefaultsKey.currentStreak)
        personalBestStreak = userDefaults.integer(forKey: UserDefaultsKey.personalBestStreak)
        lastGoalMetDate = userDefaults.object(forKey: UserDefaultsKey.lastGoalMetDate) as? Date
        lastEvaluationDate = userDefaults.object(forKey: UserDefaultsKey.lastEvaluationDate) as? Date
    }

    private func persistState() {
        userDefaults.set(currentStreak, forKey: UserDefaultsKey.currentStreak)
        userDefaults.set(personalBestStreak, forKey: UserDefaultsKey.personalBestStreak)
        userDefaults.set(lastGoalMetDate, forKey: UserDefaultsKey.lastGoalMetDate)
        userDefaults.set(lastEvaluationDate, forKey: UserDefaultsKey.lastEvaluationDate)
    }

    // MARK: - Goal Recording

    /// Records that the daily goal was met today.
    func recordGoalMet() {
        lastGoalMetDate = Date()
        persistState()
        print("[StreakManager] Goal met recorded for today")
    }

    // MARK: - Day End Evaluation

    /// Evaluates streak at day boundary. Should be called at midnight or on new day detection.
    func evaluateDayEnd() {
        let today = calendar.startOfDay(for: Date())

        // Skip if already evaluated today
        if let lastEval = lastEvaluationDate,
           calendar.isDate(lastEval, inSameDayAs: today) {
            print("[StreakManager] Already evaluated today, skipping")
            return
        }

        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!

        // Check if goal was met yesterday
        if let lastMet = lastGoalMetDate {
            let lastMetDay = calendar.startOfDay(for: lastMet)

            if calendar.isDate(lastMetDay, inSameDayAs: yesterday) {
                // Goal met yesterday - streak continues
                currentStreak += 1
                if currentStreak > personalBestStreak {
                    personalBestStreak = currentStreak
                }
                showMorningMessage = true
                print("[StreakManager] Streak continued! Now at \(currentStreak) days")
            } else if !calendar.isDate(lastMetDay, inSameDayAs: today) {
                // Goal not met yesterday and not today - streak broken
                if currentStreak > 0 {
                    isStreakBroken = true
                    print("[StreakManager] Streak broken at \(currentStreak) days")
                }
                currentStreak = 0
            }
            // If goal was met today, no change needed
        } else {
            // No previous goal met record
            currentStreak = 0
        }

        lastEvaluationDate = today
        persistState()
    }

    // MARK: - Message Dismissal

    func dismissMorningMessage() {
        showMorningMessage = false
    }

    func dismissStreakBrokenMessage() {
        isStreakBroken = false
    }

    // MARK: - Query Helpers

    /// Returns true if the user missed meeting their goal yesterday.
    func didMissYesterday() -> Bool {
        guard let lastMet = lastGoalMetDate else { return false }

        let today = calendar.startOfDay(for: Date())
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let lastMetDay = calendar.startOfDay(for: lastMet)

        // Missed yesterday if last met was before yesterday
        return !calendar.isDate(lastMetDay, inSameDayAs: yesterday) &&
               !calendar.isDate(lastMetDay, inSameDayAs: today)
    }
}
