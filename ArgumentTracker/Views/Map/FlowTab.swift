// FlowTab.swift
// The argument map tab: filter bar, the pannable/zoomable map, the link-mode banner,
// the card inspector side panel, and the decision tray.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct FlowTab: View {
    @Binding var round: Round
    @EnvironmentObject private var ws: WorkspaceModel

    var body: some View {
        VStack(spacing: 0) {
            FilterBar(round: $round)
            ZStack(alignment: .trailing) {
                FlowMapView(round: $round)
                    .overlay(alignment: .top) {
                        if ws.linkSourceID != nil {
                            LinkModeBanner(round: round)
                                .padding(.top, 12)
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }
                    }
                    .overlay(alignment: .bottom) {
                        DecisionTrayView(round: $round)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)
                    }

                if let id = ws.inspectorCardID, round.card(id) != nil {
                    CardInspectorView(round: $round, cardID: id)
                        .id(id)
                        .frame(width: 440)
                        .frame(maxHeight: .infinity)
                        .background(Color.white)
                        .overlay(alignment: .leading) { Rectangle().fill(Brand.line).frame(width: 1) }
                        .shadow(color: .black.opacity(0.08), radius: 18, x: -6)
                        .transition(.move(edge: .trailing))
                }
            }
            .animation(.snappy(duration: 0.25), value: ws.inspectorCardID)
            .animation(.snappy(duration: 0.2), value: ws.linkSourceID)
        }
        .sheet(isPresented: $ws.showingPrepSheet) { PrepSheet(round: $round) }
    }
}

struct FilterBar: View {
    @Binding var round: Round
    @EnvironmentObject private var ws: WorkspaceModel

    var body: some View {
        HStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    sideKey(.one)
                    sideKey(.two)
                    Divider().frame(height: 18)
                    ForEach(round.groups.indices, id: \.self) { index in
                        let group = round.groups[index]
                        let active = ws.focusGroup == index
                        Button {
                            withAnimation(.snappy) { ws.focusGroup = active ? nil : index }
                        } label: {
                            HStack(spacing: 5) {
                                Circle().fill(Color(hex: group.hex)).frame(width: 9, height: 9)
                                Text(group.name)
                                Text("\(round.cards.filter { $0.groupIndex == index }.count)")
                                    .foregroundStyle(active ? .white.opacity(0.8) : Brand.faint)
                            }
                            .font(.inter(12, .semibold))
                            .foregroundStyle(active ? .white : Brand.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(active ? Color(hex: group.hex) : Color.white))
                            .overlay(Capsule().stroke(active ? .clear : Brand.line))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Show only \(group.name)")
                    }
                }
            }

            let dropped = round.droppedCards().count
            Button {
                withAnimation(.snappy) { ws.droppedOnly.toggle() }
            } label: {
                HStack(spacing: 6) {
                    BrandIconView(icon: .alertTriangle, size: 14)
                    Text("\(dropped) dropped")
                }
                .font(.inter(12, .bold))
                .foregroundStyle(ws.droppedOnly ? .white : Brand.dropped)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(ws.droppedOnly ? Brand.dropped : Brand.dropped.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(ws.droppedOnly ? "Show all arguments" : "Show only dropped arguments")

            Button {
                ws.showingPrepSheet = true
            } label: {
                Label("Prep view", systemImage: "list.bullet.clipboard")
                    .font(.inter(12, .semibold))
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Brand.paper)
    }

    private func sideKey(_ side: Side) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(Brand.side(side)).frame(width: 4, height: 14)
            Text(round.sideName(side))
        }
        .font(.inter(12, .semibold))
        .foregroundStyle(Brand.ink)
        .padding(.horizontal, 6)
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
                Text("Tap the card it connects to. The later speech is treated as the response.")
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
                                    Text(card.title).font(.inter(14, .semibold)).foregroundStyle(Brand.ink)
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
                                Text(card.title).font(.inter(14))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Prep view")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .onAppear {
                if case .debatingSideTwo = round.role { side = .two }
                if let next = round.currentSegment?.side { side = next }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
