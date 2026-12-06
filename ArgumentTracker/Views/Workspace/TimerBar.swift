// TimerBar.swift
// Speech and prep timers pinned at the top of the round (Interview 6, Q4: "timers at the top").
// Advancing to the next speech also updates which arguments count as dropped.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import Combine
import SwiftUI
import UIKit

struct TimerBar: View {
    @Binding var round: Round
    @EnvironmentObject private var ws: WorkspaceModel

    @State private var running = false
    @State private var remaining: Int = 0
    @State private var prepRunning: Side?
    @State private var prepOne: Int = 0
    @State private var prepTwo: Int = 0
    @State private var buzzed = false
    @State private var loadedSegment: UUID?

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 14) {
            currentBlock
            Divider().frame(height: 34)
            timeline
            if round.format.prepSeconds > 0 {
                Divider().frame(height: 34)
                prepButton(.one)
                prepButton(.two)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(Color.white)
        .onAppear(perform: load)
        .onChange(of: round.progressIndex) { _, _ in
            saveRemaining()
            running = false
            load()
        }
        .onReceive(ticker) { _ in tick() }
        .onDisappear { saveRemaining() }
    }

    // MARK: Current speech + controls

    private var currentBlock: some View {
        let segment = round.currentSegment
        let color = Brand.side(segment?.side)
        return HStack(spacing: 12) {
            BrandIconView(icon: .timer, size: 20)
                .foregroundStyle(segment == nil ? Brand.faint : color)

            VStack(alignment: .leading, spacing: 1) {
                Text(segment?.name ?? "Round complete")
                    .font(.inter(13, .semibold))
                    .foregroundStyle(Brand.ink)
                    .lineLimit(1)
                Text(segment.map { $0.isSpeech ? round.sideName($0.side) : "Cross-examination" } ?? (round.canJudge ? "Time to decide" : "All speeches finished"))
                    .font(.inter(11, .semibold))
                    .foregroundStyle(segment == nil ? Brand.muted : color)
            }
            .frame(width: 168, alignment: .leading)

            if segment != nil {
                Text(remaining.clockString)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(remaining <= 0 ? Brand.negative : (remaining <= 30 ? Brand.dropped : Brand.ink))
                    .frame(width: 92, alignment: .leading)
                    .accessibilityLabel("Time remaining \(remaining.clockString)")

                Button {
                    prepRunning = nil
                    running.toggle()
                } label: {
                    Image(systemName: running ? "pause.fill" : "play.fill")
                }
                .buttonStyle(IconButtonStyle(active: running))
                .accessibilityLabel(running ? "Pause speech timer" : "Start speech timer")

                Button {
                    running = false
                    remaining = segment?.seconds ?? 0
                    buzzed = false
                    saveRemaining()
                } label: { Image(systemName: "arrow.counterclockwise") }
                .buttonStyle(IconButtonStyle())
                .accessibilityLabel("Reset speech timer")

                Button {
                    advance()
                } label: {
                    HStack(spacing: 4) {
                        Text("Next")
                        Image(systemName: "forward.end.fill")
                    }
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityLabel("Finish this segment and go to the next")
            } else if round.canJudge {
                Button {
                    ws.tab = .ballot
                } label: {
                    HStack(spacing: 6) {
                        BrandIconView(icon: .gavel, size: 14)
                        Text("Write ballot")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
    }

    private var timeline: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(Array(round.segments.enumerated()), id: \.element.id) { index, segment in
                        let done = index < round.progressIndex
                        let current = index == round.progressIndex
                        Button {
                            round.progressIndex = index
                        } label: {
                            HStack(spacing: 3) {
                                if done { Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)) }
                                Text(segment.abbr)
                            }
                            .font(.inter(11, .bold))
                            .foregroundStyle(current ? .white : (done ? Brand.faint : Brand.side(segment.side)))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 7)
                                    .fill(current ? Brand.side(segment.side) : (done ? Brand.chip : Brand.sideTint(segment.side)))
                            )
                        }
                        .buttonStyle(.plain)
                        .id(segment.id)
                        .accessibilityLabel("\(segment.name)\(done ? ", finished" : current ? ", current" : "")")
                    }
                }
            }
            .onAppear { if let id = round.currentSegment?.id { proxy.scrollTo(id, anchor: .center) } }
            .onChange(of: round.progressIndex) { _, _ in
                if let id = round.currentSegment?.id { withAnimation { proxy.scrollTo(id, anchor: .center) } }
            }
        }
    }

    private func prepButton(_ side: Side) -> some View {
        let value = side == .one ? prepOne : prepTwo
        let active = prepRunning == side
        return Button {
            if active {
                prepRunning = nil
            } else {
                running = false
                prepRunning = side
            }
            saveRemaining()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(round.sideName(side)) prep")
                    .font(.inter(10, .bold))
                    .foregroundStyle(active ? .white.opacity(0.85) : Brand.side(side))
                HStack(spacing: 4) {
                    Image(systemName: active ? "pause.fill" : "play.fill").font(.system(size: 9))
                    Text(max(value, 0).clockString).font(.inter(14, .bold)).monospacedDigit()
                }
                .foregroundStyle(active ? .white : Brand.ink)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 9).fill(active ? Brand.side(side) : Brand.sideTint(side)))
        }
        .buttonStyle(.plain)
        .disabled(value <= 0 && !active)
        .accessibilityLabel("\(round.sideName(side)) prep time \(value.clockString)")
    }

    // MARK: Timer logic

    private func load() {
        let segment = round.currentSegment
        loadedSegment = segment?.id
        if let segment {
            remaining = round.timer.remaining[segment.id.uuidString] ?? segment.seconds
        } else {
            remaining = 0
        }
        prepOne = round.timer.prepOne ?? round.format.prepSeconds
        prepTwo = round.timer.prepTwo ?? round.format.prepSeconds
        buzzed = remaining <= 0
    }

    private func saveRemaining() {
        if let id = loadedSegment { round.timer.remaining[id.uuidString] = remaining }
        round.timer.prepOne = prepOne
        round.timer.prepTwo = prepTwo
    }

    private func tick() {
        if running {
            remaining -= 1
            if remaining == 0 && !buzzed {
                buzzed = true
                saveRemaining()
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                ws.flash("Time! \(round.currentSegment?.name ?? "Speech") is over")
            }
        }
        if let side = prepRunning {
            if side == .one { prepOne -= 1 } else { prepTwo -= 1 }
            let left = side == .one ? prepOne : prepTwo
            if left <= 0 {
                prepRunning = nil
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                ws.flash("\(round.sideName(side)) is out of prep")
                saveRemaining()
            }
        }
    }

    private func advance() {
        running = false
        saveRemaining()
        round.progressIndex = min(round.progressIndex + 1, round.segments.count)
        if round.isComplete {
            ws.flash("Round complete. Dropped arguments are now final.")
        }
    }
}
