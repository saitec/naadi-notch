//
//  TabSelectionView.swift
//  boringNotch
//
//  Created by Hugo Persson on 2024-08-25.
//

import Defaults
import NaadiUI
import SwiftUI

struct TabModel: Identifiable {
    let id = UUID()
    let label: String
    let icon: String
    let view: NotchViews
}

let tabs = [
    TabModel(label: "Today", icon: "moon.stars.fill", view: .naadi),
    TabModel(label: "Birth chart", icon: "square.split.diagonal.2x2.fill", view: .chart),
    TabModel(label: "Timings", icon: "tray.fill", view: .tactical),
    TabModel(label: "Music", icon: "music.note", view: .home),
    TabModel(label: "Shelf", icon: "folder.fill", view: .shelf)
]

struct TabSelectionView: View {
    @ObservedObject var coordinator = BoringViewCoordinator.shared
    @Default(.boringShelf) private var shelfEnabled

    var body: some View {
        Picker("Page", selection: $coordinator.currentView.animation(.smooth)) {
            ForEach(tabs.filter { shelfEnabled || $0.view != .shelf }) { tab in
                Image(systemName: tab.icon).help(tab.label).accessibilityLabel(tab.label).tag(tab.view)
            }
        }
        .pickerStyle(.segmented).labelsHidden().fixedSize().alwaysActive()
    }
}

#Preview {
    BoringHeader().environmentObject(BoringViewModel())
}
