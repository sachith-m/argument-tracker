// KeywordMatcher.swift
// Technical Requirement 6: keyword-based research suggestions. Pure text processing, no AI.
// Cards' typed text (and handwriting converted to text) is compared to passages from uploaded research.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import Foundation
import SwiftUI

struct WordToken: Hashable {
    let word: String
    let stem: String
}

enum KeywordMatcher {
    static let stopwords: Set<String> = [
        "a", "about", "above", "after", "again", "against", "all", "also", "am", "an", "and", "any", "are", "aren't",
        "as", "at", "be", "because", "been", "before", "being", "below", "between", "both", "but", "by", "can",
        "could", "did", "do", "does", "doing", "down", "during", "each", "even", "every", "few", "for", "from",
        "further", "get", "gets", "got", "had", "has", "have", "having", "he", "her", "here", "hers", "him", "his",
        "how", "i", "if", "in", "into", "is", "isn't", "it", "its", "itself", "just", "least", "less", "let", "like",
        "make", "makes", "many", "may", "me", "might", "more", "most", "much", "must", "my", "no", "nor", "not",
        "now", "of", "off", "on", "once", "one", "only", "or", "other", "our", "ours", "out", "over", "own",
        "per", "same", "she", "should", "so", "some", "such", "than", "that", "the", "their", "theirs", "them",
        "then", "there", "these", "they", "this", "those", "through", "to", "too", "under", "until", "up", "upon",
        "us", "very", "was", "we", "were", "what", "when", "where", "which", "while", "who", "whom", "why", "will",
        "with", "would", "yet", "you", "your", "yours", "said", "says", "say", "way", "well", "within", "without",
        "pro", "con", "aff", "neg", "gov", "opp", "argument", "arguments", "card", "speech", "they're", "it's",
        "don't", "doesn't", "won't", "can't", "isnt", "dont", "doesnt", "via", "etc", "new",
    ]

    /// A light suffix-stripping stemmer, enough that "inflation", "inflationary" and "inflate" meet.
    static func stem(_ word: String) -> String {
        var w = word.lowercased()
        if w.hasSuffix("'s") { w.removeLast(2) }
        let rules: [(String, String)] = [
            ("ationally", "ate"), ("ational", "ate"), ("ationary", "ate"), ("ations", "ate"), ("ation", "ate"),
            ("izing", "ize"), ("ization", "ize"), ("ities", "ity"), ("iness", "y"), ("ments", ""), ("ment", ""),
            ("ingly", ""), ("ings", ""), ("ing", ""), ("edly", ""), ("ies", "y"), ("ied", "y"), ("ers", ""),
            ("er", ""), ("ed", ""), ("ches", "ch"), ("shes", "sh"), ("ly", ""), ("ss", "ss"), ("s", ""),
        ]
        for (suffix, replacement) in rules where w.hasSuffix(suffix) && w.count - suffix.count >= 3 {
            w = String(w.dropLast(suffix.count)) + replacement
            break
        }
        if w.hasSuffix("e") && w.count > 3 { w.removeLast() }
        return w
    }

    static func tokens(_ text: String) -> [WordToken] {
        var result: [WordToken] = []
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: [.byWords, .localized]) { sub, _, _, _ in
            guard let sub else { return }
            let lower = sub.lowercased()
            guard lower.count > 2, !stopwords.contains(lower), lower.rangeOfCharacter(from: .letters) != nil else { return }
            result.append(WordToken(word: lower, stem: stem(lower)))
        }
        return result
    }

    static func stems(_ text: String) -> Set<String> { Set(tokens(text).map(\.stem)) }

    /// Bold + highlight every word in `text` whose stem is in `stems`.
    static func highlighted(_ text: String, stems: Set<String>, highlight: AttributedString.Highlight = .default) -> AttributedString {
        var attributed = AttributedString(text)
        guard !stems.isEmpty else { return attributed }
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: [.byWords, .localized]) { sub, range, _, _ in
            guard let sub, stems.contains(stem(sub)), let attrRange = Range(range, in: attributed) else { return }
            attributed[attrRange].backgroundColor = highlight.background
            attributed[attrRange].foregroundColor = highlight.foreground
            attributed[attrRange].inlinePresentationIntent = .stronglyEmphasized
        }
        return attributed
    }
}

extension AttributedString {
    struct Highlight {
        var background: Color
        var foreground: Color
        static let `default` = Highlight(background: Color(hex: 0xFEF3C7), foreground: Color(hex: 0x92400E))
    }
}

struct ResearchPassage: Identifiable, Hashable {
    let id: String
    let docID: UUID
    let docTitle: String
    let source: String
    let text: String
    let stems: Set<String>
}

struct PassageMatch: Identifiable, Hashable {
    var id: String { passage.id }
    let passage: ResearchPassage
    let score: Double
    let matchedStems: Set<String>
    /// Readable words from the query that matched, for the "Matched: …" chips.
    let matchedWords: [String]
}

/// Passage index over every research document, with IDF weights so rare words count more.
struct ResearchIndex {
    let passages: [ResearchPassage]
    let idf: [String: Double]

    init(documents: [ResearchDocument]) {
        var built: [ResearchPassage] = []
        for doc in documents {
            for (n, text) in Self.split(doc.text).enumerated() {
                built.append(ResearchPassage(
                    id: "\(doc.id.uuidString)-\(n)",
                    docID: doc.id,
                    docTitle: doc.title,
                    source: doc.source,
                    text: text,
                    stems: KeywordMatcher.stems(text)
                ))
            }
        }
        var documentFrequency: [String: Int] = [:]
        for passage in built {
            for stem in passage.stems { documentFrequency[stem, default: 0] += 1 }
        }
        let total = Double(max(built.count, 1))
        idf = documentFrequency.mapValues { log(1 + total / Double($0)) }
        passages = built
    }

    /// Splits a document into paragraph-sized passages (long paragraphs are cut every ~3 sentences).
    static func split(_ text: String) -> [String] {
        let paragraphs = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: "\n\n")
            .map { $0.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count > 30 }

        var passages: [String] = []
        for paragraph in paragraphs {
            if paragraph.count <= 700 {
                passages.append(paragraph)
                continue
            }
            var sentences: [String] = []
            paragraph.enumerateSubstrings(in: paragraph.startIndex..<paragraph.endIndex, options: .bySentences) { sub, _, _, _ in
                if let sub { sentences.append(sub.trimmingCharacters(in: .whitespaces)) }
            }
            stride(from: 0, to: sentences.count, by: 3).forEach { start in
                passages.append(sentences[start..<min(start + 3, sentences.count)].joined(separator: " "))
            }
        }
        return passages
    }

    func suggestions(for query: String, limit: Int = 5, documentID: UUID? = nil) -> [PassageMatch] {
        let queryTokens = KeywordMatcher.tokens(query)
        let queryStems = Set(queryTokens.map(\.stem))
        guard !queryStems.isEmpty else { return [] }
        // Short queries (a search box) need one hit; card text needs two so suggestions stay relevant.
        let minimumMatches = queryStems.count <= 2 ? 1 : 2

        let matches: [PassageMatch] = passages.compactMap { passage in
            if let documentID, passage.docID != documentID { return nil }
            let matched = queryStems.intersection(passage.stems)
            guard matched.count >= minimumMatches else { return nil }
            let base = matched.reduce(0.0) { $0 + (idf[$1] ?? 1) }
            let coverage = Double(matched.count) / Double(queryStems.count)
            let score = base * (1 + coverage)
            var seen = Set<String>()
            let words = queryTokens.compactMap { token -> String? in
                guard matched.contains(token.stem), !seen.contains(token.stem) else { return nil }
                seen.insert(token.stem)
                return token.word
            }
            return PassageMatch(passage: passage, score: score, matchedStems: matched, matchedWords: words)
        }
        return Array(matches.sorted { $0.score > $1.score }.prefix(limit))
    }
}
