// RoundLogic.swift
// Queries and mutations on a Round: dropped-argument detection, linking, threads, reordering.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import Foundation

// MARK: - Queries

extension Round {
    var speeches: [Segment] { segments.filter(\.isSpeech) }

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

    func speech(for card: ArgumentCard) -> Segment? { segment(card.speechID) }

    func speechIndex(of card: ArgumentCard) -> Int { segmentIndex(card.speechID) ?? 0 }

    func side(of card: ArgumentCard) -> Side { speech(for: card)?.side ?? .one }

    func card(_ id: UUID?) -> ArgumentCard? {
        guard let id else { return nil }
        return cards.first { $0.id == id }
    }

    func cards(in speechID: UUID) -> [ArgumentCard] {
        cards.filter { $0.speechID == speechID }.sorted { $0.order < $1.order }
    }

    /// Short flow code like "PC2" (speech abbreviation + position in column).
    func code(for card: ArgumentCard) -> String {
        guard let speech = speech(for: card) else { return "?" }
        let position = (cards(in: speech.id).firstIndex { $0.id == card.id } ?? 0) + 1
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
        guard let speech = speech(for: card), let index = segmentIndex(speech.id), let side = speech.side else {
            return .finalWord
        }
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
            return progressIndex > nextOpposing ? .dropped : .pending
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

    /// Adds a card from quick-entry text. Leading shorthand like "NUQ" or "T/L" becomes tags.
    @discardableResult
    mutating func addCard(raw: String, speechID: UUID, respondingTo parentID: UUID? = nil, groupIndex: Int? = nil) -> UUID? {
        let parsed = Shorthand.parse(raw)
        let title = parsed.title.isEmpty ? parsed.tags.joined(separator: " ") : parsed.title
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let nextOrder = (cards(in: speechID).last?.order ?? -1) + 1
        var card = ArgumentCard(speechID: speechID, order: nextOrder, title: title, tags: parsed.tags)
        card.groupIndex = groupIndex ?? self.card(parentID)?.groupIndex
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

    /// Moves a card within or across columns, inserting before `targetID` (or at the end).
    mutating func moveCard(_ id: UUID, toSpeech speechID: UUID, before targetID: UUID?) {
        guard let index = cards.firstIndex(where: { $0.id == id }), id != targetID else { return }
        var column = cards(in: speechID).filter { $0.id != id }
        let insertAt = targetID.flatMap { target in column.firstIndex { $0.id == target } } ?? column.count
        var moving = cards[index]
        moving.speechID = speechID
        column.insert(moving, at: insertAt)
        for (position, item) in column.enumerated() {
            if let j = cards.firstIndex(where: { $0.id == item.id }) {
                cards[j].speechID = speechID
                cards[j].order = Double(position)
            }
        }
        touch()
    }

    mutating func toggleTray(_ id: UUID) {
        if let index = decision.trayCardIDs.firstIndex(of: id) {
            decision.trayCardIDs.remove(at: index)
        } else {
            decision.trayCardIDs.append(id)
        }
        touch()
    }

    mutating func addToTray(_ id: UUID) {
        guard card(id) != nil, !decision.trayCardIDs.contains(id) else { return }
        decision.trayCardIDs.append(id)
        touch()
    }

    mutating func moveTrayItem(from source: Int, by offset: Int) {
        let target = source + offset
        guard decision.trayCardIDs.indices.contains(source), decision.trayCardIDs.indices.contains(target) else { return }
        decision.trayCardIDs.swapAt(source, target)
        touch()
    }
}
