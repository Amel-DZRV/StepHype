//
//  GlowingLogoView.swift
//  StepHype Watch App
//
//  Created by Claude on 16.04.26.
//

import SwiftUI

struct GlowingLogoView: View {
    let progress: Double

    private var glowIntensity: GlowIntensity {
        switch progress {
        case 0..<0.25: return .none
        case 0.25..<0.50: return .subtle
        case 0.50..<0.75: return .medium
        case 0.75..<1.0: return .strong
        case 1.0...: return .maximum
        default: return .none
        }
    }

    private var glowColor: Color {
        Color(red: 0.6, green: 0.3, blue: 0.8)
    }

    var body: some View {
        logo
            .background(glowBackground)
            .shadow(color: glowColor.opacity(glowIntensity.opacity), radius: glowIntensity.radius)
    }
}

// MARK: - Sub-views

private extension GlowingLogoView {

    var logo: some View {
        Image("logo")
            .resizable()
            .frame(width: 88, height: 88)
            .scaledToFit()
            .foregroundStyle(.black)
    }

    var glowBackground: some View {
        Group {
            if glowIntensity != .none {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                glowColor.opacity(glowIntensity.opacity),
                                glowColor.opacity(glowIntensity.opacity * 0.5),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: glowIntensity.startRadius,
                            endRadius: glowIntensity.endRadius
                        )
                    )
                    .frame(width: glowIntensity.backgroundSize, height: glowIntensity.backgroundSize)
            }
        }
    }
}

// MARK: - Preview

#Preview("All Milestone Variations") {
    VStack(spacing: 30) {
        HStack(spacing: 20) {
            VStack(spacing: 8) {
                GlowingLogoView(progress: 0.0)
                Text("0%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 8) {
                GlowingLogoView(progress: 0.25)
                Text("25%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }

        HStack(spacing: 20) {
            VStack(spacing: 8) {
                GlowingLogoView(progress: 0.50)
                Text("50%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 8) {
                GlowingLogoView(progress: 0.75)
                Text("75%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }

        VStack(spacing: 8) {
            GlowingLogoView(progress: 1.0)
            Text("100%")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
    .padding()
    .background(
        RadialGradient(
            colors: [
                Color(red: 1.0, green: 0.95, blue: 1.0),
                Color(red: 0.75, green: 0.65, blue: 0.9)
            ],
            center: .center,
            startRadius: 80,
            endRadius: 300
        )
    )
}
