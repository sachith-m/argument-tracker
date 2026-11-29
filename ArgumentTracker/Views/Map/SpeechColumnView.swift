// SpeechColumnView.swift
// One flow column per speech, with a header, its cards, and the quick-entry field.
// Cards can be long-pressed and dragged to reorder within or across columns (Interview 6).
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct SpeechColumnView: View {
    @Binding var round: Round
    let speech: Segment
    @EnvironmentObject private var ws: WorkspaceModel
    @EnvironmentObject private var frames: FrameStore
    @State private var isTargeted = false

    static let width: CGFloat = 284

    var body: some View {
        let cards = round.cards(in: speech.id)
        let isCurrent = round.currentSegment?.id == speech.id

        VStack(alignment: .leading, spacing: 10) {
            ColumnHeader(round: $round, speech: speech, cards: cards, isCurrent: isCurrent)

            if cards.isEmpty {
                Text(emptyHint)
                    .font(.inter(12))
                    .foregroundStyle(Brand.faint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(Brand.line))
            }

            ForEach(cards) { card in
                ArgumentCardView(round: $round, card: card)
                    .onGeometryChange(for: CGRect.self) { proxy in
                        proxy.frame(in: .named(FlowMapView.coordinateSpace))
                    } action: { rect in
                        frames.set(card.id, rect)
                    }
                    .draggable(card.id.uuidString) {
                        DragPreview(title: card.title, code: round.code(for: card), color: Brand.side(speech.side))
                    }
                    .dropDestination(for: String.self) { items, _ in
                        handleDrop(items, before: card.id)
                    }
            }

            QuickAddField(round: $round, speech: speech)
        }
        .padding(12)
        .frame(width: Self.width, alignment: .top)
        .frame(minHeight: 560, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(isTargeted ? Brand.accentPale : Brand.sideTint(speech.side).opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(isCurrent ? Brand.side(speech.side) : Brand.line, lineWidth: isCurrent ? 2 : 1)
        )
        .dropDestination(for: String.self) { items, _ in
            handleDrop(items, before: nil)
        } isTargeted: { isTargeted = $0 }
    }

    private var emptyHint: String {
        if let selected = round.card(ws.selectedCardID), round.speechIndex(of: selected) < (round.segmentIndex(speech.id) ?? 0) {
            return "Type below to answer \(round.code(for: selected))."
        }
        return "No arguments yet."
    }

    private func handleDrop(_ items: [String], before target: UUID?) -> Bool {
        guard let raw = items.first, let id = UUID(uuidString: raw), round.card(id) != nil, id != target else { return false }
        withAnimation(.snappy) {
            round.moveCard(id, toSpeech: speech.id, before: target)
        }
        return true
    }
}

struct DragPreview: View {
    let title: String
    let code: String
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Text(code).font(.inter(12, .bold)).foregroundStyle(color)
            Text(title).font(.inter(13, .semibold)).lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: 260)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
    }
}

struct ColumnHeader: View {
    @Binding var round: Round
    let speech: Segment
    let cards: [ArgumentCard]
    let isCurrent: Bool

    var body: some View {
        let finished = round.isFinished(speech)
        let droppedHere = cards.filter { round.status(of: $0) == .dropped }.count

        Menu {
            Button {
                if let index = round.segmentIndex(speech.id) { round.progressIndex = index }
            } label: { Label("Make this the current speech", systemImage: "play.circle") }
            Button {
                if let index = round.segmentIndex(speech.id) { round.progressIndex = index + 1 }
            } label: { Label("Mark finished", systemImage: "checkmark.circle") }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(speech.abbr)
                        .font(.inter(12, .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Brand.side(speech.side)))
                    Text(round.sideName(speech.side).uppercased())
                        .font(.inter(10, .bold))
                        .tracking(1.2)
                        .foregroundStyle(Brand.side(speech.side))
                    Spacer()
                    if isCurrent {
                        Label("Live", systemImage: "dot.radiowaves.left.and.right")
                            .font(.inter(11, .bold))
                            .foregroundStyle(Brand.side(speech.side))
                    } else if finished {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.faint)
                    }
                }
                Text(speech.name)
                    .font(.inter(15, .semibold))
                    .foregroundStyle(Brand.ink)
                HStack(spacing: 10) {
                    Label(speech.seconds.clockString, systemImage: "clock")
                    Text("\(cards.count) card\(cards.count == 1 ? "" : "s")")
                    if droppedHere > 0 {
                        HStack(spacing: 3) {
                            BrandIconView(icon: .alertTriangle, size: 11)
                            Text("\(droppedHere)")
                        }
                        .foregroundStyle(Brand.dropped)
                    }
                }
                .font(.inter(11, .semibold))
                .foregroundStyle(Brand.muted)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(speech.name) column")
    }
}

/// Quick entry at the bottom of each column (Interview 1: "if I have to tap three times to add an argument, I'll miss the next one").
/// Pressing return adds the card and keeps the keyboard up. Apple Pencil Scribble works here too.
struct QuickAddField: View {
    @Binding var round: Round
    let speech: Segment
    @EnvironmentObject private var ws: WorkspaceModel
    @State private var text = ""
    @FocusState private var focused: Bool

    private var answering: ArgumentCard? {
        guard let selected = round.card(ws.selectedCardID),
              let here = round.segmentIndex(speech.id),
              round.speechIndex(of: selected) < here else { return nil }
        return selected
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let parent = answering {
                HStack(spacing: 6) {
                    Image(systemName: "arrowshape.turn.up.left.fill")
                    Text("\(round.side(of: parent) == speech.side ? "Extends" : "Answers") \(round.code(for: parent))")
                        .lineLimit(1)
                    Spacer()
                    Button {
                        ws.selectedCardID = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Don't link the new card")
                }
                .font(.inter(11, .semibold))
                .foregroundStyle(Brand.side(speech.side))
                .padding(.horizontal, 4)
            }
            HStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Brand.side(speech.side))
                TextField("Add argument…", text: $text)
                    .font(.inter(13))
                    .focused($focused)
                    .submitLabel(.next)
                    .onSubmit(submit)
                    .autocorrectionDisabled()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(focused ? Brand.side(speech.side) : Brand.line))
        }
    }

    private func submit() {
        let parent = answering?.id
        guard let id = round.addCard(raw: text, speechID: speech.id, respondingTo: parent) else {
            focused = false
            return
        }
        text = ""
        if let parent {
            ws.flash("\(round.code(for: id)) linked to \(round.code(for: parent))")
            ws.selectedCardID = nil
        }
        // Keep the keyboard up for the next argument.
        DispatchQueue.main.async { focused = true }
    }
}
