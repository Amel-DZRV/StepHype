//
//  HealthKitManager.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import HealthKit
import SwiftUI

@MainActor
@Observable
final class HealthKitManager: StepDataProvider {

    // MARK: - Properties

    private let healthStore = HKHealthStore()

    /// Stored observer query to prevent deallocation
    private var observerQuery: HKObserverQuery?

    /// Callback invoked when step data is refreshed
    var onStepsUpdated: (() async -> Void)?

    private(set) var authorizationStatus: AuthorizationStatus = .notDetermined

    // MARK: - Step Data

    private(set) var currentSteps: Int = 0
    private(set) var dailyGoal: Int? = nil

    var progressPercentage: Double {
        guard let goal = dailyGoal, goal > 0 else { return 0 }
        return min(Double(currentSteps) / Double(goal), 1.0)
    }

    // MARK: - Types

    enum AuthorizationStatus {
        case notDetermined
        case sharingAuthorized
        case sharingDenied
    }

    // MARK: - Availability

    func isHealthKitAvailable() -> Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    // MARK: - Authorization

    func requestAuthorization() async throws {
        guard isHealthKitAvailable() else {
            throw HealthKitError.notAvailable
        }

        let typesToRead: Set<HKObjectType> = [
            HKQuantityType(.stepCount),
            HKObjectType.activitySummaryType()
        ]

        try await healthStore.requestAuthorization(toShare: [], read: typesToRead)

        updateAuthorizationStatus()
    }

    func updateAuthorizationStatus() {
        let stepCountType = HKQuantityType(.stepCount)

        switch healthStore.authorizationStatus(for: stepCountType) {
        case .sharingAuthorized:
            authorizationStatus = .sharingAuthorized
        case .sharingDenied:
            authorizationStatus = .sharingDenied
        default:
            authorizationStatus = .notDetermined
        }
    }

    // MARK: - Data Fetching

    /// Fetches today's step count from HealthKit.
    /// Uses HKStatisticsQuery with cumulativeSum for the step count type.
    /// Returns 0 if no data is available or an error occurs.
    func fetchTodayStepCount() async -> Int {
        guard isHealthKitAvailable() else {
            print("[HealthKitManager] HealthKit not available")
            return 0
        }

        let stepCountType = HKQuantityType(.stepCount)

        // Create predicate for today (midnight to now)
        let calendar = Calendar.current
        let now = Date()
        let startOfDay = calendar.startOfDay(for: now)
        let predicate = HKQuery.predicateForSamples(withStart: startOfDay, end: now, options: .strictStartDate)

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: stepCountType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, error in
                if let error = error {
                    print("[HealthKitManager] Error fetching step count: \(error.localizedDescription)")
                    continuation.resume(returning: 0)
                    return
                }

                guard let result = result,
                      let sum = result.sumQuantity() else {
                    print("[HealthKitManager] No step data available for today")
                    continuation.resume(returning: 0)
                    return
                }

                let stepCount = Int(sum.doubleValue(for: HKUnit.count()))
                print("[HealthKitManager] Fetched step count: \(stepCount)")
                continuation.resume(returning: stepCount)
            }

            healthStore.execute(query)
        }
    }

    /// Fetches the daily step goal from HealthKit activity summary.
    /// Note: Apple Health doesn't have a direct "step goal" - we use the active energy goal
    /// as a proxy to determine if the user has configured activity goals.
    /// Returns nil if no goal is configured.
    func fetchStepGoal() async -> Int? {
        guard isHealthKitAvailable() else {
            print("[HealthKitManager] HealthKit not available")
            return nil
        }

        return await withCheckedContinuation { continuation in
            let calendar = Calendar.current
            let now = Date()
            let startOfDay = calendar.startOfDay(for: now)
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? now
            let predicate = HKQuery.predicateForSamples(withStart: startOfDay, end: endOfDay, options: .strictStartDate)

            let query = HKActivitySummaryQuery(predicate: predicate) { _, summaries, error in
                if let error = error {
                    print("[HealthKitManager] Error fetching activity summary: \(error.localizedDescription)")
                    continuation.resume(returning: nil)
                    return
                }

                guard let summaries = summaries, !summaries.isEmpty else {
                    print("[HealthKitManager] No activity summary available")
                    continuation.resume(returning: nil)
                    return
                }

                // Use the first summary for today
                let summary = summaries[0]
                // Apple Watch uses activeEnergyBurnedGoal as the primary "move" goal
                // We'll use this as a proxy - typically 1 point ≈ 1 calorie burned
                // A common step goal is 10,000 steps which roughly correlates to active energy
                let energyGoal = summary.activeEnergyBurnedGoal.doubleValue(for: .kilocalorie())

                // If there's an energy goal set, estimate a step goal
                // Typical ratio: ~0.04-0.05 kcal per step, so we estimate:
                // For a 400 kcal goal, that's roughly 8,000-10,000 steps
                if energyGoal > 0 {
                    let estimatedStepGoal = Int(energyGoal * 25) // Rough estimate
                    print("[HealthKitManager] Estimated step goal from energy goal: \(estimatedStepGoal)")
                    continuation.resume(returning: estimatedStepGoal)
                } else {
                    continuation.resume(returning: nil)
                }
            }

            healthStore.execute(query)
        }
    }

    /// Refreshes all step data from HealthKit.
    /// Updates currentSteps and dailyGoal on the main actor.
    /// Logs errors but never crashes.
    func refreshData() async {
        guard isHealthKitAvailable() else {
            print("[HealthKitManager] HealthKit not available, skipping refresh")
            return
        }

        // Check authorization status
        let stepCountType = HKQuantityType(.stepCount)
        let status = healthStore.authorizationStatus(for: stepCountType)

        guard status == .sharingAuthorized else {
            print("[HealthKitManager] Not authorized to read step data")
            return
        }

        // Fetch data concurrently
        async let steps = fetchTodayStepCount()
        async let goal = fetchStepGoal()

        // Update properties on main actor (class is already @MainActor)
        self.currentSteps = await steps
        self.dailyGoal = await goal
        print("[HealthKitManager] Data refreshed - Steps: \(self.currentSteps), Goal: \(String(describing: self.dailyGoal))")

        // Notify observers
        await onStepsUpdated?()
    }

    // MARK: - Background Delivery

    /// Enables background delivery for step count updates.
    /// Sets up an observer query that triggers refreshData when steps change.
    func enableBackgroundDelivery() async {
        guard isHealthKitAvailable() else {
            print("[HealthKitManager] HealthKit not available, skipping background delivery")
            return
        }

        let stepCountType = HKQuantityType(.stepCount)

        do {
            // Enable background delivery with immediate frequency
            try await healthStore.enableBackgroundDelivery(for: stepCountType, frequency: .immediate)
            print("[HealthKitManager] Background delivery enabled for step count")

            // Set up observer query
            setupObserverQuery(for: stepCountType)
        } catch {
            print("[HealthKitManager] Failed to enable background delivery: \(error.localizedDescription)")
        }
    }

    /// Sets up an HKObserverQuery for the given quantity type.
    /// The query triggers refreshData when data changes.
    /// - Parameter quantityType: The HKQuantityType to observe
    private func setupObserverQuery(for quantityType: HKQuantityType) {
        // Create observer query
        let query = HKObserverQuery(sampleType: quantityType, predicate: nil) { [weak self] _, completionHandler, error in
            if let error = error {
                print("[HealthKitManager] Observer query error: \(error.localizedDescription)")
                completionHandler()
                return
            }

            print("[HealthKitManager] Step count changed, refreshing data")

            // Refresh data on a background task
            Task { [weak self] in
                await self?.refreshData()
                completionHandler()
            }
        }

        // Store query reference to prevent deallocation
        self.observerQuery = query

        // Execute the query
        healthStore.execute(query)
        print("[HealthKitManager] Observer query set up for \(quantityType.identifier)")
    }
}

// MARK: - Errors

enum HealthKitError: LocalizedError {
    case notAvailable
    case authorizationDenied

    var errorDescription: String? {
        switch self {
        case .notAvailable:
            return "HealthKit is not available on this device"
        case .authorizationDenied:
            return "HealthKit authorization was denied. Please enable access in Settings."
        }
    }
}
