//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Combine
import SwiftUI

@MainActor
final class NavigationCoordinator: ObservableObject {

    struct PresentedRoute: Identifiable {

        /// Stable across `replace(_:with:)` so the presentation stays up while its route changes
        let id: UUID
        let route: NavigationRoute
        let coordinator: NavigationCoordinator

        init(
            id: UUID = UUID(),
            route: NavigationRoute,
            coordinator: NavigationCoordinator
        ) {
            self.id = id
            self.route = route
            self.coordinator = coordinator
        }
    }

    /// The coordinator presenting this one, if any
    private(set) weak var parent: NavigationCoordinator?

    private var playbackObservation: AnyCancellable?

    @Published
    var path: [NavigationRoute] = []

    @Published
    var presentedSheet: PresentedRoute?
    @Published
    var presentedFullScreen: PresentedRoute?

    func push(
        _ route: NavigationRoute
    ) {
        #if os(tvOS)
        if let presentedCoordinator = presentedFullScreen?.coordinator ?? presentedSheet?.coordinator {
            presentedCoordinator.push(route)
            return
        }

        switch route.transitionStyle {
        case .push, .sheet:
            presentedSheet = .init(
                route: route,
                coordinator: makeChild()
            )

        case .fullscreen:
            presentedFullScreen = .init(
                route: route,
                coordinator: makeChild()
            )
        }
        #else
        switch route.transitionStyle {
        case .push:
            path.append(route)

        case .sheet:
            presentedSheet = .init(
                route: route,
                coordinator: makeChild()
            )

        case .fullscreen:
            withAnimation {
                presentedFullScreen = .init(
                    route: route,
                    coordinator: makeChild()
                )
            }
        }
        #endif
    }

    /// Replaces the route with the given id, if it is the route this coordinator is currently showing.
    ///
    /// On tvOS, pushed routes are presented by the parent coordinator, so the parent's
    /// presentation is swapped while keeping its identity and this coordinator.
    @discardableResult
    func replace(
        _ id: String,
        with route: NavigationRoute
    ) -> Bool {
        var transaction = Transaction()
        transaction.disablesAnimations = true

        return withTransaction(transaction) {
            #if os(tvOS)
            guard let parent,
                  let presented = parent.presentedSheet,
                  presented.coordinator === self,
                  presented.route.id == id
            else { return false }

            parent.presentedSheet = .init(
                id: presented.id,
                route: route,
                coordinator: self
            )
            #else
            guard path.last?.id == id else { return false }

            path[path.index(before: path.endIndex)] = route
            #endif

            return true
        }
    }

    /// While the session plays through its queue, keep the item route this coordinator
    /// is showing on the episode currently playing.
    ///
    /// Only episode routes are followed, so playback started from a season or series
    /// returns to that page.
    func followPlayback(of session: MediaSession) {
        var currentItem = session.item

        playbackObservation = session.core
            .statePublisher
            .sink { [weak self, weak session] state in
                guard let self, let session else { return }

                switch state {
                case .preparing, .playback:
                    let newItem = session.item

                    guard newItem.id != currentItem.id else { return }

                    defer { currentItem = newItem }

                    guard currentItem.type == .episode,
                          newItem.type == .episode,
                          currentItem.seriesID == newItem.seriesID,
                          let currentID = currentItem.id
                    else { return }

                    replace("item-\(currentID)", with: .item(item: newItem))

                case .error, .stopped:
                    playbackObservation = nil

                case .initial, .loadingItem:
                    break
                }
            }
    }

    private func makeChild() -> NavigationCoordinator {
        let child = NavigationCoordinator()
        child.parent = self
        return child
    }
}
