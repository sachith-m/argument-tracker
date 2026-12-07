// FlowTab.swift
// The argument map tab: filter bar, the free-form map, the link-mode banner, the notes panel,
// the card editor and the decision tray.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct FlowTab: View {
    @Binding var round: Round
    @EnvironmentObject private var ws: WorkspaceModel

    var body: some View {
        VStack(spacing: 0) {
            FilterBar(round: $round)
                .disabled(ws.inspectorCardID != nil)
                .accessibilityHidden(ws.inspectorCardID != nil)
            ZStack {
                FlowMapView(round: $round)
                    .overlay(alignment: .top) {
                        if ws.linkSourceID != nil {
                            LinkModeBanner(round: round)
                                .padding(.top, 12)
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }
                    }
                    .overlay(alignment: .topLeading) {
                        if ws.showingNotes {
                            ScrollView {
                                JudgeNotesColumn(round: $round)
                            }
                            .frame(width: 300)
                            .scrollIndicators(.hidden)
                            .padding(.leading, 16)
                            .padding(.vertical, 12)
                            .padding(.bottom, 70)
                            .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
                            .transition(.move(edge: .leading).combined(with: .opacity))
                        }
                    }
                    .overlay(alignment: .bottomLeading) {
                        if round.canJudge {
                            DecisionTrayView(round: $round)
                                .padding(.leading, 16)
                                .padding(.bottom, 14)
                        }
                    }
                    .allowsHitTesting(ws.inspectorCardID == nil)
                    .accessibilityHidden(ws.inspectorCardID != nil)

                if let id = ws.inspectorCardID, round.card(id) != nil {
                    CardInspectorView(round: $round, cardID: id)
                        .id(id)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.white)
                        .transition(.opacity)
                }
            }
            .animation(.snappy(duration: 0.25), value: ws.inspectorCardID)
            .animation(.snappy(duration: 0.2), value: ws.linkSourceID)
            .animation(.snappy(duration: 0.25), value: ws.showingNotes)
        }
        .sheet(isPresented: $ws.showingPrepSheet) { PrepSheet(round: $round) }
    }
}

/// One quiet row above the map. Group filters live in a menu, and rarely used tools sit under "More".
struct FilterBar: View {
    @Binding var round: Round
    @EnvironmentObject private var ws: WorkspaceModel
    @State private var editingColorGroups = false

    var body: some View {
        HStack(spacing: 10) {
            groupMenu

            let dropped = round.droppedCards().count
            Button {
                withAnimation(.snappy) {
                    ws.droppedOnly.toggle()
                    if ws.droppedOnly {
                        ws.focusGroup = nil
                        ws.selectedCardID = nil
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    BrandIconView(icon: .alertTriangle, size: 14)
                    Text("\(dropped) dropped")
                }
                .font(.inter(12, .bold))
                .foregroundStyle(ws.droppedOnly ? .white : Color(hex: 0x92400E))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(ws.droppedOnly ? Brand.dropped : Brand.dropped.opacity(0.15)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(ws.droppedOnly ? "Show all arguments" : "Highlight dropped arguments")

            Spacer()

            Text("Double-tap empty space to add an argument card")
                .font(.inter(14, .semibold))
                .foregroundStyle(Brand.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()

            Button {
                withAnimation(.snappy) { ws.showingNotes.toggle() }
            } label: {
                Label("Round notes", systemImage: "note.text").font(.inter(12, .semibold))
            }
            .buttonStyle(SecondaryButtonStyle())

            Button {
                ws.showingPrepSheet = true
            } label: {
                Label("Prep", systemImage: "list.bullet.clipboard").font(.inter(12, .semibold))
            }
            .buttonStyle(SecondaryButtonStyle())

            Menu {
                Button {
                    withAnimation(.snappy) { round.autoLayout(all: true) }
                    ws.flash("Cards arranged by clash")
                } label: { Label("Arrange cards by clash", systemImage: "rectangle.3.group") }
            } label: {
                Image(systemName: "ellipsis").frame(width: 30, height: 28)
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityLabel("More map options")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Brand.paper)
        .sheet(isPresented: $editingColorGroups) {
            ColorGroupEditor(groups: $round.groups)
        }
    }

    private var groupMenu: some View {
        let active = ws.focusGroup.flatMap { round.groups.indices.contains($0) ? round.groups[$0] : nil }
        return Menu {
            Button {
                withAnimation(.snappy) { ws.filterByTopic(nil) }
            } label: {
                if active == nil { Label("All topics", systemImage: "checkmark") } else { Text("All topics") }
            }
            Divider()
            ForEach(round.groups.indices, id: \.self) { index in
                let group = round.groups[index]
                let count = round.cards.filter { $0.groupIndex == index }.count
                Button {
                    withAnimation(.snappy) { ws.filterByTopic(index) }
                } label: {
                    let text = "\(group.displayName) (\(count))"
                    if ws.focusGroup == index { Label(text, systemImage: "checkmark") } else { Text(text) }
                }
            }
            Divider()
            Button("Edit color groups…", systemImage: "slider.horizontal.3") { editingColorGroups = true }
        } label: {
            HStack(spacing: 6) {
                Circle().fill(active.map { Color(hex: $0.hex) } ?? Brand.faint).frame(width: 10, height: 10)
                    .overlay(Circle().strokeBorder(Brand.line, lineWidth: 1))
                Text(active?.displayName ?? "All topics")
                    .lineLimit(1)
                    .frame(maxWidth: 130)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
            }
            .font(.inter(12, .semibold))
            .foregroundStyle(Brand.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(active.map { Color(hex: $0.hex, opacity: 0.15) } ?? Color.white))
            .overlay(Capsule().stroke(active.map { Color(hex: $0.hex, opacity: 0.35) } ?? Brand.line))
        }
        .accessibilityLabel("Filter by topic")
        .accessibilityValue(active?.displayName ?? "All topics")
    }
}

struct LinkModeBanner: View {
    let round: Round
    @EnvironmentObject private var ws: WorkspaceModel

    var body: some View {
        HStack(spacing: 12) {
            BrandIconView(icon: .gitBranch, size: 18)
                .foregroundStyle(Brand.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text("Linking \(round.code(for: ws.linkSourceID ?? UUID()))")
                    .font(.inter(14, .bold))
                Text("Tap the card it connects to. The card from the later speech counts as the response.")
                    .font(.inter(12))
                    .foregroundStyle(Brand.muted)
            }
            Picker("Link type", selection: $ws.linkKind) {
                Text("Auto").tag(CardLink.Kind?.none)
                Text("Responds").tag(CardLink.Kind?.some(.responds))
                Text("Extends").tag(CardLink.Kind?.some(.extends))
            }
            .pickerStyle(.segmented)
            .frame(width: 250)
            Button("Cancel") { ws.cancelLink() }
                .buttonStyle(SecondaryButtonStyle())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Brand.accent, lineWidth: 1.5))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
    }
}

/// Interview 6, Q4: "You have 30 seconds before you speak… what did you want in front of you?"
/// Lists the opposing arguments that still need an answer, per side.
struct PrepSheet: View {
    @Binding var round: Round
    @EnvironmentObject private var ws: WorkspaceModel
    @Environment(\.dismiss) private var dismiss
    @State private var side: Side = .one

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Preparing for", selection: $side) {
                        Text(round.sideName(.one)).tag(Side.one)
                        Text(round.sideName(.two)).tag(Side.two)
                    }
                    .pickerStyle(.segmented)
                }
                let open = round.unansweredArguments(for: side)
                Section {
                    if open.isEmpty {
                        Text("Nothing outstanding. Every \(round.sideName(side.opponent)) argument has a response.")
                            .font(.inter(14)).foregroundStyle(Brand.muted)
                    }
                    ForEach(open) { card in
                        Button {
                            dismiss()
                            ws.tab = .flow
                            ws.reveal(card.id)
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Text(round.code(for: card))
                                    .font(.inter(12, .bold))
                                    .foregroundStyle(Brand.side(round.side(of: card)))
                                    .frame(width: 44, alignment: .leading)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(card.displayTitle).font(.inter(14, .semibold)).foregroundStyle(Brand.ink)
                                    Text(round.status(of: card).label)
                                        .font(.inter(12))
                                        .foregroundStyle(round.status(of: card) == .dropped ? Brand.dropped : Brand.muted)
                                }
                            }
                        }
                    }
                } header: {
                    Text("\(round.sideName(side.opponent)) arguments \(round.sideName(side)) still has to answer")
                }
                let ownDropped = round.droppedCards(belongingTo: side)
                if !ownDropped.isEmpty {
                    Section("Extend these: \(round.sideName(side.opponent)) dropped them") {
                        ForEach(ownDropped) { card in
                            HStack {
                                Text(round.code(for: card)).font(.inter(12, .bold)).foregroundStyle(Brand.side(side))
                                Text(card.displayTitle).font(.inter(14))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Prep view")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .onAppear {
                switch round.role {
                case .judge: side = round.currentSegment?.side ?? .one
                case .debatingSideOne: side = .one
                case .debatingSideTwo: side = .two
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
