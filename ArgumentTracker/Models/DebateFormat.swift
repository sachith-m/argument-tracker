// DebateFormat.swift
// Speech order and timing templates for each supported format.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import Foundation

enum Side: String, Codable, CaseIterable, Identifiable, Hashable {
    case one, two
    var id: String { rawValue }
    var opponent: Side { self == .one ? .two : .one }
}

/// One timed block of a round: a speech (which gets a flow column) or a cross-examination.
struct Segment: Codable, Hashable, Identifiable {
    enum Kind: String, Codable { case speech, crossExam }

    var id: UUID = UUID()
    var abbr: String
    var name: String
    var side: Side?
    var seconds: Int
    var kind: Kind = .speech
    /// Whether this speech is expected to answer the other side. In Public Forum the second
    /// constructive only reads its own case, so it doesn't count toward "dropped".
    var respondsToOpponent: Bool = true

    var isSpeech: Bool { kind == .speech }
}

enum DebateFormat: String, Codable, CaseIterable, Identifiable {
    case publicForum, lincolnDouglas, policy, parliamentary

    var id: String { rawValue }

    var name: String {
        switch self {
        case .publicForum: return "Public Forum"
        case .lincolnDouglas: return "Lincoln–Douglas"
        case .policy: return "Policy"
        case .parliamentary: return "Parliamentary"
        }
    }

    var shortName: String {
        switch self {
        case .publicForum: return "PF"
        case .lincolnDouglas: return "LD"
        case .policy: return "Policy"
        case .parliamentary: return "Parli"
        }
    }

    var sideOneName: String {
        switch self {
        case .publicForum: return "Pro"
        case .lincolnDouglas, .policy: return "Aff"
        case .parliamentary: return "Gov"
        }
    }

    var sideTwoName: String {
        switch self {
        case .publicForum: return "Con"
        case .lincolnDouglas, .policy: return "Neg"
        case .parliamentary: return "Opp"
        }
    }

    /// Prep time per side, in seconds. APDA parli has no prep between speeches.
    var prepSeconds: Int {
        switch self {
        case .publicForum: return 180
        case .lincolnDouglas: return 240
        case .policy: return 480
        case .parliamentary: return 0
        }
    }

    var blurb: String {
        switch self {
        case .publicForum: return "2v2 · 8 speeches, 3 crossfires, 3 min prep"
        case .lincolnDouglas: return "1v1 · 5 speeches, 2 cross-ex, 4 min prep"
        case .policy: return "2v2 · 8 speeches, 4 cross-ex, 8 min prep"
        case .parliamentary: return "APDA · 6 speeches, no prep"
        }
    }

    func makeSegments() -> [Segment] {
        func sp(_ abbr: String, _ name: String, _ side: Side, _ minutes: Double) -> Segment {
            Segment(abbr: abbr, name: name, side: side, seconds: Int(minutes * 60), kind: .speech)
        }
        func cx(_ abbr: String, _ name: String, _ minutes: Double) -> Segment {
            Segment(abbr: abbr, name: name, side: nil, seconds: Int(minutes * 60), kind: .crossExam)
        }
        switch self {
        case .publicForum:
            return [
                sp("PC", "Pro Constructive", .one, 4),
                {
                    var cc = sp("CC", "Con Constructive", .two, 4)
                    cc.respondsToOpponent = false
                    return cc
                }(),
                cx("CF", "Crossfire", 3),
                sp("PR", "Pro Rebuttal", .one, 4),
                sp("CR", "Con Rebuttal", .two, 4),
                cx("CF", "Crossfire", 3),
                sp("PS", "Pro Summary", .one, 3),
                sp("CS", "Con Summary", .two, 3),
                cx("GCF", "Grand Crossfire", 3),
                sp("PFF", "Pro Final Focus", .one, 2),
                sp("CFF", "Con Final Focus", .two, 2),
            ]
        case .lincolnDouglas:
            return [
                sp("AC", "Affirmative Constructive", .one, 6),
                cx("CX", "Cross-Examination", 3),
                sp("NC", "Negative Constructive", .two, 7),
                cx("CX", "Cross-Examination", 3),
                sp("1AR", "First Aff Rebuttal", .one, 4),
                sp("NR", "Negative Rebuttal", .two, 6),
                sp("2AR", "Second Aff Rebuttal", .one, 3),
            ]
        case .policy:
            return [
                sp("1AC", "First Aff Constructive", .one, 8),
                cx("CX", "Cross-Ex of 1AC", 3),
                sp("1NC", "First Neg Constructive", .two, 8),
                cx("CX", "Cross-Ex of 1NC", 3),
                sp("2AC", "Second Aff Constructive", .one, 8),
                cx("CX", "Cross-Ex of 2AC", 3),
                sp("2NC", "Second Neg Constructive", .two, 8),
                cx("CX", "Cross-Ex of 2NC", 3),
                sp("1NR", "First Neg Rebuttal", .two, 5),
                sp("1AR", "First Aff Rebuttal", .one, 5),
                sp("2NR", "Second Neg Rebuttal", .two, 5),
                sp("2AR", "Second Aff Rebuttal", .one, 5),
            ]
        case .parliamentary:
            return [
                sp("PMC", "Prime Minister Constructive", .one, 7),
                sp("LOC", "Leader of Opp Constructive", .two, 8),
                sp("MG", "Member of Government", .one, 8),
                sp("MO", "Member of Opposition", .two, 8),
                sp("LOR", "Leader of Opp Rebuttal", .two, 4),
                sp("PMR", "Prime Minister Rebuttal", .one, 5),
            ]
        }
    }
}
