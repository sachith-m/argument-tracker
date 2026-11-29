// AppStore.swift
// Local-first persistence. Every change autosaves to a JSON file on the iPad, so the app works
// offline and survives a crash or relaunch (Interview 5: "if it crashes mid-round, I've lost everything").
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import Combine
import Foundation
import SwiftUI

struct PersistedState: Codable {
    var version: Int = 1
    var rounds: [Round]
    var research: [ResearchDocument]
}

@MainActor
final class AppStore: ObservableObject {
    @Published var rounds: [Round] = []
    @Published var research: [ResearchDocument] = [] {
        didSet { cachedIndex = nil }
    }
    @Published private(set) var lastSaved: Date?
    @Published private(set) var saveError: String?

    private var cachedIndex: ResearchIndex?
    private var cancellables: Set<AnyCancellable> = []
    private let fileURL: URL

    init(fileURL: URL? = nil) {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        self.fileURL = fileURL ?? base.appendingPathComponent("argument-tracker.json")
        load()

        // Debounced autosave whenever rounds or research change.
        Publishers.CombineLatest($rounds, $research)
            .dropFirst()
            .debounce(for: .milliseconds(500), scheduler: RunLoop.main)
            .sink { [weak self] _, _ in self?.saveNow() }
            .store(in: &cancellables)
    }

    var researchIndex: ResearchIndex {
        if let cachedIndex { return cachedIndex }
        let index = ResearchIndex(documents: research)
        cachedIndex = index
        return index
    }

    // MARK: Persistence

    func load() {
        if let data = try? Data(contentsOf: fileURL) {
            do {
                let state = try JSONDecoder().decode(PersistedState.self, from: data)
                rounds = state.rounds
                // Rounds saved before the free-form map have no card positions yet.
                for i in rounds.indices where rounds[i].cards.contains(where: { !$0.isPlaced }) {
                    rounds[i].autoLayout()
                }
                research = state.research
                return
            } catch {
                // Keep the unreadable file for debugging instead of overwriting it silently.
                let backup = fileURL.deletingPathExtension().appendingPathExtension("corrupt-\(Int(Date().timeIntervalSince1970)).json")
                try? FileManager.default.copyItem(at: fileURL, to: backup)
                print("[AppStore] Could not decode saved state: \(error)")
            }
        }
        rounds = [SampleData.demoRound()]
        research = SampleData.researchDocuments()
    }

    func saveNow() {
        do {
            let data = try JSONEncoder().encode(PersistedState(rounds: rounds, research: research))
            try data.write(to: fileURL, options: [.atomic])
            lastSaved = Date()
            saveError = nil
        } catch {
            saveError = error.localizedDescription
        }
    }

    // MARK: Rounds

    func index(of id: UUID) -> Int? { rounds.firstIndex { $0.id == id } }

    func add(_ round: Round) { rounds.append(round) }

    func delete(_ id: UUID) { rounds.removeAll { $0.id == id } }

    @discardableResult
    func duplicate(_ id: UUID) -> Round? {
        guard let original = rounds.first(where: { $0.id == id }) else { return nil }
        var copy = original
        copy.id = UUID()
        copy.title = original.title + " (copy)"
        copy.createdAt = Date()
        copy.updatedAt = Date()
        rounds.append(copy)
        return copy
    }

    /// Adds a fresh copy of the demo round (and any missing sample research).
    @discardableResult
    func restoreDemo() -> Round {
        let demo = SampleData.demoRound()
        rounds.append(demo)
        let existingTitles = Set(research.map(\.title))
        research.append(contentsOf: SampleData.researchDocuments().filter { !existingTitles.contains($0.title) })
        return demo
    }

    // MARK: Research

    func addResearch(_ document: ResearchDocument) { research.insert(document, at: 0) }

    func deleteResearch(_ id: UUID) { research.removeAll { $0.id == id } }

    func document(_ id: UUID?) -> ResearchDocument? {
        guard let id else { return nil }
        return research.first { $0.id == id }
    }
}
