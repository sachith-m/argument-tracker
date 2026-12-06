// CardInspectorView.swift
// The opened card fills the map area and keeps the map position underneath.
// Holds the argument text, shorthand tags, color group, the card's thread, the two
// handwriting areas, typed keywords and research suggestions.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct CardInspectorView: View {
    @Binding var round: Round
    let cardID: UUID
    @EnvironmentObject private var ws: WorkspaceModel
    @EnvironmentObject private var store: AppStore
    @State private var confirmDelete = false
    @State private var editingColorGroups = false

    private var index: Int? { round.cards.firstIndex { $0.id == cardID } }

    var body: some View {
        if let index {
            content(card: $round.cards[index])
        }
    }

    private func content(card: Binding<ArgumentCard>) -> some View {
        let value = card.wrappedValue
        let side = round.side(of: value)
        let status = round.status(of: value)
        let speech = round.speech(for: value)

        return VStack(spacing: 0) {
            // Header
            HStack(spacing: 10) {
                Text(round.code(for: value))
                    .font(.inter(13, .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Brand.side(side)))
                VStack(alignment: .leading, spacing: 1) {
                    Text(speech.map { "\(round.sideName(side)) · \($0.name)" } ?? (side.map { round.sideName($0) } ?? "No speech set"))
                        .font(.inter(12, .semibold))
                        .foregroundStyle(Brand.ink)
                    Text(status.label)
                        .font(.inter(11, .semibold))
                        .foregroundStyle(status == .dropped ? Brand.dropped : Brand.muted)
                }
                Spacer()
                Button { ws.startLink(from: cardID) } label: {
                    Label("Link", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                }
                .buttonStyle(SecondaryButtonStyle())
                Button("Done") { ws.inspectorCardID = nil }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityHint("Return to the argument map")
            }
            .padding(16)
            .overlay(alignment: .bottom) { Rectangle().fill(Brand.line).frame(height: 1) }

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    TextField("Argument title", text: card.title, axis: .vertical)
                        .font(.inter(20, .semibold))
                        .foregroundStyle(Brand.ink)
                        .lineLimit(1...5)

                    classificationControls(card)

                    PencilPad(title: "Their response", data: card.theirInk, identity: cardID, height: 400) { text in
                        append(text, to: \.theirText)
                    }
                    typedNotes(title: "Typed or converted text for their response", text: card.theirText)

                    PencilPad(title: "My response", data: card.myInk, identity: cardID, height: 400) { text in
                        append(text, to: \.myText)
                    }
                    typedNotes(title: "Typed or converted text for my response", text: card.myText)

                    argumentDetails(card)
                    speakerSection(card)
                    threadSection(value)

                    VStack(alignment: .leading, spacing: 6) {
                        SectionLabel(text: "Research keywords")
                        TextField("Extra keywords, e.g. inflation wages prices", text: card.keywords)
                            .font(.inter(14))
                            .textFieldStyle(.roundedBorder)
                        Text("Matched against your research files along with the card's text.")
                            .font(.inter(11)).foregroundStyle(Brand.faint)
                    }

                    SuggestionsSection(card: card)

                    actions(card)
                }
                .padding(18)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .sheet(isPresented: $editingColorGroups) {
            ColorGroupEditor(groups: $round.groups)
        }
        .confirmationDialog("Delete this card?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete card and its links", role: .destructive) {
                ws.inspectorCardID = nil
                ws.selectedCardID = nil
                round.deleteCard(cardID)
            }
        }
    }

    private func argumentDetails(_ card: Binding<ArgumentCard>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Argument details")
            TextField("What they said (summary, warrants, evidence)", text: card.details, axis: .vertical)
                .font(.inter(14))
                .foregroundStyle(Brand.ink)
                .lineLimit(2...8)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Brand.paper))
        }
    }

    /// Who made this argument: the speech (side and role in the round), or just a side, plus an optional speaker name.
    private func speakerSection(_ card: Binding<ArgumentCard>) -> some View {
        let speechBinding = Binding<UUID?>(
            get: { card.wrappedValue.speechID },
            set: { round.setSpeech($0, for: cardID) }
        )
        let speakerBinding = Binding<String>(
            get: { card.wrappedValue.speaker ?? "" },
            set: { card.wrappedValue.speaker = $0.isEmpty ? nil : $0 }
        )
        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Who's speaking")
            HStack(spacing: 10) {
                SpeechMenu(round: round, speechID: speechBinding)
                if card.wrappedValue.speechID == nil {
                    Picker("Side", selection: card.side) {
                        Text("No side").tag(Side?.none)
                        Text(round.sideName(.one)).tag(Side?.some(.one))
                        Text(round.sideName(.two)).tag(Side?.some(.two))
                    }
                    .pickerStyle(.segmented)
                }
            }
            TextField("Speaker name (optional)", text: speakerBinding)
                .font(.inter(14))
                .textFieldStyle(.roundedBorder)
            if card.wrappedValue.speechID == nil {
                Text("Set a speech so the app can tell when this argument gets dropped.")
                    .font(.inter(11)).foregroundStyle(Brand.faint)
            }
        }
    }

    private func classificationControls(_ card: Binding<ArgumentCard>) -> some View {
        let value = card.wrappedValue
        return HStack(spacing: 10) {
            Menu {
                ForEach(Shorthand.all) { item in
                    let selected = card.wrappedValue.tags.contains(item.code)
                    Button {
                        if selected {
                            card.wrappedValue.tags.removeAll { $0 == item.code }
                        } else {
                            card.wrappedValue.tags.append(item.code)
                        }
                    } label: {
                        let title = "\(item.code) · \(item.meaning)"
                        if selected { Label(title, systemImage: "checkmark") } else { Text(title) }
                    }
                }
            } label: {
                Label(value.tags.isEmpty ? "Shorthand" : "Shorthand: \(value.tags.joined(separator: ", "))",
                      systemImage: "tag")
                    .lineLimit(1)
            }
            .buttonStyle(SecondaryButtonStyle())
            .menuActionDismissBehavior(.disabled)

            Menu {
                Button {
                    card.wrappedValue.groupIndex = nil
                } label: {
                    if value.groupIndex == nil { Label("No topic", systemImage: "checkmark") } else { Text("No topic") }
                }
                ForEach(round.groups.indices, id: \.self) { index in
                    Button {
                        card.wrappedValue.groupIndex = index
                    } label: {
                        let name = round.groups[index].displayName
                        if value.groupIndex == index { Label(name, systemImage: "checkmark") } else { Text(name) }
                    }
                }
                Divider()
                Button("Edit color groups…", systemImage: "slider.horizontal.3") { editingColorGroups = true }
            } label: {
                if let group = round.group(of: value) {
                    ColorGroupBadge(group: group)
                } else {
                    Label("Choose topic", systemImage: "circle.hexagongrid")
                        .lineLimit(1)
                }
            }
            .buttonStyle(SecondaryButtonStyle())
        }
    }

    private func threadSection(_ card: ArgumentCard) -> some View {
        let outgoing = round.outgoingLinks(card.id)
        let incoming = round.incomingLinks(card.id)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionLabel(text: "Thread")
                Spacer()
                Button {
                    ws.startLink(from: card.id)
                } label: {
                    Label("Add link", systemImage: "plus")
                        .font(.inter(12, .semibold))
                }
            }
            if outgoing.isEmpty && incoming.isEmpty {
                Text("Not linked yet. Tap Link, then tap the card this one answers or is answered by.")
                    .font(.inter(12)).foregroundStyle(Brand.faint)
            }
            ForEach(outgoing) { link in
                linkRow(link: link, otherID: link.toID, label: link.kind == .responds ? "Answers" : "Extends")
            }
            ForEach(incoming) { link in
                linkRow(link: link, otherID: link.fromID, label: link.kind == .responds ? "Answered by" : "Extended by")
            }
        }
    }

    private func linkRow(link: CardLink, otherID: UUID, label: String) -> some View {
        let other = round.card(otherID)
        return HStack(spacing: 10) {
            Button {
                ws.open(otherID)
                ws.scrollRequest = otherID
            } label: {
                HStack(spacing: 8) {
                    Text(label).font(.inter(11, .semibold)).foregroundStyle(Brand.muted).frame(width: 78, alignment: .leading)
                    Text(round.code(for: otherID))
                        .font(.inter(12, .bold))
                        .foregroundStyle(Brand.side(other.flatMap { round.side(of: $0) }))
                    Text(other?.displayTitle ?? "")
                        .font(.inter(13))
                        .foregroundStyle(Brand.ink)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(Brand.faint)
                }
            }
            .buttonStyle(.plain)
            Button {
                round.removeLink(link.id)
            } label: {
                Image(systemName: "link.badge.plus").symbolRenderingMode(.hierarchical)
                    .rotationEffect(.degrees(45))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Brand.negative)
            .accessibilityLabel("Remove link")
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Brand.paper))
    }

    private func typedNotes(title: String, text: Binding<String>) -> some View {
        TextField(title, text: text, axis: .vertical)
            .font(.inter(13))
            .lineLimit(1...6)
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10).fill(Brand.paper))
            .padding(.top, -12)
    }

    private func actions(_ card: Binding<ArgumentCard>) -> some View {
        let inTray = round.decision.trayCardIDs.contains(cardID)
        let status = round.status(of: card.wrappedValue)
        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Actions")
            HStack {
                if round.canJudge {
                    Button { round.toggleTray(cardID) } label: {
                        HStack(spacing: 6) {
                            BrandIconView(icon: .gavel, size: 14)
                            Text(inTray ? "In decision tray" : "Add to decision tray")
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
                Button { card.wrappedValue.flagged.toggle() } label: {
                    HStack(spacing: 6) {
                        BrandIconView(icon: .flag, size: 14)
                        Text(card.wrappedValue.flagged ? "Flagged" : "Flag")
                    }
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            if card.wrappedValue.droppedOverride != true && (status == .dropped || card.wrappedValue.addressedOverride) {
                Toggle("They answered it, I just didn't flow it", isOn: card.addressedOverride)
                    .font(.inter(13))
            }
            Button(role: .destructive) { confirmDelete = true } label: {
                Label("Delete card", systemImage: "trash").font(.inter(13, .semibold))
            }
        }
    }

    private func append(_ text: String, to field: WritableKeyPath<ArgumentCard, String>) {
        guard let index else { return }
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            ws.flash("Couldn't read that handwriting. Try typing keywords instead.")
            return
        }
        let existing = round.cards[index][keyPath: field]
        round.cards[index][keyPath: field] = existing.isEmpty ? clean : existing + " " + clean
        ws.flash("Converted: “\(clean.prefix(40))”")
    }
}

/// Research passages that share keywords with this card (Technical Requirement 6).
struct SuggestionsSection: View {
    @Binding var card: ArgumentCard
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var ws: WorkspaceModel

    var body: some View {
        let matches = store.researchIndex.suggestions(for: card.searchableText, limit: 3)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionLabel(text: "Research suggestions")
                Spacer()
                Button {
                    ws.researchCardID = card.id
                    ws.tab = .research
                } label: {
                    Text("Open research").font(.inter(12, .semibold))
                }
            }
            if store.research.isEmpty {
                Text("Upload research files in the Research tab to get suggestions.")
                    .font(.inter(12)).foregroundStyle(Brand.faint)
            } else if matches.isEmpty {
                Text("No passages share this card's keywords yet. Add keywords above or convert your handwriting.")
                    .font(.inter(12)).foregroundStyle(Brand.faint)
            }
            ForEach(matches) { match in
                PassageCard(match: match, attached: card.evidence.contains { $0.excerpt == match.passage.text }) {
                    toggleEvidence(match)
                }
            }
            if !card.evidence.isEmpty {
                SectionLabel(text: "Attached evidence")
                ForEach(card.evidence) { ref in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(ref.docTitle).font(.inter(12, .bold))
                        Text(ref.excerpt).font(.inter(12)).foregroundStyle(Brand.muted).lineLimit(3)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Brand.accentPale))
                }
            }
        }
    }

    private func toggleEvidence(_ match: PassageMatch) {
        if let index = card.evidence.firstIndex(where: { $0.excerpt == match.passage.text }) {
            card.evidence.remove(at: index)
        } else {
            card.evidence.append(EvidenceRef(docID: match.passage.docID, docTitle: match.passage.docTitle, excerpt: match.passage.text))
            ws.flash("Evidence attached")
        }
    }
}

struct PassageCard: View {
    let match: PassageMatch
    var attached = false
    var onAttach: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: "doc.text").foregroundStyle(Brand.accent)
                Text(match.passage.docTitle)
                    .font(.inter(12, .bold))
                    .foregroundStyle(Brand.ink)
                    .lineLimit(1)
                Spacer()
                if let onAttach {
                    Button(action: onAttach) {
                        Label(attached ? "Attached" : "Attach", systemImage: attached ? "checkmark" : "paperclip")
                            .font(.inter(12, .semibold))
                    }
                }
            }
            Text(KeywordMatcher.highlighted(match.passage.text, stems: match.matchedStems))
                .font(.inter(13))
                .foregroundStyle(Brand.ink)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            WrapLayout(spacing: 4, lineSpacing: 4) {
                Text("Matched:").font(.inter(11)).foregroundStyle(Brand.faint)
                ForEach(match.matchedWords, id: \.self) { word in
                    TagChip(text: word, color: Color(hex: 0x92400E))
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Brand.line))
    }
}
