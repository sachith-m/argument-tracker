// LibraryView.swift
// Saved rounds (the "Saved maps" page from the Figma prototype), new-round setup, and style guide entry points.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var store: AppStore
    @Binding var path: [Route]
    @State private var showingNewRound = false
    @State private var pendingDelete: Round?

    private var sortedRounds: [Round] { store.rounds.sorted { $0.updatedAt > $1.updatedAt } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header

                if sortedRounds.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 18)], spacing: 18) {
                        ForEach(sortedRounds) { round in
                            Button {
                                path.append(.round(round.id))
                            } label: {
                                RoundTile(round: round)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button {
                                    if let copy = store.duplicate(round.id) { path.append(.round(copy.id)) }
                                } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                                Button(role: .destructive) {
                                    pendingDelete = round
                                } label: { Label("Delete round", systemImage: "trash") }
                            }
                        }
                    }
                }

                footer
            }
            .padding(.horizontal, 36)
            .padding(.vertical, 28)
        }
        .background(Brand.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showingNewRound) {
            NewRoundSheet { round in
                store.add(round)
                path.append(.round(round.id))
            }
        }
        .confirmationDialog(
            "Delete “\(pendingDelete?.title ?? "")”?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Delete round", role: .destructive) {
                if let id = pendingDelete?.id { store.delete(id) }
                pendingDelete = nil
            }
        } message: {
            Text("Its cards, links, handwriting and ballot will be removed from this iPad.")
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            LogoMark(size: 48)
            VStack(alignment: .leading, spacing: 4) {
                SectionLabel(text: "Argument Tracker")
                Text("Your rounds")
                    .font(.display(34))
                    .foregroundStyle(Brand.ink)
            }
            Spacer()
            Menu {
                Button { path.append(.helloWorld) } label: { Label("Hello World", systemImage: "hand.wave") }
                Button { path.append(.styleGuide) } label: { Label("Style guide", systemImage: "paintpalette") }
            } label: {
                Label("Style guide", systemImage: "paintpalette")
            }
            .buttonStyle(SecondaryButtonStyle())
            Button {
                showingNewRound = true
            } label: {
                Label("New round", systemImage: "plus")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    private var emptyState: some View {
        Panel {
            VStack(alignment: .leading, spacing: 10) {
                Text("No rounds yet").font(.display(22))
                Text("Start a round to flow it, or load the demo quarterfinal to explore every feature.")
                    .font(.inter(14)).foregroundStyle(Brand.muted)
                HStack {
                    Button("New round") { showingNewRound = true }.buttonStyle(PrimaryButtonStyle())
                    Button("Load demo round") {
                        let demo = store.restoreDemo()
                        path.append(.round(demo.id))
                    }.buttonStyle(SecondaryButtonStyle())
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 14) {
            Image(systemName: "checkmark.icloud").foregroundStyle(Brand.success)
            Text(saveText)
                .font(.inter(12))
                .foregroundStyle(Brand.muted)
            Spacer()
            Button {
                let demo = store.restoreDemo()
                path.append(.round(demo.id))
            } label: {
                Label("Add demo round", systemImage: "sparkles")
            }
            .buttonStyle(SecondaryButtonStyle())
        }
    }

    private var saveText: String {
        if let error = store.saveError { return "Autosave failed: \(error)" }
        return "Everything autosaves on this iPad and works offline. \(store.rounds.count) round\(store.rounds.count == 1 ? "" : "s"), \(store.research.count) research file\(store.research.count == 1 ? "" : "s")."
    }
}

/// App mark: a small stack of note cards (red and blue behind, a white index card in front),
/// the same picture as the app icon. The metaphor: flowing a round is laying out note cards.
struct LogoMark: View {
    var size: CGFloat = 36
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.26)
            .fill(Brand.charcoal)
            .frame(width: size, height: size)
            .overlay {
                ZStack {
                    card(Brand.negative).rotationEffect(.degrees(-14)).offset(x: -size * 0.05, y: -size * 0.04)
                    card(Brand.affirmative).rotationEffect(.degrees(8)).offset(x: size * 0.05, y: -size * 0.02)
                    frontCard.offset(y: size * 0.07)
                }
            }
            .accessibilityHidden(true)
    }

    private func card(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: size * 0.05)
            .fill(color)
            .frame(width: size * 0.6, height: size * 0.42)
    }

    private var frontCard: some View {
        VStack(alignment: .leading, spacing: size * 0.045) {
            Rectangle().fill(Brand.affirmative).frame(height: size * 0.09)
            ForEach(0..<2, id: \.self) { _ in
                Rectangle().fill(Color(hex: 0x93C5FD)).frame(height: max(1, size * 0.025))
                    .padding(.horizontal, size * 0.05)
            }
            Spacer(minLength: 0)
        }
        .frame(width: size * 0.6, height: size * 0.42)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.05))
        .shadow(color: .black.opacity(0.25), radius: size * 0.03, y: size * 0.02)
    }
}

struct RoundTile: View {
    let round: Round

    var body: some View {
        let dropped = round.droppedCards()
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TagChip(text: round.format.shortName, color: Brand.accent)
                if round.canJudge && round.decision.submittedAt != nil {
                    TagChip(text: "Ballot submitted", color: Brand.success)
                } else if round.isComplete {
                    TagChip(text: round.canJudge ? "Decision pending" : "Complete", color: Brand.muted)
                } else if let current = round.currentSegment {
                    TagChip(text: "Live · \(current.abbr)", color: Brand.side(current.side))
                }
                Spacer()
                Text(round.updatedAt, format: .relative(presentation: .named))
                    .font(.inter(11))
                    .foregroundStyle(Brand.faint)
            }
            Text(round.title)
                .font(.display(20))
                .foregroundStyle(Brand.ink)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(round.resolution)
                .font(.inter(13))
                .foregroundStyle(Brand.muted)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            HStack(spacing: 6) {
                Circle().fill(Brand.affirmative).frame(width: 8, height: 8)
                Text(round.teamName(.one)).font(.inter(12, .semibold))
                Text("vs").font(.inter(12)).foregroundStyle(Brand.faint)
                Circle().fill(Brand.negative).frame(width: 8, height: 8)
                Text(round.teamName(.two)).font(.inter(12, .semibold))
            }
            .foregroundStyle(Brand.ink)
            Divider()
            HStack(spacing: 16) {
                stat("\(round.cards.count)", "cards")
                stat("\(round.links.count)", "links")
                HStack(spacing: 4) {
                    BrandIconView(icon: .alertTriangle, size: 13)
                    Text("\(dropped.count) dropped").font(.inter(12, .semibold))
                }
                .foregroundStyle(dropped.isEmpty ? Brand.faint : Brand.dropped)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Brand.faint)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Brand.surface))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Brand.line))
        .contentShape(RoundedRectangle(cornerRadius: 20))
    }

    private func stat(_ value: String, _ label: String) -> some View {
        HStack(spacing: 3) {
            Text(value).font(.inter(12, .bold)).foregroundStyle(Brand.ink)
            Text(label).font(.inter(12)).foregroundStyle(Brand.muted)
        }
    }
}
