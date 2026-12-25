//
//  OnboardingView.swift
//  boringNotch
//
//  Created by Alexander on 2025-06-23.
//

import NaadiUI
import SwiftUI

enum OnboardingStep {
    case naadi
    /// Shown alone when macOS retires the current music source.
    case musicPermission
}

/// Calendar, camera and volume keys ask for access when they are first used.
struct OnboardingView: View {
    let step: OnboardingStep
    let onFinish: () -> Void
    let onClose: () -> Void

    var body: some View {
        Group {
            switch step {
            case .naadi:
                NaadiOnboarding(onClose: onClose, onDone: finish)
            case .musicPermission:
                MusicControllerSelectionView(onContinue: finish)
            }
        }
        .frame(width: 520, height: 680)
    }

    private func finish() {
        BoringViewCoordinator.shared.firstLaunch = false
        onFinish()
    }
}
