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
    let label: String
    let icon: String
    let view: NotchViews
    var id: String { label }
}

struct TabSelectionView: View {
    @ObservedObject var coordinator = BoringViewCoordinator.shared
    @Default(.boringShelf) private var shelf
    @Default(.musicExtra) private var music
    @Default(.showCalendar) private var calendar
    @Default(.showMirror) private var mirror

    /// Naadi's three pages, then whatever has been turned on.
    private var tabs: [TabModel] {
        var tabs = [TabModel(label: "Today", icon: "moon.stars.fill", view: .naadi),
                    TabModel(label: "Chart", icon: "square.split.diagonal.2x2.fill", view: .chart),
                    TabModel(label: "Timings", icon: "clock.fill", view: .tactical)]
        if music { tabs.append(TabModel(label: "Music", icon: "music.note", view: .home)) }
        else if calendar { tabs.append(TabModel(label: "Calendar", icon: "calendar", view: .home)) }
        else if mirror { tabs.append(TabModel(label: "Mirror", icon: "web.camera", view: .home)) }
        if shelf { tabs.append(TabModel(label: "Shelf", icon: "tray.and.arrow.down.fill", view: .shelf)) }
        return tabs
    }

    var body: some View {
        GlowTabs(tabs.map { ($0.view, $0.icon, $0.label) }, picked: Binding(get: { coordinator.currentView }, set: { coordinator.currentView = $0 }))
        .alwaysActive()
    }
}

#Preview {
    BoringHeader().environmentObject(BoringViewModel())
}
