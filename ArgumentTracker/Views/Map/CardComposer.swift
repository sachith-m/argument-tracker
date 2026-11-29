// CardComposer.swift
// Adding cards to the free-form map. The composer bar at the bottom of the map is the fast path
// (Interview 1: "if I have to tap three times to add an argument, I'll miss the next one"): type and
// press return. It follows the live speech, and if a card is selected, the new card answers it and
// lands right next to it. Double-tapping empty map space opens NewCardSheet for that spot.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

/// Picks which speech (who spoke, and in what role) a card belongs to. "No speech" is allowed.
struct SpeechMenu: View {
    let round: Round
    @Binding var speechID: UUID?
    var compact = false

    var body: some View {
        let speech = speechID.flatMap { round.segment($0) }
        Menu {
            Button {
                speechID = nil
            } label: {
                if speechID == nil { Label("No speech", systemImage: "checkmark") } else { Text("No speech") }
            }
            Divider()
            ForEach(round.speeches) { item in
                Button {
                    speechID = item.id
                } label: {
                    let text = "\(item.abbr) · \(item.name)"
                    if speechID == item.id { Label(text, systemImage: "checkmark") } else { Text(text) }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(speech?.abbr ?? "No speech")
                    .font(.inter(12, .bold))
                if !compact, let speech {
                    Text(round.sideName(speech.side)).font(.inter(12, .semibold)).opacity(0.85)
                }
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
            }
            .foregroundStyle(speech == nil ? Brand.ink : .white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(speech == nil ? Brand.chip : Brand.side(speech?.side)))
        }
        .accessibilityLabel("Speech: \(speech?.name ?? "none")")
    }
}

struct CardComposer: View {
    @Binding var round: Round
    @EnvironmentObject private var ws: WorkspaceModel
    @State private var text = ""
    @State private var speechID: UUID?
    @FocusState private var focused: Bool

    /// The selected card, if the new card should answer (or extend) it.
    private var answering: ArgumentCard? {
        guard ws.linkSourceID == nil else { return nil }
        return round.card(ws.selectedCardID)
    }

    var body: some View {
        HStack(spacing: 8) {
            SpeechMenu(round: round, speechID: $speechID, compact: true)

            if let parent = answering {
                HStack(spacing: 4) {
                    Image(systemName: "arrowshape.turn.up.left.fill")
                    Text("\(round.code(for: parent))")
                    Button { ws.selectedCardID = nil } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain)
                        .foregroundStyle(Brand.faint)
                        .accessibilityLabel("Don't link the new card")
                }
                .font(.inter(12, .bold))
                .foregroundStyle(Brand.side(round.side(of: parent)))
                .accessibilityLabel("New card answers \(round.code(for: parent))")
            }

            TextField(answering == nil ? "Add an argument…" : "Answer it…", text: $text)
                .font(.inter(14))
                .focused($focused)
                .submitLabel(.next)
                .onSubmit(submit)
                .autocorrectionDisabled()
        }
        .padding(.leading, 6)
        .padding(.trailing, 14)
        .padding(.vertical, 6)
        .frame(maxWidth: 520)
        .background(Capsule().fill(Color.white))
        .overlay(Capsule().stroke(focused ? Brand.ink : Brand.line, lineWidth: focused ? 1.5 : 1))
        .shadow(color: .black.opacity(0.1), radius: 12, y: 4)
        .onAppear(perform: followLiveSpeech)
        .onChange(of: round.progressIndex) { _, _ in followLiveSpeech() }
    }

    private func followLiveSpeech() {
        if let current = round.currentSegment, current.isSpeech {
            speechID = current.id
        } else if round.isComplete {
            speechID = round.speeches.last?.id
        }
    }

    private func submit() {
        let parent = answering?.id
        let center = CGPoint(x: ws.viewport.midX - MapLayout.cardWidth / 2, y: ws.viewport.midY - 60)
        guard let id = round.addCard(raw: text, speechID: speechID, at: center, respondingTo: parent) else {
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

/// Opened by double-tapping empty map space: a new card at that spot, with optional speech, side and speaker.
struct NewCardSheet: View {
    @Binding var round: Round
    let point: CGPoint
    @EnvironmentObject private var ws: WorkspaceModel
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var speechID: UUID?
    @State private var side: Side?
    @State private var speaker = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("Argument") {
                    TextField("e.g. NUQ Inflation is already falling", text: $title, axis: .vertical)
                        .font(.inter(16, .semibold))
                        .focused($focused)
                        .lineLimit(1...4)
                }
                Section {
                    Picker("Speech", selection: $speechID) {
                        Text("No speech").tag(UUID?.none)
                        ForEach(round.speeches) { speech in
                            Text("\(speech.abbr) · \(speech.name)").tag(UUID?.some(speech.id))
                        }
                    }
                    if speechID == nil {
                        Picker("Side", selection: $side) {
                            Text("Not set").tag(Side?.none)
                            Text(round.sideName(.one)).tag(Side?.some(.one))
                            Text(round.sideName(.two)).tag(Side?.some(.two))
                        }
                    }
                    TextField("Speaker (optional)", text: $speaker)
                } header: {
                    Text("Who's speaking (optional)")
                } footer: {
                    Text("Set a speech so the app can tell when this argument gets dropped. You can change it later from the card.")
                }
            }
            .navigationTitle("New card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { add() }
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if let current = round.currentSegment, current.isSpeech { speechID = current.id }
                focused = true
            }
        }
        .presentationDetents([.medium])
    }

    private func add() {
        guard let id = round.addCard(raw: title, speechID: speechID, side: side, at: point) else { return }
        let name = speaker.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty, let index = round.cards.firstIndex(where: { $0.id == id }) {
            round.cards[index].speaker = name
        }
        ws.selectedCardID = id
        dismiss()
    }
}
