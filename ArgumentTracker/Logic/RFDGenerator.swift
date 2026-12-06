// RFDGenerator.swift
// Builds a draft Reason for Decision from the threads the judge dragged into the decision tray.
// Template-based text, no AI (Interview 4: "drag the two or three clashes that decided it and get a draft RFD").
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import Foundation

enum RFDGenerator {
    /// Unique threads (connected clashes) for the tray, in the order the judge ranked them.
    static func threads(for round: Round) -> [[ArgumentCard]] {
        var seen = Set<UUID>()
        var result: [[ArgumentCard]] = []
        for id in round.decision.trayCardIDs {
            guard round.card(id) != nil, !seen.contains(id) else { continue }
            let thread = round.thread(containing: id)
            thread.forEach { seen.insert($0.id) }
            result.append(thread)
        }
        return result
    }

    static func generate(for round: Round) -> String {
        var paragraphs: [String] = []
        let winner = round.decision.winner
        let threads = threads(for: round)

        if let winner {
            paragraphs.append("Decision: I vote \(round.sideName(winner)) (\(round.teamName(winner))).")
        } else {
            paragraphs.append("Decision: not yet selected.")
        }

        if threads.isEmpty {
            paragraphs.append("I did not mark specific clashes in the decision tray.")
        } else {
            let count = threads.count == 1 ? "one clash" : "\(threads.count) clashes"
            paragraphs.append("The round came down to \(count).")
        }

        for (n, thread) in threads.enumerated() {
            paragraphs.append("\(n + 1). " + describe(thread: thread, in: round, winner: winner))
        }

        let droppedOne = round.droppedCards(belongingTo: .one)
        let droppedTwo = round.droppedCards(belongingTo: .two)
        var droppedLines: [String] = []
        if !droppedOne.isEmpty {
            droppedLines.append("\(round.sideName(.two)) dropped \(list(droppedOne))")
        }
        if !droppedTwo.isEmpty {
            droppedLines.append("\(round.sideName(.one)) dropped \(list(droppedTwo))")
        }
        if !droppedLines.isEmpty {
            paragraphs.append("Dropped arguments: " + droppedLines.joined(separator: "; ") + ". I treat dropped arguments as true for this round.")
        }

        if let winner {
            let loser = winner.opponent
            paragraphs.append("For these reasons I vote \(round.sideName(winner)). Advice for \(round.sideName(loser)): answer every argument in the speech right after it is made, and weigh your clashes explicitly in the last speech.")
        }
        return paragraphs.joined(separator: "\n\n")
    }

    static func describe(thread: [ArgumentCard], in round: Round, winner: Side?) -> String {
        guard let root = thread.first else { return "" }
        let rootSide = round.side(of: root)
        let rootSpeech = round.speech(for: root)?.name ?? "the round"
        var sentence = "“\(root.displayTitle)” (\(round.sideName(rootSide)), \(rootSpeech))."

        let steps = thread.dropFirst().compactMap { card -> String? in
            guard let link = round.outgoingLinks(card.id).first(where: { link in thread.contains { $0.id == link.toID } }) else { return nil }
            let side = round.sideName(round.side(of: card))
            let place = round.speech(for: card).map { " in \($0.abbr)" } ?? ""
            let tags = card.tags.isEmpty ? "" : " [\(card.tags.joined(separator: ", "))]"
            return "\(side) \(link.kind.verb)\(place) with “\(card.displayTitle)”\(tags)"
        }
        if !steps.isEmpty {
            sentence += " " + steps.joined(separator: "; ") + "."
        }

        let droppedHere = thread.filter { round.status(of: $0) == .dropped }
        for card in droppedHere {
            if card.droppedOverride == true {
                sentence += " I marked “\(card.displayTitle)” as dropped."
            } else {
                let dropper = round.sideName(round.side(of: card)?.opponent)
                sentence += " \(dropper) never answered “\(card.displayTitle)”, so it stands."
            }
        }

        if let last = thread.last {
            let lastSide = round.side(of: last)
            if let winner {
                if lastSide == winner {
                    sentence += " \(round.sideName(winner)) had the last word here, so this clash goes to them."
                } else {
                    sentence += " \(round.sideName(lastSide)) spoke last on this clash, but I found \(round.sideName(winner))'s responses more persuasive. [Explain why.]"
                }
            } else {
                sentence += " \(round.sideName(lastSide)) had the last word."
            }
        }
        return sentence
    }

    private static func list(_ cards: [ArgumentCard]) -> String {
        cards.map { "“\($0.displayTitle)”" }.joined(separator: ", ")
    }
}
