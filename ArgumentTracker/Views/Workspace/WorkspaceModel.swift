// WorkspaceModel.swift
// UI state for an open round: tab, selection, link mode, zoom, filters. Kept separate from the
// saved Round so that opening and closing cards never moves the map (Technical Requirement 5).
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

@MainActor
final class WorkspaceModel: ObservableObject {
    enum Tab: String, CaseIterable, Identifiable {
        case flow = "Argument map"
        case research = "Research"
        case ballot = "Ballot"
        var id: String { rawValue }
        var systemImage: String {
            switch self {
            case .flow: return "square.grid.3x2"
            case .research: return "books.vertical"
            case .ballot: return "checkmark.seal"
            }
        }
    }

    @Published var tab: Tab = .flow
    @Published var selectedCardID: UUID?
    @Published var inspectorCardID: UUID?
    @Published var linkSourceID: UUID?
    /// nil = choose automatically (responds across sides, extends within a side).
    @Published var linkKind: CardLink.Kind?
    @Published var zoom: CGFloat = 1
    @Published var focusGroup: Int?
    @Published var droppedOnly = false
    @Published var toast: String?
    @Published var scrollRequest: UUID?
    @Published var researchCardID: UUID?
    @Published var showingPrepSheet = false
    @Published var showingNotes = false
    @Published var showingTray = false

    // Moving a card on the free-form map.
    @Published var dragCardID: UUID?
    /// Drag distance in map points (already divided by the zoom).
    @Published var dragTranslation: CGSize = .zero
    @Published var dragOverTray = false
    /// Where the decision tray button sits on screen, so a card dropped on it joins the tray.
    var trayFrame: CGRect = .zero
    /// The part of the map currently on screen, in map points. New cards land in the middle of it.
    var viewport: CGRect = CGRect(x: 0, y: 0, width: 900, height: 600)

    static let minZoom: CGFloat = 0.45
    static let maxZoom: CGFloat = 1.6

    func clampZoom(_ value: CGFloat) -> CGFloat { min(max(value, Self.minZoom), Self.maxZoom) }

    func flash(_ message: String) {
        withAnimation(.spring(duration: 0.25)) { toast = message }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.4))
            guard let self, self.toast == message else { return }
            withAnimation(.easeOut) { self.toast = nil }
        }
    }

    func filterByTopic(_ index: Int?) {
        focusGroup = index
        droppedOnly = false
        selectedCardID = nil
    }

    func open(_ id: UUID) {
        selectedCardID = id
        inspectorCardID = id
    }

    func reveal(_ id: UUID) {
        selectedCardID = id
        scrollRequest = id
    }

    func startLink(from id: UUID) {
        inspectorCardID = nil
        linkSourceID = id
        selectedCardID = id
        linkKind = nil
    }

    func cancelLink() {
        linkSourceID = nil
        linkKind = nil
    }
}

/// Card frames in map coordinates, reported by each card and read by the link layer.
@MainActor
final class FrameStore: ObservableObject {
    @Published private(set) var frames: [UUID: CGRect] = [:]

    func set(_ id: UUID, _ rect: CGRect) {
        if frames[id] != rect { frames[id] = rect }
    }
}
