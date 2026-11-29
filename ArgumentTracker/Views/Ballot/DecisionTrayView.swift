// DecisionTrayView.swift
// The decision tray docked under the map. Drag (long-press) decisive cards into it;
// it becomes the skeleton of the written ballot (Idea: "the decision tray becomes her written ballot").
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct DecisionTrayView: View {
    @Binding var round: Round
    @EnvironmentObject private var ws: WorkspaceModel
    @State private var targeted = false

    var body: some View {
        let items = round.decision.trayCardIDs.compactMap { round.card($0) }
        HStack(spacing: 14) {
            HStack(spacing: 8) {
                BrandIconView(icon: .gavel, size: 18)
                    .foregroundStyle(Brand.accent)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Decision tray").font(.inter(13, .bold)).foregroundStyle(Brand.ink)
                    Text("\(items.count) clash\(items.count == 1 ? "" : "es")").font(.inter(11)).foregroundStyle(Brand.muted)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    if items.isEmpty {
                        Text(targeted ? "Drop to add" : "Long-press a card and drag it here to mark the clashes that decide the round")
                            .font(.inter(12))
                            .foregroundStyle(targeted ? Brand.accent : Brand.faint)
                            .padding(.vertical, 8)
                    }
                    ForEach(items) { card in
                        HStack(spacing: 6) {
                            Text(round.code(for: card))
                                .font(.inter(11, .bold))
                                .foregroundStyle(Brand.side(round.side(of: card)))
                            Text(card.title)
                                .font(.inter(12, .semibold))
                                .foregroundStyle(Brand.ink)
                                .lineLimit(1)
                                .frame(maxWidth: 200, alignment: .leading)
                            Button {
                                withAnimation(.snappy) { round.toggleTray(card.id) }
                            } label: {
                                Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(Brand.faint)
                            .accessibilityLabel("Remove from tray")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Brand.sideTint(round.side(of: card))))
                        .onTapGesture { ws.reveal(card.id) }
                    }
                }
            }

            Button {
                ws.tab = .ballot
            } label: {
                Text("Write ballot")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 18).fill(.white.opacity(0.96)))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(targeted ? Brand.accent : Brand.line, style: StrokeStyle(lineWidth: targeted ? 2 : 1, dash: targeted ? [6, 4] : []))
        )
        .shadow(color: .black.opacity(0.1), radius: 14, y: 4)
        .padding(.trailing, ws.inspectorCardID == nil ? 70 : 510)
        .dropDestination(for: String.self) { strings, _ in
            guard let raw = strings.first, let id = UUID(uuidString: raw), round.card(id) != nil else { return false }
            withAnimation(.snappy) { round.addToTray(id) }
            ws.flash("Added \(round.code(for: id)) to the decision tray")
            return true
        } isTargeted: { targeted = $0 }
    }
}
