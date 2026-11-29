// JudgeNotesColumn.swift
// Shown as a slide-out panel from the map's Notes button.
// Interview 6: "For judges add a notes column" and "have a place to jot down notes between speeches".
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct JudgeNotesColumn: View {
    @Binding var round: Round

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "note.text")
                    .foregroundStyle(Brand.accent)
                Text(round.role == .judge ? "Judge notes" : "My notes")
                    .font(.inter(15, .semibold))
                    .foregroundStyle(Brand.ink)
            }

            VStack(alignment: .leading, spacing: 6) {
                SectionLabel(text: "Overall")
                TextField("Big-picture thoughts on the round…", text: $round.judgeNotes, axis: .vertical)
                    .font(.inter(13))
                    .lineLimit(3...10)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Brand.line))
            }

            PencilPad(title: "Scratch pad", data: $round.judgeInk, identity: round.id, height: 170)

            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(text: "Between speeches")
                ForEach(round.speeches) { speech in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Circle().fill(Brand.side(speech.side)).frame(width: 7, height: 7)
                            Text("After \(speech.abbr)")
                                .font(.inter(11, .bold))
                                .foregroundStyle(Brand.muted)
                        }
                        TextField("Note…", text: noteBinding(speech.id), axis: .vertical)
                            .font(.inter(12))
                            .lineLimit(1...4)
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Brand.line))
                    }
                }
            }
        }
        .padding(14)
        .frame(width: 300, alignment: .top)
        .frame(minHeight: 560, alignment: .top)
        .background(RoundedRectangle(cornerRadius: 20).fill(Brand.paper))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Brand.line))
    }

    private func noteBinding(_ id: UUID) -> Binding<String> {
        Binding(
            get: { round.speechNotes[id.uuidString] ?? "" },
            set: { round.speechNotes[id.uuidString] = $0.isEmpty ? nil : $0 }
        )
    }
}
