// Models.swift
// Core data model: rounds, argument cards, links, research, decisions.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import Foundation

struct ColorGroup: Codable, Hashable {
    var name: String
    var hex: UInt32

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled topic" : trimmed
    }

    /// Topic groups are deliberately different hues from the side colors (blue/red)
    /// and the dropped alert (amber) so the three signals never get confused.
    static let palette: [UInt32] = [0x0F766E, 0x7C3AED, 0xDB2777, 0x475569, 0x65A30D, 0x0891B2]

    static let defaults: [ColorGroup] = [
        .init(name: "Framework", hex: palette[0]),
        .init(name: "Impacts", hex: palette[1]),
        .init(name: "Clash A", hex: palette[2]),
        .init(name: "Clash B", hex: palette[3]),
        .init(name: "Evidence", hex: palette[4]),
        .init(name: "Other", hex: palette[5]),
    ]
}

struct EvidenceRef: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var docID: UUID
    var docTitle: String
    var excerpt: String
}

struct ArgumentCard: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    /// The speech this argument was made in (who spoke and their role). Optional: a card can sit
    /// on the map without one, and the judge can assign it later from the card.
    var speechID: UUID?
    var order: Double
    var title: String
    var details: String = ""
    var tags: [String] = []
    var groupIndex: Int?
    /// PencilKit drawings (PKDrawing.dataRepresentation()) for the two handwriting areas.
    var theirInk: Data = Data()
    var myInk: Data = Data()
    /// Typed or handwriting-converted text for each area (feeds research suggestions).
    var theirText: String = ""
    var myText: String = ""
    var keywords: String = ""
    var evidence: [EvidenceRef] = []
    /// Judge override: "they did answer this, I just didn't flow it".
    var addressedOverride: Bool = false
    /// A manual drop takes precedence until cleared. Older saved cards omit this field.
    var droppedOverride: Bool?
    var flagged: Bool = false
    var createdAt: Date = Date()
    /// Side for a card with no speech set (a speech's own side wins when one is set).
    var side: Side?
    /// Optional speaker name, e.g. "Jordan (first speaker)".
    var speaker: String?
    /// Top-left corner on the free-form map, in map points. nil until the card is placed.
    var x: Double?
    var y: Double?

    var displayTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Untitled argument" : title
    }

    var isPlaced: Bool { x != nil && y != nil }

    var hasInk: Bool { !theirInk.isEmpty || !myInk.isEmpty }

    /// All text the keyword matcher should consider for this card.
    var searchableText: String {
        [title, details, theirText, myText, keywords].joined(separator: " ")
    }
}

struct CardLink: Codable, Hashable, Identifiable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case responds, extends
        var id: String { rawValue }
        var label: String { self == .responds ? "Responds to" : "Extends" }
        var verb: String { self == .responds ? "answered" : "extended" }
    }

    var id: UUID = UUID()
    /// The later card (the response or extension).
    var fromID: UUID
    /// The earlier card being answered or extended.
    var toID: UUID
    var kind: Kind
}

enum RoundRole: String, Codable, CaseIterable, Identifiable {
    case judge, debatingSideOne, debatingSideTwo
    var id: String { rawValue }

    func label(in format: DebateFormat) -> String {
        switch self {
        case .judge: return "Judge"
        case .debatingSideOne: return "Debater · \(format.sideOneName)"
        case .debatingSideTwo: return "Debater · \(format.sideTwoName)"
        }
    }
}

struct Decision: Codable, Hashable {
    var trayCardIDs: [UUID] = []
    var winner: Side?
    var rfd: String = ""
    var submittedAt: Date?
}

struct TimerState: Codable, Hashable {
    /// Remaining seconds per segment that has been started.
    var remaining: [String: Int] = [:]
    var prepOne: Int?
    var prepTwo: Int?
}

struct Round: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var title: String
    var format: DebateFormat
    var resolution: String
    var tournament: String = ""
    var teamOne: String = ""
    var teamTwo: String = ""
    var judge: String = ""
    var role: RoundRole = .judge
    var canJudge: Bool { role == .judge }
    var segments: [Segment]
    var cards: [ArgumentCard] = []
    var links: [CardLink] = []
    var groups: [ColorGroup] = ColorGroup.defaults
    var judgeNotes: String = ""
    var judgeInk: Data = Data()
    /// Notes typed between speeches, keyed by speech segment id string.
    var speechNotes: [String: String] = [:]
    /// Index into `segments` of the segment currently happening. Everything before it is finished.
    var progressIndex: Int = 0
    var timer: TimerState = TimerState()
    var decision: Decision = Decision()
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    init(title: String, format: DebateFormat, resolution: String) {
        self.title = title
        self.format = format
        self.resolution = resolution
        self.segments = format.makeSegments()
    }
}

struct ResearchDocument: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var title: String
    var source: String
    var tag: String
    var text: String
    var addedAt: Date = Date()
    var isSample: Bool = false

    var wordCount: Int { text.split { $0.isWhitespace }.count }
}

enum CardStatus: Equatable {
    /// The other side has not spoken yet since this card.
    case pending
    /// The other side answered it in their next speech.
    case answered
    /// Answered, but only after the other side's next speech (a "late" or new answer).
    case answeredLate
    /// The other side's next speech went by with no response.
    case dropped
    /// Judge said it was answered even though no link was drawn.
    case addressedManually
    /// No opposing speech remains (e.g. last speech of the round).
    case finalWord
    /// No speech set on the card yet, so it can't be checked for drops.
    case unassigned

    var label: String {
        switch self {
        case .pending: return "Awaiting response"
        case .answered: return "Answered"
        case .answeredLate: return "Answered late"
        case .dropped: return "Dropped"
        case .addressedManually: return "Marked addressed"
        case .finalWord: return "Last word"
        case .unassigned: return "No speech set"
        }
    }
}
