// BallotView.swift
// The ballot: pick a winner, rank the decisive clashes from the tray, review dropped arguments,
// and edit a drafted RFD (Interview 4: ballots take 10–15 minutes; Interview 2: novices want to
// see exactly which arguments mattered).
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI
import UIKit

struct BallotView: View {
    @Binding var round: Round
    @EnvironmentObject private var ws: WorkspaceModel
    @State private var confirmOverwrite = false

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    winnerPicker
                    clashes
                    droppedSummary
                    stats
                }
                .padding(.vertical, 22)
                .padding(.leading, 24)
            }
            rfdPanel
                .frame(width: 460)
                .padding(.vertical, 22)
                .padding(.trailing, 24)
        }
        .confirmationDialog("Replace your RFD with a new draft?", isPresented: $confirmOverwrite, titleVisibility: .visible) {
            Button("Replace draft", role: .destructive) { round.decision.rfd = RFDGenerator.generate(for: round) }
        } message: {
            Text("Your edits to the current RFD text will be lost.")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(text: round.tournament.isEmpty ? round.format.name : round.tournament)
            Text("Ballot").font(.display(32)).foregroundStyle(Brand.ink)
            Text(round.resolution).font(.inter(14)).foregroundStyle(Brand.muted)
            if !round.isComplete, let current = round.currentSegment {
                Label("The round is still live (\(current.name)). Dropped arguments may change.", systemImage: "info.circle")
                    .font(.inter(12, .semibold))
                    .foregroundStyle(Brand.dropped)
                    .padding(.top, 4)
            }
        }
    }

    private var winnerPicker: some View {
        Panel {
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel(text: "Winner")
                HStack(spacing: 12) {
                    ForEach(Side.allCases) { side in
                        let chosen = round.decision.winner == side
                        Button {
                            round.decision.winner = chosen ? nil : side
                            round.touch()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(round.sideName(side)).font(.inter(16, .bold))
                                    Text(round.teamName(side)).font(.inter(12))
                                }
                                Spacer()
                            }
                            .foregroundStyle(chosen ? .white : Brand.side(side))
                            .padding(14)
                            .frame(maxWidth: .infinity)
                            .background(RoundedRectangle(cornerRadius: 14).fill(chosen ? Brand.side(side) : Brand.sideTint(side)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var clashes: some View {
        let threads = RFDGenerator.threads(for: round)
        return Panel {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionLabel(text: "Decisive clashes")
                    Spacer()
                    if threads.isEmpty {
                        Button("Suggest clashes") { suggestClashes() }
                            .font(.inter(12, .semibold))
                    }
                }
                if threads.isEmpty {
                    Text("Drag cards into the decision tray on the map, or add them from a card's menu. Each card brings its whole thread.")
                        .font(.inter(13)).foregroundStyle(Brand.muted)
                }
                ForEach(Array(round.decision.trayCardIDs.enumerated()), id: \.element) { index, id in
                    if round.card(id) != nil {
                        ClashRow(round: round, rank: index + 1, cardID: id) { offset in
                            withAnimation(.snappy) { round.moveTrayItem(from: index, by: offset) }
                        } onRemove: {
                            withAnimation(.snappy) { round.toggleTray(id) }
                        } onReveal: {
                            ws.tab = .flow
                            ws.reveal(id)
                        }
                    }
                }
            }
        }
    }

    private var droppedSummary: some View {
        Panel {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    BrandIconView(icon: .alertTriangle, size: 14).foregroundStyle(Brand.dropped)
                    SectionLabel(text: "Dropped arguments")
                }
                HStack(alignment: .top, spacing: 16) {
                    ForEach(Side.allCases) { side in
                        let dropped = round.droppedCards(belongingTo: side.opponent)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(round.sideName(side)) dropped \(dropped.count)")
                                .font(.inter(13, .bold))
                                .foregroundStyle(Brand.side(side))
                            if dropped.isEmpty {
                                Text("Nothing").font(.inter(12)).foregroundStyle(Brand.faint)
                            }
                            ForEach(dropped) { card in
                                HStack(alignment: .top, spacing: 6) {
                                    Text(round.code(for: card)).font(.inter(11, .bold)).foregroundStyle(Brand.side(round.side(of: card)))
                                    Text(card.displayTitle).font(.inter(12)).foregroundStyle(Brand.ink)
                                }
                                .contextMenu {
                                    Button("Add to decision tray") { round.addToTray(card.id) }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }

    private var stats: some View {
        let answered = round.cards.filter { [.answered, .answeredLate, .addressedManually].contains(round.status(of: $0)) }.count
        let considered = round.cards.filter { ![.finalWord, .pending, .unassigned].contains(round.status(of: $0)) }.count
        return HStack(spacing: 12) {
            statTile("\(round.cards.count)", "arguments flowed")
            statTile("\(round.links.count)", "links drawn")
            statTile(considered == 0 ? "–" : "\(Int(Double(answered) / Double(considered) * 100))%", "answered on time or late")
            statTile("\(round.cards.filter(\.hasInk).count)", "cards with handwriting")
        }
    }

    private func statTile(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.display(24)).foregroundStyle(Brand.ink)
            Text(label).font(.inter(11)).foregroundStyle(Brand.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Brand.line))
    }

    private var rfdPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionLabel(text: "Reason for decision")
                Spacer()
                if let submitted = round.decision.submittedAt {
                    Label("Submitted \(submitted.formatted(date: .omitted, time: .shortened))", systemImage: "checkmark.seal.fill")
                        .font(.inter(12, .semibold))
                        .foregroundStyle(Brand.success)
                }
            }
            TextEditor(text: $round.decision.rfd)
                .font(.inter(14))
                .foregroundStyle(Brand.ink)
                .scrollContentBackground(.hidden)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.white))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Brand.line))
                .overlay(alignment: .topLeading) {
                    if round.decision.rfd.isEmpty {
                        Text("Pick a winner and add clashes, then tap Draft RFD. You can edit everything.")
                            .font(.inter(14))
                            .foregroundStyle(Brand.faint)
                            .padding(18)
                            .allowsHitTesting(false)
                    }
                }
            HStack(spacing: 8) {
                Button {
                    if round.decision.rfd.isEmpty { round.decision.rfd = RFDGenerator.generate(for: round) } else { confirmOverwrite = true }
                } label: {
                    Label("Draft RFD", systemImage: "wand.and.rays")
                }
                .buttonStyle(SecondaryButtonStyle())

                Button {
                    UIPasteboard.general.string = ballotText
                    ws.flash("Ballot copied")
                } label: { Label("Copy", systemImage: "doc.on.doc") }
                .buttonStyle(SecondaryButtonStyle())

                ShareLink(item: ballotText) { Label("Share", systemImage: "square.and.arrow.up") }
                    .buttonStyle(SecondaryButtonStyle())

                Spacer()

                Button {
                    if round.decision.submittedAt == nil {
                        round.decision.submittedAt = Date()
                        ws.flash("Ballot submitted")
                    } else {
                        round.decision.submittedAt = nil
                    }
                } label: {
                    HStack(spacing: 6) {
                        BrandIconView(icon: .gavel, size: 14)
                        Text(round.decision.submittedAt == nil ? "Submit" : "Reopen")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(round.decision.winner == nil)
                .opacity(round.decision.winner == nil ? 0.5 : 1)
            }
        }
    }

    private var ballotText: String {
        var lines = ["\(round.title) — \(round.format.name)", round.resolution]
        if !round.judge.isEmpty { lines.append("Judge: \(round.judge)") }
        lines.append("\(round.sideName(.one)): \(round.teamName(.one)) vs \(round.sideName(.two)): \(round.teamName(.two))")
        lines.append("")
        lines.append(round.decision.rfd.isEmpty ? RFDGenerator.generate(for: round) : round.decision.rfd)
        return lines.joined(separator: "\n")
    }

    /// Picks the three largest threads as a starting point.
    private func suggestClashes() {
        var seen = Set<UUID>()
        var threads: [[ArgumentCard]] = []
        for card in round.cards where !seen.contains(card.id) {
            let thread = round.thread(containing: card.id)
            thread.forEach { seen.insert($0.id) }
            if thread.count > 1 { threads.append(thread) }
        }
        threads.sort { $0.count > $1.count }
        withAnimation(.snappy) {
            for thread in threads.prefix(3) {
                if let root = thread.first { round.addToTray(root.id) }
            }
        }
    }
}

struct ClashRow: View {
    let round: Round
    let rank: Int
    let cardID: UUID
    var onMove: (Int) -> Void
    var onRemove: () -> Void
    var onReveal: () -> Void

    var body: some View {
        let thread = round.thread(containing: cardID)
        HStack(alignment: .top, spacing: 12) {
            Text("\(rank)")
                .font(.display(22))
                .foregroundStyle(Brand.faint)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(thread.enumerated()), id: \.element.id) { index, card in
                            if index > 0 {
                                Image(systemName: "arrow.right").font(.system(size: 10, weight: .bold)).foregroundStyle(Brand.faint)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 4) {
                                    Text(round.code(for: card)).font(.inter(11, .bold))
                                    if round.status(of: card) == .dropped {
                                        BrandIconView(icon: .alertTriangle, size: 10).foregroundStyle(Brand.dropped)
                                    }
                                }
                                .foregroundStyle(Brand.side(round.side(of: card)))
                                Text(card.displayTitle)
                                    .font(.inter(12))
                                    .foregroundStyle(Brand.ink)
                                    .lineLimit(2)
                                    .frame(width: 150, alignment: .leading)
                            }
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Brand.sideTint(round.side(of: card))))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(card.id == cardID ? Brand.ink.opacity(0.4) : .clear))
                        }
                    }
                }
                HStack(spacing: 14) {
                    Button("Show on map", action: onReveal)
                    Button { onMove(-1) } label: { Image(systemName: "arrow.up") }.accessibilityLabel("Rank higher")
                    Button { onMove(1) } label: { Image(systemName: "arrow.down") }.accessibilityLabel("Rank lower")
                    Button("Remove", role: .destructive, action: onRemove)
                }
                .font(.inter(12, .semibold))
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Brand.paper))
    }
}
