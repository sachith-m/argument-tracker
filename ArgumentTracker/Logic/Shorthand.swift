// Shorthand.swift
// Flow shorthand tags (Interview 3: "my shorthand needs to work, don't make me pick from menus").
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import Foundation

struct Shorthand: Identifiable, Hashable {
    let code: String
    let meaning: String
    var id: String { code }

    static let all: [Shorthand] = [
        .init(code: "T/L", meaning: "Link turn: their argument actually helps us"),
        .init(code: "T/I", meaning: "Impact turn"),
        .init(code: "NUQ", meaning: "Non-unique: happens either way"),
        .init(code: "NL", meaning: "No link"),
        .init(code: "NI", meaning: "No impact"),
        .init(code: "AC", meaning: "Alternate cause"),
        .init(code: "EV", meaning: "Carded evidence"),
        .init(code: "AN", meaning: "Analytic (no evidence)"),
        .init(code: "FW", meaning: "Framework"),
        .init(code: "IMP", meaning: "Impact"),
        .init(code: "WGH", meaning: "Weighing"),
        .init(code: "EXT", meaning: "Extension"),
        .init(code: "CX", meaning: "Came up in cross-ex"),
        .init(code: "NEW", meaning: "New argument in a late speech"),
        .init(code: "?", meaning: "Unclear, check later"),
    ]

    private static let aliases: [String: String] = [
        "TL": "T/L", "TURN": "T/L", "TI": "T/I", "EXTEND": "EXT", "EVI": "EV", "IMPACT": "IMP",
    ]

    static func meaning(of code: String) -> String? { all.first { $0.code == code }?.meaning }

    /// Returns a canonical tag code if `token` is shorthand. Only ALL-CAPS tokens count, so
    /// ordinary words like "an" or "ac" in a title are never turned into tags.
    static func normalize(_ token: String) -> String? {
        let trimmed = token.trimmingCharacters(in: CharacterSet(charactersIn: ":,;-–"))
        guard !trimmed.isEmpty, trimmed == trimmed.uppercased() else { return nil }
        let upper = trimmed.uppercased()
        if let alias = aliases[upper] { return alias }
        return all.first { $0.code == upper }?.code
    }

    /// Splits quick-entry text like "NUQ: inflation already falling #EV" into tags and a title.
    static func parse(_ raw: String) -> (tags: [String], title: String) {
        var words = raw.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        var tags: [String] = []

        while let first = words.first, let code = normalize(first) {
            if !tags.contains(code) { tags.append(code) }
            words.removeFirst()
        }

        words = words.filter { word in
            guard word.hasPrefix("#"), let code = normalize(String(word.dropFirst()).uppercased()) else { return true }
            if !tags.contains(code) { tags.append(code) }
            return false
        }

        let title = words.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        return (tags, title)
    }
}
