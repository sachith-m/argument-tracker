// RoundLogic.swift
// Queries and mutations on a Round: dropped-argument detection, linking, threads, reordering.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import CoreGraphics
import Foundation

/// Spacing used when the app places cards on the free-form map.
enum MapLayout {
    static let cardWidth: Double = 250
    static let columnStep: Double = 300
    static let rowStep: Double = 150
    static let bandGap: Double = 50
    static let margin: Double = 40
}

// MARK: - Queries

extension Round {
    var speeches: [Segment] { segments.filter(\.isSpeech) }

    var defaultCardSpeechID: UUID? {
        segments.prefix(max(0, progressIndex + 1)).last(where: \.isSpeech)?.id
    }

    func sideName(_ side: Side?) -> String {
        switch side {
        case .one: return format.sideOneName
        case .two: return format.sideTwoName
        case nil: return "Both"
        }
    }

    func teamName(_ side: Side) -> String {
        let team = side == .one ? teamOne : teamTwo
        return team.trimmingCharacters(in: .whitespaces).isEmpty ? sideName(side) : team
    }

    func segmentIndex(_ id: UUID) -> Int? { segments.firstIndex { $0.id == id } }

    func segment(_ id: UUID) -> Segment? { segments.first { $0.id == id } }

    func speech(for card: ArgumentCard) -> Segment? { card.speechID.flatMap { segment($0) } }

    /// Position of the card's speech in the round. Cards with no speech sort after every speech.
    func speechIndex(of card: ArgumentCard) -> Int { card.speechID.flatMap { segmentIndex($0) } ?? segments.count }

    /// The speech's side, or the side set on the card itself. nil when neither is known.
    func side(of card: ArgumentCard) -> Side? { speech(for: card)?.side ?? card.side }

    func card(_ id: UUID?) -> ArgumentCard? {
        guard let id else { return nil }
        return cards.first { $0.id == id }
    }

    func cards(in speechID: UUID?) -> [ArgumentCard] {
        cards.filter { $0.speechID == speechID }.sorted { ($0.order, $0.createdAt) < ($1.order, $1.createdAt) }
    }

    /// Short code like "PC2" (speech abbreviation + its number within that speech),
    /// or "#3" for a card with no speech set.
    func code(for card: ArgumentCard) -> String {
        let siblings = cards(in: speech(for: card)?.id)
        let position = (siblings.firstIndex { $0.id == card.id } ?? 0) + 1
        guard let speech = speech(for: card) else { return "#\(position)" }
        return "\(speech.abbr)\(position)"
    }

    func code(for id: UUID) -> String { card(id).map { code(for: $0) } ?? "?" }

    func incomingLinks(_ id: UUID) -> [CardLink] { links.filter { $0.toID == id } }
    func outgoingLinks(_ id: UUID) -> [CardLink] { links.filter { $0.fromID == id } }

    func group(of card: ArgumentCard) -> ColorGroup? {
        guard let index = card.groupIndex, groups.indices.contains(index) else { return nil }
        return groups[index]
    }

    var isComplete: Bool { progressIndex >= segments.count }

    var currentSegment: Segment? {
        segments.indices.contains(progressIndex) ? segments[progressIndex] : nil
    }

    func isFinished(_ segment: Segment) -> Bool {
        guard let index = segmentIndex(segment.id) else { return false }
        return index < progressIndex
    }

    /// The dropped-argument rule (Technical Requirement / Idea: "arguments with no thread glow as dropped"):
    /// a card is dropped once the opposing side's next answering speech has finished with no "responds to" link onto it.
    func status(of card: ArgumentCard) -> CardStatus {
        if card.droppedOverride == true { return .dropped }
        guard let speech = speech(for: card), let index = segmentIndex(speech.id) else { return .unassigned }
        guard let side = speech.side else { return .finalWord }
        let opponent = side.opponent
        let answers = incomingLinks(card.id)
            .filter { $0.kind == .responds }
            .compactMap { self.card($0.fromID) }
            .filter { self.side(of: $0) == opponent }

        guard let nextOpposing = segments.indices.first(where: {
            $0 > index && segments[$0].isSpeech && segments[$0].side == opponent && segments[$0].respondsToOpponent
        }) else {
            return answers.isEmpty ? .finalWord : .answered
        }

        if answers.isEmpty {
            if card.addressedOverride { return .addressedManually }
            let deadline = segments[nextOpposing]
            let expired = progressIndex == nextOpposing
                && (timer.remaining[deadline.id.uuidString] ?? deadline.seconds) <= 0
            return progressIndex > nextOpposing || expired ? .dropped : .pending
        }
        let earliest = answers.map { speechIndex(of: $0) }.min() ?? nextOpposing
        return earliest > nextOpposing ? .answeredLate : .answered
    }

    func droppedCards() -> [ArgumentCard] {
        cards.filter { status(of: $0) == .dropped }
            .sorted { (speechIndex(of: $0), $0.order) < (speechIndex(of: $1), $1.order) }
    }

    /// Cards belonging to `side` that the opponent dropped.
    func droppedCards(belongingTo side: Side) -> [ArgumentCard] {
        droppedCards().filter { self.side(of: $0) == side }
    }

    /// Opposing arguments that still need an answer from `side` (for prep time).
    func unansweredArguments(for side: Side) -> [ArgumentCard] {
        cards.filter { card in
            guard self.side(of: card) == side.opponent else { return false }
            let s = status(of: card)
            return s == .pending || s == .dropped
        }
        .sorted { (speechIndex(of: $0), $0.order) < (speechIndex(of: $1), $1.order) }
    }

    /// Every card connected to `id` through links (the whole clash), in speech order.
    func thread(containing id: UUID) -> [ArgumentCard] {
        var seen: Set<UUID> = [id]
        var queue: [UUID] = [id]
        while let next = queue.popLast() {
            for link in links where link.fromID == next || link.toID == next {
                let other = link.fromID == next ? link.toID : link.fromID
                if !seen.contains(other) {
                    seen.insert(other)
                    queue.append(other)
                }
            }
        }
        return cards.filter { seen.contains($0.id) }
            .sorted { (speechIndex(of: $0), $0.order) < (speechIndex(of: $1), $1.order) }
    }

    func threadIDs(containing id: UUID?) -> Set<UUID> {
        guard let id else { return [] }
        return Set(thread(containing: id).map(\.id))
    }

    func link(between a: UUID, and b: UUID) -> CardLink? {
        links.first { ($0.fromID == a && $0.toID == b) || ($0.fromID == b && $0.toID == a) }
    }
}

// MARK: - Mutations

enum LinkResult: Equatable {
    case linked(CardLink)
    case sameCard
    case duplicate
    case missing
}

extension Round {
    mutating func touch() { updatedAt = Date() }

    /// Adds a blank card when raw is nil, or a card from quick-entry text. Leading shorthand like "NUQ" or "T/L" becomes tags.
    /// The card goes next to the card it answers, or at `point` (top-left, map points) otherwise.
    @discardableResult
    mutating func addCard(raw: String?, speechID: UUID?, side: Side? = nil, at point: CGPoint? = nil,
                          respondingTo parentID: UUID? = nil, groupIndex: Int? = nil) -> UUID? {
        let parsed = Shorthand.parse(raw ?? "")
        let title = parsed.title.isEmpty ? parsed.tags.joined(separator: " ") : parsed.title
        guard raw == nil || !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let nextOrder = (cards(in: speechID).last?.order ?? -1) + 1
        var card = ArgumentCard(speechID: speechID, order: nextOrder, title: title, tags: parsed.tags)
        card.side = speechID == nil ? side : nil
        card.groupIndex = groupIndex ?? self.card(parentID)?.groupIndex
        let spot: CGPoint
        if let parent = self.card(parentID), let px = parent.x, let py = parent.y {
            spot = freeSpot(near: CGPoint(x: px + MapLayout.columnStep, y: py))
        } else {
            spot = freeSpot(near: point ?? CGPoint(x: MapLayout.margin, y: MapLayout.margin))
        }
        card.x = spot.x
        card.y = spot.y
        cards.append(card)
        if let parentID {
            _ = link(card.id, parentID)
        }
        touch()
        return card.id
    }

    /// Links two cards. The card from the later speech is always stored as the response.
    /// Kind defaults to "responds" across sides and "extends" within a side.
    @discardableResult
    mutating func link(_ a: UUID, _ b: UUID, kind: CardLink.Kind? = nil) -> LinkResult {
        guard a != b else { return .sameCard }
        guard let first = card(a), let second = card(b) else { return .missing }
        guard link(between: a, and: b) == nil else { return .duplicate }

        let ia = speechIndex(of: first)
        let ib = speechIndex(of: second)
        // Later speech responds to earlier speech. Same column: the selected (source) card responds to the target.
        let (from, to) = ib > ia ? (second, first) : (first, second)
        let resolved = kind ?? (side(of: from) == side(of: to) ? .extends : .responds)
        let newLink = CardLink(fromID: from.id, toID: to.id, kind: resolved)
        links.append(newLink)
        touch()
        return .linked(newLink)
    }

    mutating func removeLink(_ id: UUID) {
        links.removeAll { $0.id == id }
        touch()
    }

    mutating func deleteCard(_ id: UUID) {
        cards.removeAll { $0.id == id }
        links.removeAll { $0.fromID == id || $0.toID == id }
        decision.trayCardIDs.removeAll { $0 == id }
        touch()
    }

    /// Moves a card on the map. Positions never go above or left of the map's origin.
    mutating func moveCard(_ id: UUID, to point: CGPoint) {
        guard let index = cards.firstIndex(where: { $0.id == id }) else { return }
        cards[index].x = max(0, point.x)
        cards[index].y = max(0, point.y)
        touch()
    }

    /// First spot at or below `point` that doesn't overlap another card.
    func freeSpot(near point: CGPoint, ignoring id: UUID? = nil) -> CGPoint {
        var candidate = CGPoint(x: max(0, point.x), y: max(0, point.y))
        let others = cards.filter { $0.id != id && $0.isPlaced }
        for _ in 0..<60 {
            let clash = others.contains { other in
                abs((other.x ?? 0) - candidate.x) < MapLayout.cardWidth + 12 &&
                abs((other.y ?? 0) - candidate.y) < MapLayout.rowStep - 20
            }
            if !clash { return candidate }
            candidate.y += MapLayout.rowStep / 2
        }
        return candidate
    }

    /// Places every card that has no position yet, grouped by clash: each connected thread gets its
    /// own band, read left to right in speech order. Pass `all: true` to re-arrange the whole map.
    mutating func autoLayout(all: Bool = false) {
        if all {
            for i in cards.indices { cards[i].x = nil; cards[i].y = nil }
        }
        let unplaced = cards.filter { !$0.isPlaced }
        guard !unplaced.isEmpty else { return }

        // Speech order -> column number, so answers sit to the right of what they answer.
        let usedIndices = Array(Set(cards.map { speechIndex(of: $0) })).sorted()
        let column = Dictionary(uniqueKeysWithValues: usedIndices.enumerated().map { ($1, $0) })

        var top = (cards.filter(\.isPlaced).map { ($0.y ?? 0) + MapLayout.rowStep }.max() ?? 0) + MapLayout.margin
        var seen: Set<UUID> = []
        let ordered = unplaced.sorted { (speechIndex(of: $0), $0.order) < (speechIndex(of: $1), $1.order) }
        for start in ordered where !seen.contains(start.id) {
            let band = thread(containing: start.id).filter { !$0.isPlaced }
            band.forEach { seen.insert($0.id) }
            var rows: [Int: Int] = [:]
            for card in band {
                let col = column[speechIndex(of: card)] ?? 0
                let row = rows[col, default: 0]
                rows[col] = row + 1
                if let i = cards.firstIndex(where: { $0.id == card.id }) {
                    cards[i].x = MapLayout.margin + Double(col) * MapLayout.columnStep
                    cards[i].y = top + Double(row) * MapLayout.rowStep
                }
            }
            top += Double(rows.values.max() ?? 1) * MapLayout.rowStep + MapLayout.bandGap
        }
        touch()
    }

    /// Assigns (or clears) the speech a card was made in. New speech = numbered last in that speech.
    mutating func setSpeech(_ speechID: UUID?, for id: UUID) {
        guard let index = cards.firstIndex(where: { $0.id == id }), cards[index].speechID != speechID else { return }
        if speechID == nil { cards[index].side = side(of: cards[index]) }
        cards[index].order = (self.cards(in: speechID).last?.order ?? -1) + 1
        cards[index].speechID = speechID
        touch()
    }

    mutating func toggleDroppedOverride(for id: UUID) {
        guard let index = cards.firstIndex(where: { $0.id == id }) else { return }
        cards[index].droppedOverride = cards[index].droppedOverride == true ? nil : true
        touch()
    }

    mutating func toggleTray(_ id: UUID) {
        guard canJudge else { return }
        if let index = decision.trayCardIDs.firstIndex(of: id) {
            decision.trayCardIDs.remove(at: index)
        } else {
            decision.trayCardIDs.append(id)
        }
        touch()
    }

    mutating func addToTray(_ id: UUID) {
        guard canJudge, card(id) != nil, !decision.trayCardIDs.contains(id) else { return }
        decision.trayCardIDs.append(id)
        touch()
    }

    mutating func moveTrayItem(from source: Int, by offset: Int) {
        let target = source + offset
        guard canJudge, decision.trayCardIDs.indices.contains(source), decision.trayCardIDs.indices.contains(target) else { return }
        decision.trayCardIDs.swapAt(source, target)
        touch()
    }
}
