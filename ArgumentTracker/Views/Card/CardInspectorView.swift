// CardInspectorView.swift
// The opened card, shown as a side panel so the map underneath never moves.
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
                    Text("\(round.sideName(side)) · \(speech?.name ?? "")")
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
                Button { ws.inspectorCardID = nil } label: { Image(systemName: "xmark") }
                    .buttonStyle(IconButtonStyle())
                    .accessibilityLabel("Close card and return to map")
            }
            .padding(16)
            .overlay(alignment: .bottom) { Rectangle().fill(Brand.line).frame(height: 1) }

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    argumentSection(card)
                    tagsSection(card)
                    threadSection(value)

                    PencilPad(title: "Their response", data: card.theirInk, identity: cardID) { text in
                        append(text, to: card.theirText)
                    }
                    typedNotes(title: "Typed / converted (their response)", text: card.theirText)

                    PencilPad(title: "My response", data: card.myInk, identity: cardID) { text in
                        append(text, to: card.myText)
                    }
                    typedNotes(title: "Typed / converted (my response)", text: card.myText)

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
        .confirmationDialog("Delete this card?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete card and its links", role: .destructive) {
                ws.inspectorCardID = nil
                ws.selectedCardID = nil
                round.deleteCard(cardID)
            }
        }
    }

    private func argumentSection(_ card: Binding<ArgumentCard>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Argument")
            TextField("Argument", text: card.title, axis: .vertical)
                .font(.inter(18, .semibold))
                .foregroundStyle(Brand.ink)
                .lineLimit(1...5)
            TextField("What they said (summary, warrants, evidence)", text: card.details, axis: .vertical)
                .font(.inter(14))
                .foregroundStyle(Brand.ink)
                .lineLimit(2...8)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Brand.paper))
        }
    }

    private func tagsSection(_ card: Binding<ArgumentCard>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Shorthand")
            WrapLayout(spacing: 6, lineSpacing: 6) {
                ForEach(Shorthand.all) { item in
                    let on = card.wrappedValue.tags.contains(item.code)
                    Button {
                        if on { card.wrappedValue.tags.removeAll { $0 == item.code } } else { card.wrappedValue.tags.append(item.code) }
                    } label: {
                        Text(item.code)
                            .font(.inter(12, .bold))
                            .foregroundStyle(on ? .white : Brand.ink)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(on ? Brand.charcoal : Brand.chip))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(item.code): \(item.meaning)")
                    .help(item.meaning)
                }
            }
            SectionLabel(text: "Color group")
            WrapLayout(spacing: 6, lineSpacing: 6) {
                ForEach(round.groups.indices, id: \.self) { index in
                    let group = round.groups[index]
                    let on = card.wrappedValue.groupIndex == index
                    Button {
                        card.wrappedValue.groupIndex = on ? nil : index
                    } label: {
                        HStack(spacing: 5) {
                            Circle().fill(Color(hex: group.hex)).frame(width: 9, height: 9)
                            Text(group.name)
                        }
                        .font(.inter(12, .semibold))
                        .foregroundStyle(on ? .white : Brand.ink)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(on ? Color(hex: group.hex) : Brand.chip))
                    }
                    .buttonStyle(.plain)
                }
            }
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
                        .foregroundStyle(Brand.side(other.map { round.side(of: $0) }))
                    Text(other?.title ?? "")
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
                Button { round.toggleTray(cardID) } label: {
                    HStack(spacing: 6) {
                        BrandIconView(icon: .gavel, size: 14)
                        Text(inTray ? "In decision tray" : "Add to decision tray")
                    }
                }
                .buttonStyle(SecondaryButtonStyle())
                Button { card.wrappedValue.flagged.toggle() } label: {
                    HStack(spacing: 6) {
                        BrandIconView(icon: .flag, size: 14)
                        Text(card.wrappedValue.flagged ? "Flagged" : "Flag")
                    }
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            if status == .dropped || card.wrappedValue.addressedOverride {
                Toggle("They answered it, I just didn't flow it", isOn: card.addressedOverride)
                    .font(.inter(13))
            }
            Button(role: .destructive) { confirmDelete = true } label: {
                Label("Delete card", systemImage: "trash").font(.inter(13, .semibold))
            }
        }
    }

    private func append(_ text: String, to binding: Binding<String>) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            ws.flash("Couldn't read that handwriting. Try typing keywords instead.")
            return
        }
        binding.wrappedValue = binding.wrappedValue.isEmpty ? clean : binding.wrappedValue + " " + clean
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
