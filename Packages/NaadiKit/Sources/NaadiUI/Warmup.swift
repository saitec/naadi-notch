//
//  Warmup.swift
//  NaadiUI
//
//  The first open should be as quick as the hundredth. A moment after launch,
//  this compiles the shaders, loads the letters and draws today's pages once,
//  out of sight, so nothing is left to do when the pointer arrives.
//

import AppKit
import SwiftUI

@MainActor
public enum Warmup {
    private static var window: NSWindow?

    public static func run(_ store: NaadiStore = .shared) {
        guard window == nil, store.reading != nil else { return }
        let pages = ZStack { ForEach(NaadiPage.allCases, id: \.self) { NaadiNotchView(store: store, page: $0, openSettings: {}).frame(width: 576, height: 136) } }
        let host = NSHostingView(rootView: pages.environment(\.colorScheme, .dark))
        // Never ordered in: laying it out is enough to fill the caches.
        let hidden = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 576, height: 136), styleMask: .borderless, backing: .buffered, defer: true)
        hidden.isReleasedWhenClosed = false
        hidden.contentView = host
        host.layoutSubtreeIfNeeded()
        window = hidden
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { window?.contentView = nil }
    }
}
