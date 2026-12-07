// FlowMapView.swift
// Technical Requirement 5: interactive argument map. Cards sit freely on one big board, like
// note cards spread on a table, and are connected by link lines. Drag a card to move it, drag
// empty space to pan, pinch or use the buttons to zoom, or double-tap empty space to add a card.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct FlowMapView: View {
    @Binding var round: Round
    @EnvironmentObject private var ws: WorkspaceModel
    @State private var position = ScrollPosition(edge: .leading)
    @State private var pinchBase: CGFloat?

    static let coordinateSpace = "flow-map"

    private var boardSize: CGSize {
        let right = round.cards.map { ($0.x ?? 0) + MapLayout.cardWidth }.max() ?? 0
        let bottom = round.cards.map { ($0.y ?? 0) + MapLayout.rowStep }.max() ?? 0
        return CGSize(width: max(2400, right + 700), height: max(1600, bottom + 600))
    }

    private var visibleCards: [ArgumentCard] {
        guard ws.linkSourceID == nil, let group = ws.focusGroup else { return round.cards }
        return round.cards.filter { $0.groupIndex == group }
    }

    var body: some View {
        let size = boardSize
        ScrollView([.horizontal, .vertical]) {
            board(size: size)
                .scaleEffect(ws.zoom, anchor: .topLeading)
                .frame(width: size.width * ws.zoom, height: size.height * ws.zoom, alignment: .topLeading)
        }
        .scrollPosition($position)
        .onScrollGeometryChange(for: CGRect.self) { $0.visibleRect } action: { _, rect in
            let z = max(ws.zoom, 0.01)
            ws.viewport = CGRect(x: rect.minX / z, y: rect.minY / z, width: rect.width / z, height: rect.height / z)
        }
        .background(Brand.canvas)
        .simultaneousGesture(
            MagnifyGesture()
                .onChanged { value in
                    let base = pinchBase ?? ws.zoom
                    if pinchBase == nil { pinchBase = base }
                    ws.zoom = ws.clampZoom(base * value.magnification)
                }
                .onEnded { _ in pinchBase = nil }
        )
        .overlay(alignment: .bottomTrailing) {
            ZoomControls()
                .padding(.trailing, 18)
                .padding(.bottom, 14)
        }
        .onChange(of: ws.scrollRequest) { _, target in
            guard let target else { return }
            ws.scrollRequest = nil
            guard let card = round.card(target) else { return }
            if let group = ws.focusGroup, card.groupIndex != group { ws.focusGroup = nil }
            center(on: card)
        }
        .onChange(of: ws.focusGroup) { _, group in
            guard let group else { return }
            let cards = round.cards.filter { $0.groupIndex == group }
            let hasVisibleCard = cards.contains { card in
                let origin = origin(of: card)
                let frame = CGRect(origin: origin, size: CGSize(width: MapLayout.cardWidth, height: MapLayout.rowStep))
                return ws.viewport.intersects(frame)
            }
            if !hasVisibleCard, let first = cards.first { center(on: first) }
        }
        .accessibilityAction(named: Text("Add card")) {
            addCard(at: CGPoint(x: ws.viewport.midX, y: ws.viewport.midY))
        }
    }

    private func board(size: CGSize) -> some View {
        let cards = visibleCards
        return ZStack(alignment: .topLeading) {
            TableSurface()
                .frame(width: size.width, height: size.height)
                .contentShape(Rectangle())
                .onTapGesture(count: 2, coordinateSpace: .local) { location in
                    addCard(at: location)
                }
                .onTapGesture {
                    // A single tap on empty space only backs out of link mode.
                    if ws.linkSourceID != nil { ws.cancelLink() }
                }

            LinkLayer(round: round, visibleCardIDs: Set(cards.map(\.id)))
                .frame(width: size.width, height: size.height)
                .allowsHitTesting(false)

            ForEach(cards) { card in
                let origin = origin(of: card)
                MovableCard(round: $round, card: card)
                    .offset(x: origin.x, y: origin.y)
                    .zIndex(ws.dragCardID == card.id ? 1 : 0)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .coordinateSpace(.named(Self.coordinateSpace))
    }

    private func addCard(at location: CGPoint) {
        if ws.linkSourceID != nil {
            ws.cancelLink()
            return
        }
        let point = CGPoint(x: location.x - MapLayout.cardWidth / 2, y: location.y - 40)
        guard let id = round.addCard(raw: nil, speechID: round.defaultCardSpeechID,
                                     at: point, groupIndex: ws.focusGroup) else { return }
        ws.droppedOnly = false
        ws.open(id)
    }

    private func center(on card: ArgumentCard) {
        let origin = origin(of: card)
        let x = max(0, (origin.x + MapLayout.cardWidth / 2 - ws.viewport.width / 2) * ws.zoom)
        let y = max(0, (origin.y + MapLayout.rowStep / 2 - ws.viewport.height / 2) * ws.zoom)
        withAnimation(.easeInOut(duration: 0.35)) {
            position.scrollTo(point: CGPoint(x: x, y: y))
        }
    }

    private func origin(of card: ArgumentCard) -> CGPoint {
        var point = CGPoint(x: card.x ?? 0, y: card.y ?? 0)
        if ws.dragCardID == card.id {
            point.x += ws.dragTranslation.width
            point.y += ws.dragTranslation.height
        }
        return CGPoint(x: max(0, point.x), y: max(0, point.y))
    }
}

/// The map background: a soft dot grid, like a cutting mat, so moved cards have something to line up with.
struct TableSurface: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 40
            let dot = Color.black.opacity(0.06)
            var y: CGFloat = step
            while y < size.height {
                var x: CGFloat = step
                while x < size.width {
                    context.fill(Path(ellipseIn: CGRect(x: x - 1.2, y: y - 1.2, width: 2.4, height: 2.4)), with: .color(dot))
                    x += step
                }
                y += step
            }
        }
    }
}

/// A card that can be picked up and moved. Dropping it on the decision tray button adds it to the tray.
struct MovableCard: View {
    @Binding var round: Round
    let card: ArgumentCard
    @EnvironmentObject private var ws: WorkspaceModel
    @EnvironmentObject private var frames: FrameStore

    @GestureState private var dragging = false

    var body: some View {
        let lifted = ws.dragCardID == card.id
        ArgumentCardView(round: $round, card: card)
            .frame(width: MapLayout.cardWidth)
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .named(FlowMapView.coordinateSpace))
            } action: { rect in
                frames.set(card.id, rect)
            }
            .scaleEffect(lifted ? 1.04 : 1)
            .shadow(color: .black.opacity(lifted ? 0.22 : 0), radius: lifted ? 18 : 0, y: lifted ? 10 : 0)
            .opacity(lifted && ws.dragOverTray ? 0.6 : 1)
            .highPriorityGesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .global)
                    .updating($dragging) { _, dragging, _ in dragging = true }
                    .onChanged { value in
                        if ws.dragCardID != card.id {
                            ws.dragCardID = card.id
                            ws.selectedCardID = card.id
                        }
                        let z = max(ws.zoom, 0.01)
                        ws.dragTranslation = CGSize(width: value.translation.width / z, height: value.translation.height / z)
                        ws.dragOverTray = isOverTray(value.location)
                    }
                    .onEnded { value in
                        let z = max(ws.zoom, 0.01)
                        if isOverTray(value.location) {
                            if !round.decision.trayCardIDs.contains(card.id) {
                                round.addToTray(card.id)
                                ws.flash("Added \(round.code(for: card)) to the decision tray")
                            }
                        } else {
                            round.moveCard(card.id, to: CGPoint(x: (card.x ?? 0) + value.translation.width / z,
                                                                y: (card.y ?? 0) + value.translation.height / z))
                        }
                        resetDrag()
                    }
            )
            .onChange(of: dragging) { _, active in
                if !active && ws.dragCardID == card.id { resetDrag() }
            }
            .onDisappear {
                if ws.dragCardID == card.id { resetDrag() }
            }
    }

    private func resetDrag() {
        ws.dragCardID = nil
        ws.dragTranslation = .zero
        ws.dragOverTray = false
    }

    private func isOverTray(_ location: CGPoint) -> Bool {
        round.canJudge && !ws.trayFrame.isEmpty
            && ws.trayFrame.insetBy(dx: -12, dy: -12).contains(location)
    }
}

struct ZoomControls: View {
    @EnvironmentObject private var ws: WorkspaceModel

    var body: some View {
        VStack(spacing: 0) {
            Button { withAnimation(.snappy) { ws.zoom = ws.clampZoom(ws.zoom + 0.15) } } label: {
                Image(systemName: "plus").frame(width: 40, height: 38)
            }
            .accessibilityLabel("Zoom in")
            Divider()
            Button { withAnimation(.snappy) { ws.zoom = 1 } } label: {
                Text("\(Int((ws.zoom * 100).rounded()))%")
                    .font(.inter(11, .bold))
                    .monospacedDigit()
                    .frame(width: 40, height: 30)
            }
            .accessibilityLabel("Reset zoom")
            Divider()
            Button { withAnimation(.snappy) { ws.zoom = ws.clampZoom(ws.zoom - 0.15) } } label: {
                Image(systemName: "minus").frame(width: 40, height: 38)
            }
            .accessibilityLabel("Zoom out")
        }
        .font(.system(size: 14, weight: .semibold))
        .foregroundStyle(Brand.ink)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Brand.line))
        .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
        .frame(width: 40)
    }
}

/// Draws a curve for every link, behind the cards. Responses are colored by the responding side;
/// extensions are dashed. Lines leave from whichever edges face each other, since cards can sit
/// anywhere. When a card is selected, its whole clash is highlighted and the rest fade.
struct LinkLayer: View {
    let round: Round
    let visibleCardIDs: Set<UUID>
    @EnvironmentObject private var frames: FrameStore
    @EnvironmentObject private var ws: WorkspaceModel

    var body: some View {
        let focus = ws.focusGroup == nil ? round.threadIDs(containing: ws.selectedCardID) : []
        Canvas { context, _ in
            for link in round.links {
                guard visibleCardIDs.contains(link.fromID), visibleCardIDs.contains(link.toID),
                      let response = frames.frames[link.fromID],
                      let original = frames.frames[link.toID],
                      let responder = round.card(link.fromID) else { continue }

                let path = Self.curve(from: original, to: response)
                let highlighted = focus.isEmpty || (focus.contains(link.fromID) && focus.contains(link.toID))
                let color = Brand.side(round.side(of: responder)).opacity(highlighted ? 0.85 : 0.15)
                let width: CGFloat = highlighted && !focus.isEmpty ? 3.5 : 2.5
                let style = StrokeStyle(lineWidth: width, lineCap: .round,
                                        dash: link.kind == .extends ? [6, 5] : [])
                context.stroke(path.path, with: .color(color), style: style)

                let end = path.end
                context.fill(Path(ellipseIn: CGRect(x: end.x - 4.5, y: end.y - 4.5, width: 9, height: 9)), with: .color(color))
                let start = path.start
                context.fill(Path(ellipseIn: CGRect(x: start.x - 3, y: start.y - 3, width: 6, height: 6)), with: .color(color))
            }
        }
    }

    /// A smooth curve between the facing edges of two card frames.
    static func curve(from a: CGRect, to b: CGRect) -> (path: Path, start: CGPoint, end: CGPoint) {
        let dx = b.midX - a.midX
        let dy = b.midY - a.midY
        var path = Path()
        let start: CGPoint
        let end: CGPoint
        let c1: CGPoint
        let c2: CGPoint
        if abs(dx) >= abs(dy) * 0.6 {
            // Side by side: connect left/right edges.
            let right = dx >= 0
            start = CGPoint(x: right ? a.maxX : a.minX, y: a.midY)
            end = CGPoint(x: right ? b.minX : b.maxX, y: b.midY)
            let bend = max(40, abs(end.x - start.x) * 0.45)
            c1 = CGPoint(x: start.x + (right ? bend : -bend), y: start.y)
            c2 = CGPoint(x: end.x - (right ? bend : -bend), y: end.y)
        } else {
            // Stacked: connect top/bottom edges.
            let down = dy >= 0
            start = CGPoint(x: a.midX, y: down ? a.maxY : a.minY)
            end = CGPoint(x: b.midX, y: down ? b.minY : b.maxY)
            let bend = max(30, abs(end.y - start.y) * 0.45)
            c1 = CGPoint(x: start.x, y: start.y + (down ? bend : -bend))
            c2 = CGPoint(x: end.x, y: end.y - (down ? bend : -bend))
        }
        path.move(to: start)
        path.addCurve(to: end, control1: c1, control2: c2)
        return (path, start, end)
    }
}
