//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

@MainActor
final class TabCoordinator: ObservableObject {

    struct SelectedEvent {

        let isRoot: Bool
        let isRepeat: Bool
    }

    typealias TabData = (
        item: TabItem,
        coordinator: NavigationCoordinator,
        publisher: TabItemSelectedPublisher
    )

    @Published
    var selectedTabID: String! = nil {
        didSet {
            guard let tab = tabs.first(property: \.item.id, equalTo: selectedTabID) else { return }

            tab.publisher.send(
                .init(
                    isRoot: tab.coordinator.path.isEmpty,
                    isRepeat: oldValue == selectedTabID
                )
            )
        }
    }

    @Published
    private(set) var tabs: [TabData]

    init(@ArrayBuilder<TabItem> tabs: () -> [TabItem]) {
        let tabs = tabs()
        self.tabs = tabs.map { tab in
            (tab, NavigationCoordinator(), TabItemSelectedPublisher())
        }
        self.selectedTabID = tabs.first?.id
    }

    /// Inserts a tab before the tab with `beforeID`, or at the end if that tab isn't present.
    /// Does nothing if a tab with the same id already exists.
    func insert(_ item: TabItem, before beforeID: String?) {
        guard !tabs.contains(where: { $0.item.id == item.id }) else { return }

        let newTab: TabData = (item, NavigationCoordinator(), TabItemSelectedPublisher())
        let index = tabs.firstIndex(where: { $0.item.id == beforeID }) ?? tabs.endIndex
        tabs.insert(newTab, at: index)
    }

    func route(to route: NavigationRoute) async {
        guard let tab = tabs.first(where: { $0.item.id == selectedTabID }) else { return }

        tab.coordinator.push(route)
    }
}
