// ResearchView.swift
// Research library: upload files (PDF, TXT, Markdown, RTF), search by keyword, and see which
// passages match the selected card (Technical Requirement 6).
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct ResearchView: View {
    @Binding var round: Round
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var ws: WorkspaceModel
    @State private var selectedDocID: UUID?
    @State private var query = ""
    @State private var importing = false
    @State private var importError: String?
    @State private var pendingDelete: ResearchDocument?

    private var focusCard: ArgumentCard? { round.card(ws.researchCardID ?? ws.selectedCardID) }

    var body: some View {
        HStack(spacing: 0) {
            library
                .frame(width: 290)
                .background(Color.white)
            Divider()
            center
                .frame(maxWidth: .infinity)
            Divider()
            suggestionsPanel
                .frame(width: 360)
                .background(Color.white)
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: DocumentTextExtractor.supportedTypes, allowsMultipleSelection: true) { result in
            handleImport(result)
        }
        .alert("Couldn't import", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importError ?? "")
        }
        .confirmationDialog("Remove “\(pendingDelete?.title ?? "")” from research?", isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }), titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                if let id = pendingDelete?.id {
                    if selectedDocID == id { selectedDocID = nil }
                    store.deleteResearch(id)
                }
                pendingDelete = nil
            }
        }
        .onAppear {
            if selectedDocID == nil { selectedDocID = store.research.first?.id }
        }
    }

    // MARK: Library

    private var library: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    SectionLabel(text: "Library")
                    Text("\(store.research.count) file\(store.research.count == 1 ? "" : "s")")
                        .font(.inter(13, .semibold))
                }
                Spacer()
                Button { importing = true } label: { Label("Upload", systemImage: "square.and.arrow.down") }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .padding(16)
            Divider()
            if store.research.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray").font(.system(size: 28)).foregroundStyle(Brand.faint)
                    Text("No research yet").font(.inter(14, .semibold))
                    Text("Upload PDFs, text, Markdown or RTF files. They stay on this iPad.")
                        .font(.inter(12)).foregroundStyle(Brand.muted).multilineTextAlignment(.center)
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            List(selection: $selectedDocID) {
                ForEach(store.research) { doc in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(doc.title).font(.inter(14, .semibold)).foregroundStyle(Brand.ink).lineLimit(2)
                        HStack(spacing: 6) {
                            TagChip(text: doc.tag, color: Brand.accent)
                            Text("\(doc.wordCount) words").font(.inter(11)).foregroundStyle(Brand.faint)
                        }
                        Text(doc.source).font(.inter(11)).foregroundStyle(Brand.muted).lineLimit(1)
                    }
                    .padding(.vertical, 4)
                    .tag(doc.id)
                    .swipeActions {
                        Button(role: .destructive) { pendingDelete = doc } label: { Label("Remove", systemImage: "trash") }
                    }
                    .contextMenu {
                        Button(role: .destructive) { pendingDelete = doc } label: { Label("Remove", systemImage: "trash") }
                    }
                }
            }
            .listStyle(.plain)
        }
    }

    // MARK: Center (search results or document)

    private var center: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Brand.faint)
                TextField("Search all research by keyword (e.g. inflation wages)", text: $query)
                    .font(.inter(14))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Brand.faint) }
                        .buttonStyle(.plain)
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Brand.line))
            .padding(16)

            if !query.trimmingCharacters(in: .whitespaces).isEmpty {
                searchResults
            } else if let doc = store.document(selectedDocID) {
                documentReader(doc)
            } else {
                ContentUnavailableView("Pick a file", systemImage: "doc.text.magnifyingglass", description: Text("Choose a research file on the left, or search across everything."))
            }
        }
        .background(Brand.paper)
    }

    private var searchResults: some View {
        let matches = store.researchIndex.suggestions(for: query, limit: 25)
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("\(matches.count) passage\(matches.count == 1 ? "" : "s") match “\(query)”")
                    .font(.inter(12, .semibold)).foregroundStyle(Brand.muted)
                if matches.isEmpty {
                    Text("No passages contain those keywords. Try a shorter or different word.")
                        .font(.inter(13)).foregroundStyle(Brand.faint)
                }
                ForEach(matches) { match in
                    PassageCard(match: match, attached: isAttached(match), onAttach: focusCard == nil ? nil : { attach(match) })
                        .onTapGesture { selectedDocID = match.passage.docID }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    private func documentReader(_ doc: ResearchDocument) -> some View {
        let stems = focusCard.map { KeywordMatcher.stems($0.searchableText) } ?? []
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(doc.title).font(.display(26)).foregroundStyle(Brand.ink)
                    Text("\(doc.source) · added \(doc.addedAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(.inter(12)).foregroundStyle(Brand.muted)
                    if let card = focusCard {
                        Label("Highlighting keywords from \(round.code(for: card))", systemImage: "highlighter")
                            .font(.inter(12, .semibold))
                            .foregroundStyle(Color(hex: 0x92400E))
                            .padding(.top, 4)
                    }
                }
                ForEach(Array(ResearchIndex.split(doc.text).enumerated()), id: \.offset) { _, paragraph in
                    Text(KeywordMatcher.highlighted(paragraph, stems: stems))
                        .font(.inter(15))
                        .foregroundStyle(Brand.ink)
                        .lineSpacing(4)
                        .textSelection(.enabled)
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 32)
            .frame(maxWidth: 760, alignment: .leading)
        }
    }

    // MARK: Suggestions for a card

    private var suggestionsPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(text: "Suggestions for card")
                Menu {
                    Button("None") { ws.researchCardID = nil; ws.selectedCardID = nil }
                    ForEach(round.speeches) { speech in
                        let cards = round.cards(in: speech.id)
                        if !cards.isEmpty {
                            Section(speech.name) {
                                ForEach(cards) { card in
                                    Button("\(round.code(for: card)) · \(card.displayTitle)") { ws.researchCardID = card.id }
                                }
                            }
                        }
                    }
                } label: {
                    HStack {
                        if let card = focusCard {
                            Text(round.code(for: card)).font(.inter(12, .bold)).foregroundStyle(Brand.side(round.side(of: card)))
                            Text(card.displayTitle).font(.inter(13, .semibold)).foregroundStyle(Brand.ink).lineLimit(1)
                        } else {
                            Text("Choose a card…").font(.inter(13, .semibold)).foregroundStyle(Brand.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down").foregroundStyle(Brand.faint)
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Brand.chip))
                }
                if let card = focusCard {
                    let words = Array(Set(KeywordMatcher.tokens(card.searchableText).map(\.word))).sorted().prefix(14)
                    WrapLayout(spacing: 4, lineSpacing: 4) {
                        Text("Keywords:").font(.inter(11)).foregroundStyle(Brand.faint)
                        ForEach(Array(words), id: \.self) { TagChip(text: $0, color: Brand.muted) }
                    }
                }
            }
            .padding(16)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let card = focusCard {
                        let matches = store.researchIndex.suggestions(for: card.searchableText, limit: 6)
                        if matches.isEmpty {
                            Text("No passages share enough keywords with this card. Open the card and add keywords, or convert its handwriting to text.")
                                .font(.inter(12)).foregroundStyle(Brand.faint)
                        }
                        ForEach(matches) { match in
                            PassageCard(match: match, attached: isAttached(match)) { attach(match) }
                                .onTapGesture { selectedDocID = match.passage.docID }
                        }
                        Button {
                            ws.tab = .flow
                            ws.open(card.id)
                        } label: {
                            Label("Open card on map", systemImage: "arrow.uturn.left")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    } else {
                        Text("Select a card on the map, or choose one above, to see matching passages.")
                            .font(.inter(12)).foregroundStyle(Brand.faint)
                    }
                }
                .padding(16)
            }
        }
    }

    private func isAttached(_ match: PassageMatch) -> Bool {
        focusCard?.evidence.contains { $0.excerpt == match.passage.text } ?? false
    }

    private func attach(_ match: PassageMatch) {
        guard let id = focusCard?.id, let index = round.cards.firstIndex(where: { $0.id == id }) else { return }
        if let existing = round.cards[index].evidence.firstIndex(where: { $0.excerpt == match.passage.text }) {
            round.cards[index].evidence.remove(at: existing)
        } else {
            round.cards[index].evidence.append(EvidenceRef(docID: match.passage.docID, docTitle: match.passage.docTitle, excerpt: match.passage.text))
            ws.flash("Attached to \(round.code(for: id))")
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            importError = error.localizedDescription
        case .success(let urls):
            var failures: [String] = []
            for url in urls {
                do {
                    let text = try DocumentTextExtractor.extract(from: url)
                    let doc = ResearchDocument(
                        title: url.deletingPathExtension().lastPathComponent,
                        source: "Uploaded \(url.pathExtension.uppercased()) file",
                        tag: "Evidence",
                        text: text
                    )
                    store.addResearch(doc)
                    selectedDocID = doc.id
                } catch {
                    failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
                }
            }
            if !failures.isEmpty { importError = failures.joined(separator: "\n") }
            if failures.count < urls.count { ws.flash("Research added") }
        }
    }
}
