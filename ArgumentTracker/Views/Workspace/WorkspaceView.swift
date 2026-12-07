// WorkspaceView.swift
// The open round: header with tabs (layout from the Figma hi-fi), pinned timers, and the active tab.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct WorkspaceView: View {
    @EnvironmentObject private var store: AppStore
    let roundID: UUID

    var body: some View {
        if let index = store.index(of: roundID) {
            WorkspaceContent(round: $store.rounds[index])
        } else {
            ContentUnavailableView("Round not found", systemImage: "questionmark.folder")
        }
    }
}

struct WorkspaceContent: View {
    @Binding var round: Round
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var ws = WorkspaceModel()
    @StateObject private var frames = FrameStore()
    @State private var showingDetails = false
    @State private var showingHelp = false

    var body: some View {
        let activeTab = !round.canJudge && ws.tab == .ballot ? WorkspaceModel.Tab.flow : ws.tab
        VStack(spacing: 0) {
            header(activeTab: activeTab)
            TimerBar(round: $round)
            Divider().overlay(Brand.line)
            ZStack {
                switch activeTab {
                case .flow:
                    FlowTab(round: $round)
                case .research:
                    ResearchView(round: $round)
                case .ballot:
                    BallotView(round: $round)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Brand.paper.ignoresSafeArea())
        .environmentObject(ws)
        .environmentObject(frames)
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .bottom) {
            if let toast = ws.toast {
                Text(toast)
                    .font(.inter(14, .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Brand.charcoal))
                    .padding(.bottom, 120)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .sheet(isPresented: $showingDetails) { RoundDetailsSheet(round: $round) }
        .sheet(isPresented: $showingHelp) { HelpSheet(format: round.format, canJudge: round.canJudge) }
        .onChange(of: round.canJudge) { _, canJudge in
            if !canJudge {
                if ws.tab == .ballot { ws.tab = .flow }
                ws.showingTray = false
            }
        }
        .onChange(of: round.cards.map(\.id)) { _, ids in
            // Close panels pointing at cards that were deleted.
            let alive = Set(ids)
            if let id = ws.inspectorCardID, !alive.contains(id) { ws.inspectorCardID = nil }
            if let id = ws.selectedCardID, !alive.contains(id) { ws.selectedCardID = nil }
            if let id = ws.linkSourceID, !alive.contains(id) { ws.cancelLink() }
        }
    }

    private func header(activeTab: WorkspaceModel.Tab) -> some View {
        HStack(spacing: 16) {
            HStack(spacing: 10) {
                Button {
                    store.saveNow()
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(IconButtonStyle())
                .accessibilityLabel("Back to rounds")

                LogoMark(size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(round.format.shortName) · \(round.role.label(in: round.format))")
                        .font(.inter(10, .bold))
                        .tracking(1.6)
                        .foregroundStyle(Brand.faint)
                    TextField("Round title", text: $round.title)
                        .font(.inter(15, .semibold))
                        .foregroundStyle(Brand.ink)
                        .frame(maxWidth: 240)
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 2) {
                ForEach(WorkspaceModel.Tab.allCases.filter { round.canJudge || $0 != .ballot }) { tab in
                    Button {
                        withAnimation(.snappy(duration: 0.2)) { ws.tab = tab }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: tab.systemImage)
                            Text(tab.rawValue)
                            if tab == .flow {
                                let dropped = round.droppedCards().count
                                if dropped > 0 {
                                    Text("\(dropped)")
                                        .font(.inter(11, .bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1)
                                        .background(Capsule().fill(Brand.dropped))
                                        .accessibilityLabel("\(dropped) dropped arguments")
                                }
                            }
                        }
                        .font(.inter(14, .semibold))
                        .foregroundStyle(activeTab == tab ? Brand.ink : Brand.muted)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 9).fill(activeTab == tab ? Color.white : .clear).shadow(color: .black.opacity(activeTab == tab ? 0.08 : 0), radius: 2, y: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(RoundedRectangle(cornerRadius: 12).fill(Brand.chip))

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                SaveIndicator()
                Button { showingHelp = true } label: { Image(systemName: "questionmark") }
                    .buttonStyle(IconButtonStyle())
                    .accessibilityLabel("How to use")
                Button { showingDetails = true } label: { Image(systemName: "slider.horizontal.3") }
                    .buttonStyle(IconButtonStyle())
                    .accessibilityLabel("Round details")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Color.white)
        .overlay(alignment: .bottom) { Rectangle().fill(Brand.line).frame(height: 1) }
    }
}

struct SaveIndicator: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: store.saveError == nil ? "checkmark.circle" : "exclamationmark.triangle.fill")
                .foregroundStyle(store.saveError == nil ? Brand.faint : Brand.negative)
            if store.saveError != nil {
                Text("Not saved")
            }
        }
        .font(.inter(12, .semibold))
        .foregroundStyle(Brand.negative)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(store.saveError == nil ? "Saved on this iPad\(store.lastSaved.map { " at " + $0.formatted(date: .omitted, time: .shortened) } ?? "")" : "Not saved")
    }
}

struct HelpSheet: View {
    let format: DebateFormat
    let canJudge: Bool
    @Environment(\.dismiss) private var dismiss

    private let items: [(String, String, String)] = [
        ("plus.rectangle", "Add an argument", "Double-tap empty space to add an argument card and open it for writing. The card follows the live speech. Tap the speech chip in the card editor to change it."),
        ("person.wave.2", "Who's speaking", "Open a card to set its speech, side and speaker. All optional, but a card needs a speech to be checked for drops."),
        ("point.topleft.down.to.point.bottomright.curvepath", "Link existing cards", "Select a card, tap Link, then tap the card it connects to. Lines show who answered what."),
        ("exclamationmark.triangle", "Dropped arguments", "When the other side’s next answering speech runs out of time or you advance past it, unanswered cards glow amber."),
        ("hand.draw", "Handwrite notes", "Tap a selected card again to open it. Write in Their response and My response with Apple Pencil. Your palm and finger scroll instead of drawing."),
        ("arrow.up.and.down.and.arrow.left.and.right", "Move around", "Drag a card by its header to move it. Drag empty space to pan and pinch to zoom. More > Arrange cards by clash tidies the map."),
        ("circle.hexagongrid", "Topics and shorthand", "Choose shorthand tags and a topic at the top of an open card. Use All topics to show cards in one group or edit group names and colors."),
        ("books.vertical", "Research", "Each card suggests passages from your research files that share its keywords."),
        ("checkmark.seal", "Ballot", "Drag the clashes that decided the round onto the Decision tray button, pick a winner, and draft the RFD."),
    ]

    var body: some View {
        NavigationStack {
            List(items.filter { canJudge || $0.1 != "Ballot" }, id: \.1) { item in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: item.0)
                        .font(.system(size: 18))
                        .foregroundStyle(Brand.accent)
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.1).font(.inter(15, .semibold))
                        Text(item.2).font(.inter(13)).foregroundStyle(Brand.muted)
                    }
                }
                .padding(.vertical, 4)
            }
            .navigationTitle("Flowing a \(format.shortName) round")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
