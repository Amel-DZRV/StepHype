//
//  StepHypeApp.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import SwiftUI

@main
struct StepHype_Watch_AppApp: App {
    @State private var healthKitManager = HealthKitManager()

    var body: some Scene {
        WindowGroup {
            ContentView(healthKitManager: healthKitManager)
                .task {
                    await initializeHealthKit()
                }
        }
    }

    private func initializeHealthKit() async {
        do {
            try await healthKitManager.requestAuthorization()
            await healthKitManager.enableBackgroundDelivery()
            await healthKitManager.refreshData()
        } catch {
            print("[StepHypeApp] HealthKit initialization failed: \(error.localizedDescription)")
        }
    }
}
