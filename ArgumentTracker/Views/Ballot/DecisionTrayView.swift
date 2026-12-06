// DecisionTrayView.swift
// The decision tray, docked at the bottom-left of the map as one small button so it stays out of the
// way. Drag a card onto it (or use the card's menu) to mark the clashes that decide the round; tap it
// to see them. It becomes the skeleton of the written ballot (Idea: "the decision tray becomes her written ballot").
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct DecisionTrayView: View {
    @Binding var round: Round
    @EnvironmentObject private var ws: WorkspaceModel

    var body: some View {
        let count = round.decision.trayCardIDs.count
        let hot = ws.dragOverTray
        Button {
            ws.showingTray = true
        } label: {
            HStack(spacing: 8) {
                BrandIconView(icon: .gavel, size: 16)
                Text("Decision tray")
                    .opacity(hot ? 0 : 1)
                    .overlay { if hot { Text("Drop to add") } }
                    .font(.inter(13, .bold))
                Text("\(count)")
                    .font(.inter(12, .bold))
                    .foregroundStyle(hot ? Brand.accent : .white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(hot ? Color.white : Brand.accent))
            }
            .foregroundStyle(hot ? .white : Brand.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(Capsule().fill(hot ? Brand.accent : Color.white))
            .overlay(Capsule().stroke(hot ? Brand.accent : Brand.line, style: StrokeStyle(lineWidth: hot ? 2 : 1, dash: ws.dragCardID != nil && !hot ? [5, 4] : [])))
            .shadow(color: .black.opacity(0.1), radius: 12, y: 4)
            .animation(.snappy(duration: 0.15), value: hot)
        }
        .buttonStyle(.plain)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { ws.trayFrame = $0 }
        .onDisappear { ws.trayFrame = .zero }
        .accessibilityLabel("Decision tray, \(count) clash\(count == 1 ? "" : "es")")
        .popover(isPresented: $ws.showingTray, arrowEdge: .bottom) {
            TrayList(round: $round)
                .frame(width: 380)
                .environmentObject(ws)
        }
    }
}

private struct TrayList: View {
    @Binding var round: Round
    @EnvironmentObject private var ws: WorkspaceModel

    var body: some View {
        let items = round.decision.trayCardIDs.compactMap { round.card($0) }
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionLabel(text: "Clashes that decide the round")
                Spacer()
                Text("\(items.count)").font(.inter(12, .bold)).foregroundStyle(Brand.muted)
            }
            if items.isEmpty {
                Text("Drag a card onto the Decision tray button, or long-press a card and choose Add to decision tray.")
                    .font(.inter(13))
                    .foregroundStyle(Brand.muted)
            }
            ForEach(items) { card in
                HStack(spacing: 8) {
                    Text(round.code(for: card))
                        .font(.inter(12, .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Brand.side(round.side(of: card))))
                    Text(card.displayTitle)
                        .font(.inter(13, .semibold))
                        .foregroundStyle(Brand.ink)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    Button {
                        withAnimation(.snappy) { round.toggleTray(card.id) }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Brand.faint)
                    .accessibilityLabel("Remove from tray")
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    ws.showingTray = false
                    ws.reveal(card.id)
                }
            }
            Button {
                ws.showingTray = false
                ws.tab = .ballot
            } label: {
                HStack(spacing: 6) {
                    BrandIconView(icon: .gavel, size: 14)
                    Text("Write ballot")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(18)
    }
}
