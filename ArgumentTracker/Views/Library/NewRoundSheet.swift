// NewRoundSheet.swift
// Round setup ("Set up your round" in the Figma prototype) and editing round details later.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import SwiftUI

struct NewRoundSheet: View {
    var onCreate: (Round) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var format: DebateFormat = .publicForum
    @State private var title = ""
    @State private var resolution = ""
    @State private var tournament = ""
    @State private var teamOne = ""
    @State private var teamTwo = ""
    @State private var judge = ""
    @State private var role: RoundRole?
    @State private var showError = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Role", selection: $role) {
                        Text("Choose a role").tag(RoundRole?.none)
                        ForEach(RoundRole.allCases) { option in
                            Text(option.label(in: format)).tag(Optional(option))
                        }
                    }
                } header: {
                    Text("Are you judging or debating?")
                } footer: {
                    Text("Choose Judge to use the Decision tray and Ballot.")
                }

                Section {
                    Picker("Format", selection: $format) {
                        ForEach(DebateFormat.allCases) { Text($0.shortName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Text("\(format.name): \(format.blurb)")
                        .font(.inter(13))
                        .foregroundStyle(Brand.muted)
                    speechPreview
                } header: {
                    Text("Format")
                }

                Section {
                    TextField("Round title (e.g. Round 3 · Room 101)", text: $title)
                    TextField("Resolved: …", text: $resolution, axis: .vertical)
                        .lineLimit(2...5)
                    TextField("Tournament (optional)", text: $tournament)
                } header: {
                    Text("Round details")
                } footer: {
                    if showError {
                        Text("Add a title and the resolution before starting.").foregroundStyle(Brand.negative)
                    }
                }

                Section("Teams") {
                    LabeledContent(format.sideOneName) {
                        TextField("Team code", text: $teamOne).multilineTextAlignment(.trailing)
                    }
                    LabeledContent(format.sideTwoName) {
                        TextField("Team code", text: $teamTwo).multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Judge") {
                        TextField("Name (optional)", text: $judge).multilineTextAlignment(.trailing)
                    }
                }
            }
            .navigationTitle("Set up your round")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Start round") { create() }.bold().disabled(role == nil) }
            }
        }
    }

    private var speechPreview: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(format.makeSegments()) { segment in
                    VStack(spacing: 2) {
                        Text(segment.abbr).font(.inter(11, .bold))
                        Text(segment.seconds.clockString).font(.inter(10)).monospacedDigit()
                    }
                    .foregroundStyle(segment.isSpeech ? Brand.side(segment.side) : Brand.muted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Brand.sideTint(segment.side)))
                }
            }
        }
    }

    private func create() {
        guard let role else { return }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanResolution = resolution.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty, !cleanResolution.isEmpty else {
            showError = true
            return
        }
        var round = Round(title: cleanTitle, format: format, resolution: cleanResolution)
        round.tournament = tournament
        round.teamOne = teamOne
        round.teamTwo = teamTwo
        round.judge = judge
        round.role = role
        onCreate(round)
        dismiss()
    }
}

/// Edit an existing round's details and rename its color groups.
struct RoundDetailsSheet: View {
    @Binding var round: Round
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Your role") {
                    Picker("Role", selection: $round.role) {
                        ForEach(RoundRole.allCases) { role in
                            Text(role.label(in: round.format)).tag(role)
                        }
                    }
                }
                Section("Round") {
                    TextField("Title", text: $round.title)
                    TextField("Resolution", text: $round.resolution, axis: .vertical).lineLimit(2...5)
                    TextField("Tournament", text: $round.tournament)
                    LabeledContent("Format", value: round.format.name)
                }
                Section("Teams") {
                    LabeledContent(round.format.sideOneName) {
                        TextField("Team code", text: $round.teamOne).multilineTextAlignment(.trailing)
                    }
                    LabeledContent(round.format.sideTwoName) {
                        TextField("Team code", text: $round.teamTwo).multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Judge") {
                        TextField("Name", text: $round.judge).multilineTextAlignment(.trailing)
                    }
                }
                Section {
                    ColorGroupFields(groups: $round.groups)
                } header: {
                    Text("Color groups")
                } footer: {
                    Text("Group related arguments across speakers by topic. Side is always shown by the blue or red edge.")
                }
                Section("Round progress") {
                    Stepper(value: $round.progressIndex, in: 0...round.segments.count) {
                        Text(round.currentSegment.map { "Current: \($0.name)" } ?? "Round complete")
                    }
                }
            }
            .navigationTitle("Round details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
