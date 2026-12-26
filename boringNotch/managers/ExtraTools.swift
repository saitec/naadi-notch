//
//  ExtraTools.swift
//  boringNotch
//
//  Two small extras that upstream doesn't have: choosing the speakers, and
//  keeping the screen awake. Neither does anything until its button is pressed.
//

import AppKit
import CoreAudio
import IOKit.pwr_mgt
import SwiftUI

/// Everything sound can come out of right now, AirPlay included once it is in use.
enum SoundOutputs {
    struct Output {
        let id: AudioDeviceID
        let name: String
        let transport: UInt32

        var icon: String {
            switch transport {
            case kAudioDeviceTransportTypeAirPlay: "airplayaudio"
            case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: "headphones"
            case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort: "display"
            case kAudioDeviceTransportTypeBuiltIn: "laptopcomputer"
            default: "hifispeaker.fill"
            }
        }
    }

    private static let system = AudioObjectID(kAudioObjectSystemObject)

    private static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func number(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> UInt32 {
        var address = address(selector), value: UInt32 = 0, size = UInt32(MemoryLayout<UInt32>.size)
        AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value)
        return value
    }

    private static func name(_ device: AudioDeviceID) -> String? {
        var address = address(kAudioObjectPropertyName), size = UInt32(MemoryLayout<CFString?>.size)
        var value: Unmanaged<CFString>?
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    static func all() -> [Output] {
        var list = address(kAudioHardwarePropertyDevices), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &list, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &list, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap { id in
            var streams = address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput), bytes: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &bytes) == noErr, bytes > 0,
                  number(id, kAudioDevicePropertyIsHidden) == 0, let name = name(id) else { return nil }
            return Output(id: id, name: name, transport: number(id, kAudioDevicePropertyTransportType))
        }
    }

    static var current: AudioDeviceID { number(system, kAudioHardwarePropertyDefaultOutputDevice) }

    static func use(_ id: AudioDeviceID) {
        var address = address(kAudioHardwarePropertyDefaultOutputDevice), id = id
        AudioObjectSetPropertyData(system, &address, 0, nil, UInt32(MemoryLayout<AudioDeviceID>.size), &id)
    }
}

/// The menu under the speaker button.
@MainActor
final class SpeakerMenu: NSObject {
    static let shared = SpeakerMenu()

    /// Blocks until the menu closes, so the caller can keep the notch open around it.
    func show() {
        let menu = NSMenu(), current = SoundOutputs.current
        menu.addItem(.sectionHeader(title: "Play sound on"))
        for output in SoundOutputs.all() {
            let item = NSMenuItem(title: output.name, action: #selector(pick), keyEquivalent: "")
            item.target = self
            item.tag = Int(output.id)
            item.state = output.id == current ? .on : .off
            item.image = NSImage(systemSymbolName: output.icon, accessibilityDescription: nil)
            menu.addItem(item)
        }
        menu.addItem(.separator())
        for (title, pane) in [("Find AirPlay Speakers…", "com.apple.Sound-Settings.extension"), ("Mirror This Screen…", "com.apple.Displays-Settings.extension")] {
            let item = NSMenuItem(title: title, action: #selector(openPane), keyEquivalent: "")
            item.target = self
            item.representedObject = pane
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    @objc private func pick(_ item: NSMenuItem) { SoundOutputs.use(AudioDeviceID(item.tag)) }

    @objc private func openPane(_ item: NSMenuItem) {
        guard let pane = item.representedObject as? String, let url = URL(string: "x-apple.systempreferences:" + pane) else { return }
        NSWorkspace.shared.open(url)
    }
}

/// Holds the display awake while on. macOS lets go of it by itself if the app quits.
@MainActor
final class Awake: ObservableObject {
    static let shared = Awake()
    private var assertion = IOPMAssertionID(0)

    @Published var isOn = false {
        didSet {
            guard isOn != oldValue else { return }
            if isOn {
                if IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                               "Naadi Notch is keeping the screen awake" as CFString, &assertion) != kIOReturnSuccess { isOn = false }
            } else {
                IOPMAssertionRelease(assertion)
            }
        }
    }
}
