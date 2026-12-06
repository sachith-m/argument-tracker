// SpeechMenu.swift
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

/// Picks which speech (who spoke, and in what role) a card belongs to. "No speech" is allowed.
struct SpeechMenu: View {
    let round: Round
    @Binding var speechID: UUID?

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
                if let speech {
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
