//
//  BoringHeader.swift
//  boringNotch
//
//  Created by Harsh Vardhan  Goswami  on 04/08/24.
//

import Defaults
import NaadiUI
import SwiftUI

struct BoringHeader: View {
    @EnvironmentObject var vm: BoringViewModel
    @ObservedObject var batteryModel = BatteryStatusViewModel.shared
    @ObservedObject var coordinator = BoringViewCoordinator.shared
    @StateObject var tvm = ShelfStateViewModel.shared
    @ObservedObject private var awake = Awake.shared
    @Default(.speakersExtra) private var speakers
    @Default(.awakeExtra) private var awakeExtra
    var body: some View {
        HStack(spacing: 0) {
            HStack {
                if coordinator.alwaysShowTabs || (!tvm.isEmpty && Defaults[.boringShelf]) {
                    TabSelectionView()
                } else if vm.notchState == .open {
                    EmptyView()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(vm.notchState == .closed ? 0 : 1)
            .blur(radius: vm.notchState == .closed ? 20 : 0)
            .zIndex(2)

            if vm.notchState == .open {
                Rectangle()
                    .fill(NSScreen.screen(withUUID: coordinator.selectedScreenUUID)?.safeAreaInsets.top ?? 0 > 0 ? .black : .clear)
                    .frame(width: vm.closedNotchSize.width)
                    .mask {
                        NotchShape()
                    }
            }

            HStack(spacing: 3) {
                if vm.notchState == .open {
                    if isHUDType(coordinator.sneakPeek.type) && coordinator.sneakPeek.show && Defaults[.showOpenNotchHUD] {
                        OpenNotchHUD(type: $coordinator.sneakPeek.type, value: $coordinator.sneakPeek.value, icon: $coordinator.sneakPeek.icon)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                    } else {
                        if Defaults[.showMirror] {
                            Button(action: {
                                withAnimation(.smooth) { coordinator.currentView = .home }
                                vm.toggleCameraPreview()
                            }) {
                                Capsule()
                                    .fill(.white.opacity(0.08))
                                    .frame(width: 28, height: 28)
                                    .overlay {
                                        Image(systemName: "web.camera")
                                            .foregroundColor(.white)
                                            .padding()
                                            .font(.system(size: 12, weight: .semibold))
                                    }
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        if speakers {
                            tool("airplayaudio", "Speakers and AirPlay") {
                                // The menu runs its own loop; the notch must not close under it.
                                vm.isBatteryPopoverActive = true
                                SpeakerMenu.shared.show()
                                vm.isBatteryPopoverActive = false
                            }
                        }
                        if awakeExtra {
                            tool(awake.isOn ? "cup.and.saucer.fill" : "cup.and.saucer", awake.isOn ? "Let the screen sleep" : "Keep the screen awake", lit: awake.isOn) { awake.isOn.toggle() }
                        }
                        if Defaults[.settingsIconInNotch] {
                            Button(action: {
                                DispatchQueue.main.async {
                                    SettingsWindowController.shared.showWindow()
                                }
                                
                            }) {
                                Capsule()
                                    .fill(.white.opacity(0.08))
                                    .frame(width: 28, height: 28)
                                    .overlay {
                                        Image(systemName: "gear")
                                            .foregroundColor(.white)
                                            .padding()
                                            .font(.system(size: 12, weight: .semibold))
                                    }
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        if Defaults[.showBatteryIndicator] {
                            BoringBatteryView(
                                batteryWidth: 30,
                                isCharging: batteryModel.isCharging,
                                isInLowPowerMode: batteryModel.isInLowPowerMode,
                                isPluggedIn: batteryModel.isPluggedIn,
                                levelBattery: batteryModel.levelBattery,
                                maxCapacity: batteryModel.maxCapacity,
                                timeToFullCharge: batteryModel.timeToFullCharge,
                                isForNotification: false
                            )
                        }
                    }
                }
            }
            .font(.system(.headline, design: .rounded))
            .frame(maxWidth: .infinity, alignment: .trailing)
            .opacity(vm.notchState == .closed ? 0 : 1)
            .blur(radius: vm.notchState == .closed ? 20 : 0)
            .zIndex(2)
        }
        .foregroundColor(.gray)
        .environmentObject(vm)
    }

    private func tool(_ icon: String, _ name: String, lit: Bool = false, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Capsule().fill(.white.opacity(lit ? 0.2 : 0.08)).frame(width: 28, height: 28)
                .overlay { Image(systemName: icon).foregroundStyle(lit ? Ink.accent : .white).font(.system(size: 12, weight: .semibold)) }
        }
        .buttonStyle(.plain).help(name).accessibilityLabel(name)
    }

    func isHUDType(_ type: SneakContentType) -> Bool {
        switch type {
        case .volume, .brightness, .backlight, .mic:
            return true
        default:
            return false
        }
    }
}

#Preview {
    BoringHeader().environmentObject(BoringViewModel())
}
