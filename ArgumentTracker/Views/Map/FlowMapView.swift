// FlowMapView.swift
// Technical Requirement 5: interactive argument map. Speech columns laid out left to right
// (Interview 5: "columns, because that's how everyone learns to flow"), connected by link lines.
// Drag to pan, pinch or use the buttons to zoom. Opening a card uses a side panel, so the map
// keeps its exact scroll position and zoom while a card is open and after it closes.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct FlowMapView: View {
    @Binding var round: Round
    @EnvironmentObject private var ws: WorkspaceModel
    @EnvironmentObject private var frames: FrameStore
    @State private var position = ScrollPosition(edge: .leading)
    @State private var contentSize: CGSize = .zero
    @State private var pinchBase: CGFloat?

    static let coordinateSpace = "flow-map"

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            mapContent
                .fixedSize()
                .onGeometryChange(for: CGSize.self) { $0.size } action: { contentSize = $0 }
                .scaleEffect(ws.zoom, anchor: .topLeading)
                .frame(
                    width: max(contentSize.width * ws.zoom, 1),
                    height: max(contentSize.height * ws.zoom, 1),
                    alignment: .topLeading
                )
        }
        .scrollPosition($position)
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
                .padding(.trailing, ws.inspectorCardID == nil ? 18 : 458)
                .padding(.bottom, 96)
        }
        .onChange(of: ws.scrollRequest) { _, target in
            guard let target, let frame = frames.frames[target] else { return }
            let x = max(0, frame.midX * ws.zoom - 420)
            let y = max(0, frame.minY * ws.zoom - 140)
            withAnimation(.easeInOut(duration: 0.35)) {
                position.scrollTo(point: CGPoint(x: x, y: y))
            }
            ws.scrollRequest = nil
        }
    }

    private var mapContent: some View {
        HStack(alignment: .top, spacing: 18) {
            ForEach(round.speeches) { speech in
                SpeechColumnView(round: $round, speech: speech)
            }
            JudgeNotesColumn(round: $round)
        }
        .padding(24)
        .padding(.bottom, 140)
        .coordinateSpace(.named(Self.coordinateSpace))
        .background {
            ZStack {
                // Tapping empty map space clears the selection (and cancels link mode).
                // This sits behind the columns so taps on cards and text fields are never swallowed.
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if ws.linkSourceID != nil { ws.cancelLink() } else { ws.selectedCardID = nil }
                    }
                LinkLayer(round: round)
                    .allowsHitTesting(false)
            }
        }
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
/// extensions are dashed. When a card is selected, its whole clash is highlighted and the rest fade.
struct LinkLayer: View {
    let round: Round
    @EnvironmentObject private var frames: FrameStore
    @EnvironmentObject private var ws: WorkspaceModel

    var body: some View {
        let focus = round.threadIDs(containing: ws.selectedCardID)
        Canvas { context, _ in
            for link in round.links {
                guard let response = frames.frames[link.fromID],
                      let original = frames.frames[link.toID],
                      let responder = round.card(link.fromID) else { continue }

                let forward = response.minX >= original.maxX - 1
                let start = CGPoint(x: forward ? original.maxX : original.minX, y: original.midY)
                let end = CGPoint(x: forward ? response.minX : response.maxX, y: response.midY)
                let bend = max(40, abs(end.x - start.x) * 0.45)
                var path = Path()
                path.move(to: start)
                if forward {
                    path.addCurve(to: end,
                                  control1: CGPoint(x: start.x + bend, y: start.y),
                                  control2: CGPoint(x: end.x - bend, y: end.y))
                } else {
                    // Same column or backwards: loop out to the left.
                    let out = min(start.x, end.x) - 36
                    path.addCurve(to: end,
                                  control1: CGPoint(x: out, y: start.y),
                                  control2: CGPoint(x: out, y: end.y))
                }

                let highlighted = focus.isEmpty || (focus.contains(link.fromID) && focus.contains(link.toID))
                let color = Brand.side(round.side(of: responder)).opacity(highlighted ? 0.85 : 0.15)
                let width: CGFloat = highlighted && !focus.isEmpty ? 3 : 2
                let style = StrokeStyle(lineWidth: width, lineCap: .round,
                                        dash: link.kind == .extends ? [6, 5] : [])
                context.stroke(path, with: .color(color), style: style)

                let dot = Path(ellipseIn: CGRect(x: end.x - 4, y: end.y - 4, width: 8, height: 8))
                context.fill(dot, with: .color(color))
                let tail = Path(ellipseIn: CGRect(x: start.x - 3, y: start.y - 3, width: 6, height: 6))
                context.fill(tail, with: .color(color))
            }
        }
    }
}
