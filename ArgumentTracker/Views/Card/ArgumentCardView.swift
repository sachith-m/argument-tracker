// ArgumentCardView.swift
// A single argument card on the map. Side = colored left edge (blue/red). Topic group = colored dot.
// Dropped = pulsing amber glow with the AlertTriangle icon.
// Tap once to select, tap a selected card to open it. In link mode, tap to finish the link.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct ArgumentCardView: View {
    @Binding var round: Round
    let card: ArgumentCard
    @EnvironmentObject private var ws: WorkspaceModel

    var body: some View {
        let side = round.side(of: card)
        let status = round.status(of: card)
        let isSelected = ws.selectedCardID == card.id
        let isLinkSource = ws.linkSourceID == card.id
        let inLinkMode = ws.linkSourceID != nil
        let focus = round.threadIDs(containing: ws.selectedCardID)
        let dimmed = isDimmed(status: status, focus: focus)
        let group = round.group(of: card)
        let parents = round.outgoingLinks(card.id)
        let responseCount = round.incomingLinks(card.id).count
        let inTray = round.decision.trayCardIDs.contains(card.id)

        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Text(round.code(for: card))
                    .font(.inter(11, .bold))
                    .foregroundStyle(Brand.side(side))
                ForEach(card.tags, id: \.self) { tag in
                    TagChip(text: tag, color: Brand.ink)
                }
                Spacer(minLength: 4)
                if card.flagged {
                    BrandIconView(icon: .flag, size: 12).foregroundStyle(Brand.negative)
                }
                if inTray {
                    BrandIconView(icon: .gavel, size: 12).foregroundStyle(Brand.accent)
                }
                if let group {
                    Circle().fill(Color(hex: group.hex)).frame(width: 9, height: 9)
                        .accessibilityLabel("Group \(group.name)")
                }
            }

            Text(card.title)
                .font(.inter(14, .semibold))
                .foregroundStyle(Brand.ink)
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)

            if !card.details.isEmpty {
                Text(card.details)
                    .font(.inter(12))
                    .foregroundStyle(Brand.muted)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                if let first = parents.first {
                    Label {
                        Text("\(first.kind == .responds ? "answers" : "extends") \(round.code(for: first.toID))\(parents.count > 1 ? " +\(parents.count - 1)" : "")")
                    } icon: {
                        Image(systemName: "arrow.turn.down.right")
                    }
                }
                Spacer(minLength: 0)
                if card.hasInk {
                    Image(systemName: "pencil.tip").accessibilityLabel("Has handwritten notes")
                }
                if !card.evidence.isEmpty {
                    Label("\(card.evidence.count)", systemImage: "doc.text")
                }
                if responseCount > 0 {
                    HStack(spacing: 2) {
                        BrandIconView(icon: .gitBranch, size: 11)
                        Text("\(responseCount)")
                    }
                }
                statusBadge(status)
            }
            .font(.inter(11, .semibold))
            .foregroundStyle(Brand.faint)
        }
        .padding(.leading, 15)
        .padding(.trailing, 12)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(status == .dropped ? Color(hex: 0xFFFBEB) : Color.white)
        )
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: 14, bottomLeadingRadius: 14)
                .fill(Brand.side(side))
                .frame(width: 5)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(borderColor(status: status, selected: isSelected || isLinkSource),
                        style: StrokeStyle(lineWidth: isSelected || isLinkSource ? 2.5 : 1, dash: isLinkSource ? [6, 4] : []))
        )
        .modifier(DroppedGlow(active: status == .dropped && !dimmed))
        .shadow(color: .black.opacity(isSelected ? 0.14 : 0.05), radius: isSelected ? 10 : 3, y: isSelected ? 4 : 1)
        .opacity(dimmed ? 0.3 : 1)
        .overlay {
            if inLinkMode && !isLinkSource {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Brand.accent.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture { handleTap() }
        .contextMenu { menu(status: status, inTray: inTray) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(round.code(for: card)), \(round.sideName(side)): \(card.title). \(status.label).")
        .accessibilityHint(isSelected ? "Double tap to open" : "Double tap to select")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func isDimmed(status: CardStatus, focus: Set<UUID>) -> Bool {
        if ws.droppedOnly && status != .dropped { return true }
        if let group = ws.focusGroup, card.groupIndex != group { return true }
        if !focus.isEmpty && !focus.contains(card.id) && ws.linkSourceID == nil { return true }
        return false
    }

    private func borderColor(status: CardStatus, selected: Bool) -> Color {
        if selected { return Brand.ink }
        if status == .dropped { return Brand.dropped }
        return Brand.line
    }

    @ViewBuilder
    private func statusBadge(_ status: CardStatus) -> some View {
        switch status {
        case .dropped:
            HStack(spacing: 3) {
                BrandIconView(icon: .alertTriangle, size: 11)
                Text("Dropped")
            }
            .foregroundStyle(Brand.dropped)
        case .answered:
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Brand.success.opacity(0.8))
                .accessibilityLabel("Answered")
        case .answeredLate:
            Label("Late", systemImage: "clock.badge.checkmark")
                .foregroundStyle(Brand.muted)
        case .addressedManually:
            Image(systemName: "checkmark.circle")
                .foregroundStyle(Brand.muted)
                .accessibilityLabel("Marked addressed")
        case .pending, .finalWord:
            EmptyView()
        }
    }

    private func handleTap() {
        if let source = ws.linkSourceID {
            guard source != card.id else {
                ws.cancelLink()
                return
            }
            let result = round.link(source, card.id, kind: ws.linkKind)
            switch result {
            case .linked(let link):
                ws.flash("\(round.code(for: link.fromID)) \(link.kind == .responds ? "answers" : "extends") \(round.code(for: link.toID))")
            case .duplicate:
                ws.flash("Those cards are already linked")
            case .sameCard, .missing:
                break
            }
            ws.cancelLink()
            ws.selectedCardID = card.id
            return
        }
        if ws.selectedCardID == card.id {
            ws.open(card.id)
        } else {
            ws.selectedCardID = card.id
            if ws.inspectorCardID != nil { ws.inspectorCardID = card.id }
        }
    }

    @ViewBuilder
    private func menu(status: CardStatus, inTray: Bool) -> some View {
        Button { ws.open(card.id) } label: { Label("Open card", systemImage: "rectangle.portrait.and.arrow.right") }
        Button { ws.startLink(from: card.id) } label: { Label("Link…", systemImage: "point.topleft.down.to.point.bottomright.curvepath") }
        Button { round.toggleTray(card.id) } label: {
            Label(inTray ? "Remove from decision tray" : "Add to decision tray", systemImage: "hammer")
        }
        Button {
            if let index = round.cards.firstIndex(where: { $0.id == card.id }) { round.cards[index].flagged.toggle() }
        } label: {
            Label(card.flagged ? "Remove flag" : "Flag for later", systemImage: "flag")
        }
        if status == .dropped || card.addressedOverride {
            Button {
                if let index = round.cards.firstIndex(where: { $0.id == card.id }) { round.cards[index].addressedOverride.toggle() }
            } label: {
                Label(card.addressedOverride ? "Undo “addressed”" : "They answered it (not flowed)", systemImage: "checkmark.circle")
            }
        }
        Menu {
            Button("None") { setGroup(nil) }
            ForEach(round.groups.indices, id: \.self) { index in
                Button(round.groups[index].name) { setGroup(index) }
            }
        } label: { Label("Color group", systemImage: "circle.hexagongrid") }
        Divider()
        Button(role: .destructive) {
            withAnimation { round.deleteCard(card.id) }
        } label: { Label("Delete card", systemImage: "trash") }
    }

    private func setGroup(_ index: Int?) {
        if let i = round.cards.firstIndex(where: { $0.id == card.id }) { round.cards[i].groupIndex = index }
    }
}

/// Amber "dropped" glow that gently pulses so it is visible at a glance across the room.
struct DroppedGlow: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        if active {
            content.phaseAnimator([false, true]) { view, phase in
                view.shadow(color: Brand.dropped.opacity(phase ? 0.7 : 0.3), radius: phase ? 12 : 6)
            } animation: { _ in .easeInOut(duration: 1.3) }
        } else {
            content
        }
    }
}
