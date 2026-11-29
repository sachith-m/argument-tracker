// ArgumentTrackerApp.swift
// Entry point. iPad app built with Swift + SwiftUI (Technical Requirement 1).
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

@main
struct ArgumentTrackerApp: App {
    @StateObject private var store = AppStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        FontRegistry.registerAll()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.light)
                .tint(Brand.accent)
        }
        .onChange(of: scenePhase) { _, phase in
            // Flush the debounced autosave whenever the app leaves the foreground.
            if phase != .active { store.saveNow() }
        }
    }
}

enum Route: Hashable {
    case round(UUID)
    case styleGuide
    case helloWorld
}

struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @State private var path: [Route] = []

    var body: some View {
        NavigationStack(path: $path) {
            LibraryView(path: $path)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .round(let id):
                        WorkspaceView(roundID: id)
                    case .styleGuide:
                        HelloStylesView()
                    case .helloWorld:
                        HelloWorldView()
                    }
                }
        }
    }
}
