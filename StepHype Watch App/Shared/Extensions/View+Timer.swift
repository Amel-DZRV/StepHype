//
//  View+Timer.swift
//  StepHype Watch App
//
//  Created by Amel Dizdarevic on 01.04.26.
//

import SwiftUI

extension View {
    /// Runs an action periodically while the view is appear.
    /// - Parameter action: The action to run on each timer tick
    /// - Returns: A view that runs the action periodically
    func timer(action: @escaping () -> Void) -> some View {
        self.onAppear {
            Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in
                action()
            }
        }
    }
}
