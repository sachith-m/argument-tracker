// ArgumentCardView.swift
// A single argument card on the map, styled like an index card: the colored header band shows the
// side (blue/red, gray when no speech is set). A labeled color badge shows the topic.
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
        let inTray = round.canJudge && round.decision.trayCardIDs.contains(card.id)

        let sideColor = Brand.side(side)
        VStack(alignment: .leading, spacing: 0) {
            // Colored header band, like the colored top strip of an index card.
            HStack(spacing: 6) {
                Text(round.code(for: card))
                    .font(.inter(13, .bold))
                if let speaker = card.speaker, !speaker.isEmpty {
                    Text(speaker).font(.inter(12, .semibold)).opacity(0.9).lineLimit(1)
                }
                ForEach(card.tags.prefix(2), id: \.self) { tag in
                    Text(tag)
                        .font(.inter(10, .bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .overlay(Capsule().stroke(.white.opacity(0.7)))
                }
                Spacer(minLength: 4)
                if card.flagged {
                    BrandIconView(icon: .flag, size: 12)
                }
                if inTray {
                    BrandIconView(icon: .gavel, size: 12)
                }
                Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                    .font(.system(size: 12, weight: .semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(sideColor)

            VStack(alignment: .leading, spacing: 8) {
                if let group {
                    ColorGroupBadge(group: group)
                }
                Text(card.displayTitle)
                    .font(.inter(15, .semibold))
                    .foregroundStyle(Brand.ink)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                if !parents.isEmpty || responseCount > 0 || status == .dropped || status == .answeredLate {
                    HStack(spacing: 8) {
                        if let first = parents.first {
                            Text("\(first.kind == .responds ? "answers" : "extends") \(round.code(for: first.toID))\(parents.count > 1 ? " +\(parents.count - 1)" : "")")
                                .foregroundStyle(Brand.muted)
                        }
                        Spacer(minLength: 0)
                        if responseCount > 0 {
                            HStack(spacing: 2) {
                                BrandIconView(icon: .gitBranch, size: 11)
                                Text("\(responseCount)")
                            }
                            .foregroundStyle(Brand.muted)
                            .accessibilityLabel("\(responseCount) responses")
                        }
                        statusBadge(status)
                    }
                    .font(.inter(11, .semibold))
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(IndexCardLines())
        }
        .background(status == .dropped ? Color(hex: 0xFFF7E0) : Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(borderColor(status: status, selected: isSelected || isLinkSource, side: sideColor),
                        style: StrokeStyle(lineWidth: isSelected || isLinkSource || status == .dropped ? 3 : 1.5, dash: isLinkSource ? [6, 4] : []))
        )
        .modifier(DroppedGlow(active: status == .dropped && !dimmed))
        .shadow(color: .black.opacity(isSelected ? 0.18 : 0.08), radius: isSelected ? 12 : 4, y: isSelected ? 5 : 2)
        .opacity(dimmed ? 0.25 : 1)
        .overlay {
            if inLinkMode && !isLinkSource {
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Brand.accent.opacity(0.6), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .onTapGesture { handleTap() }
        .contextMenu { menu(status: status, inTray: inTray) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(round.code(for: card)), \(round.sideName(side)): \(card.displayTitle). \(status.label). \(group.map { "Topic: \($0.displayName)." } ?? "")")
        .accessibilityHint(isSelected ? "Double tap to open" : "Double tap to select")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func isDimmed(status: CardStatus, focus: Set<UUID>) -> Bool {
        if ws.linkSourceID != nil { return false }
        if ws.droppedOnly { return status != .dropped }
        if ws.focusGroup != nil { return false }
        if !focus.isEmpty && !focus.contains(card.id) { return true }
        return false
    }

    private func borderColor(status: CardStatus, selected: Bool, side: Color) -> Color {
        if selected { return Brand.ink }
        if status == .dropped { return Brand.dropped }
        return side.opacity(0.45)
    }

    @ViewBuilder
    private func statusBadge(_ status: CardStatus) -> some View {
        switch status {
        case .dropped:
            HStack(spacing: 3) {
                BrandIconView(icon: .alertTriangle, size: 11)
                Text("Dropped")
            }
            .font(.inter(11, .bold))
            .foregroundStyle(Color(hex: 0x78350F))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(Brand.dropped))
        case .answeredLate:
            Label("Late", systemImage: "clock.badge.checkmark")
                .foregroundStyle(Brand.muted)
        case .answered, .addressedManually, .pending, .finalWord, .unassigned:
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
        if round.canJudge {
            Button { round.toggleTray(card.id) } label: {
                Label(inTray ? "Remove from decision tray" : "Add to decision tray", systemImage: "hammer")
            }
        }
        if let index = card.groupIndex, round.groups.indices.contains(index) {
            Button("Show this topic", systemImage: "line.3.horizontal.decrease.circle") {
                withAnimation(.snappy) { ws.filterByTopic(index) }
            }
        }
        let manuallyDropped = card.droppedOverride == true
        if manuallyDropped || status != .dropped {
            Button {
                round.toggleDroppedOverride(for: card.id)
            } label: {
                Label(manuallyDropped ? "Undo manual drop" : "Mark as dropped",
                      systemImage: manuallyDropped ? "arrow.uturn.backward" : "exclamationmark.triangle")
            }
        }
        if !manuallyDropped && (status == .dropped || card.addressedOverride) {
            Button {
                if let index = round.cards.firstIndex(where: { $0.id == card.id }) { round.cards[index].addressedOverride.toggle() }
            } label: {
                Label(card.addressedOverride ? "Undo “addressed”" : "They answered it (not flowed)", systemImage: "checkmark.circle")
            }
        }
        Menu {
            Button {
                if let index = round.cards.firstIndex(where: { $0.id == card.id }) { round.cards[index].flagged.toggle() }
            } label: {
                Label(card.flagged ? "Remove flag" : "Flag for later", systemImage: "flag")
            }
            Menu {
                Button("None") { setGroup(nil) }
                ForEach(round.groups.indices, id: \.self) { index in
                    Button(round.groups[index].displayName) { setGroup(index) }
                }
            } label: { Label("Color group", systemImage: "circle.hexagongrid") }
            Menu {
                SpeechMenuItems(round: $round, cardID: card.id)
            } label: { Label("Speech", systemImage: "person.wave.2") }
        } label: { Label("More", systemImage: "ellipsis.circle") }
        Divider()
        Button(role: .destructive) {
            withAnimation { round.deleteCard(card.id) }
        } label: { Label("Delete card", systemImage: "trash") }
    }

    private func setGroup(_ index: Int?) {
        if let i = round.cards.firstIndex(where: { $0.id == card.id }) { round.cards[i].groupIndex = index }
    }
}

/// Menu rows for setting a card's speech straight from the map.
struct SpeechMenuItems: View {
    @Binding var round: Round
    let cardID: UUID

    var body: some View {
        let current = round.card(cardID)?.speechID
        Button {
            round.setSpeech(nil, for: cardID)
        } label: {
            if current == nil { Label("No speech", systemImage: "checkmark") } else { Text("No speech") }
        }
        ForEach(round.speeches) { speech in
            Button {
                round.setSpeech(speech.id, for: cardID)
            } label: {
                let text = "\(speech.abbr) · \(speech.name)"
                if current == speech.id { Label(text, systemImage: "checkmark") } else { Text(text) }
            }
        }
    }
}

/// Faint ruled lines behind a card's text, like a paper index card.
struct IndexCardLines: View {
    var body: some View {
        Canvas { context, size in
            var y: CGFloat = 30
            while y < size.height {
                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(Color(hex: 0x93C5FD).opacity(0.22)))
                y += 20
            }
        }
        .allowsHitTesting(false)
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
